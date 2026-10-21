#include "diag.h"
#include "updater/supabase.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMutex>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QRegularExpression>
#include <QSettings>
#include <QSysInfo>
#include <QUuid>

#include <windows.h>

#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>

namespace diag {

namespace {

constexpr qint64 kLogRotateBytes = 2 * 1024 * 1024;
// Pedaço do log por envio (bytes; o banco aceita até 64 mil caracteres).
constexpr qint64 kLogChunkBytes = 60000;
constexpr int kLogChunksPerRound = 5;
constexpr int kLogTailChars = 16000;
constexpr int kUploadEveryMs = 30 * 60 * 1000;

QString logPath() { return dataDir() + QStringLiteral("/logs/tamashi.log"); }
QString outboxDir() { return dataDir() + QStringLiteral("/crash/outbox"); }

// ---- Log ------------------------------------------------------------------

QMutex g_logMutex;
FILE *g_log = nullptr;
QtMessageHandler g_previous = nullptr;

void fatalReport(const QString &message, const QMessageLogContext &context);

void openLog()
{
    const QString path = logPath();
    QDir().mkpath(QFileInfo(path).path());
    // Grande demais: o atual vira o .old (um só guardado).
    if (QFileInfo(path).size() > kLogRotateBytes) {
        const QString old = dataDir() + QStringLiteral("/logs/tamashi.old.log");
        QFile::remove(old);
        QFile::rename(path, old);
    }
    g_log = _wfopen(reinterpret_cast<const wchar_t *>(path.utf16()), L"ab");
}

void onMessage(QtMsgType type, const QMessageLogContext &context, const QString &message)
{
    const char *level = type == QtDebugMsg ? "D" : type == QtInfoMsg ? "I" : type == QtWarningMsg ? "W"
                      : type == QtCriticalMsg ? "E" : "F";
    QString line = QDateTime::currentDateTime().toString(QStringLiteral("yyyy-MM-dd HH:mm:ss.zzz "))
                   + QLatin1String(level) + u' ' + message;
    if (context.file)
        line += QStringLiteral(" (%1:%2)").arg(QString::fromUtf8(context.file)).arg(context.line);
    line += u'\n';
    {
        QMutexLocker lock(&g_logMutex);
        if (g_log) {
            const QByteArray bytes = line.toUtf8();
            fwrite(bytes.constData(), 1, size_t(bytes.size()), g_log);
            fflush(g_log);
            // Muito tempo no ar: gira aqui também.
            if (_ftelli64(g_log) > 2 * kLogRotateBytes) {
                fclose(g_log);
                openLog();
            }
        }
    }
    // O qFatal termina no __fastfail, que pula o SetUnhandledExceptionFilter e
    // o SIGABRT: o relatório chegava sem exceção nem local. Grava aqui.
    if (type == QtFatalMsg)
        fatalReport(message, context);
    if (g_previous)
        g_previous(type, context, message);
}

// ---- Crash ----------------------------------------------------------------
// O tratador roda com o processo quebrado: só Win32 e buffers na pilha.

wchar_t g_pendingPath[MAX_PATH] = {};
volatile LONG g_written = 0;

// "modulo.dll+0x1a2b" do endereço.
void describe(DWORD64 address, char *out, size_t size)
{
    HMODULE module = nullptr;
    char path[MAX_PATH] = "?";
    if (GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                           reinterpret_cast<LPCWSTR>(address), &module) && module) {
        GetModuleFileNameA(module, path, MAX_PATH);
        const char *name = strrchr(path, '\\');
        snprintf(out, size, "%s+0x%llx", name ? name + 1 : path,
                 static_cast<unsigned long long>(address - reinterpret_cast<DWORD64>(module)));
    } else {
        snprintf(out, size, "0x%llx", static_cast<unsigned long long>(address));
    }
}

// Pilha pelo próprio desenrolar do x64 (sem dbghelp). Pilha corrompida pode
// falhar de novo: o __try segura e fica o que já deu.
int walk(const CONTEXT &start, DWORD64 *frames, int max)
{
    CONTEXT ctx = start;
    int n = 0;
    __try {
        while (n < max && ctx.Rip) {
            frames[n++] = ctx.Rip;
            DWORD64 base = 0;
            PRUNTIME_FUNCTION fn = RtlLookupFunctionEntry(ctx.Rip, &base, nullptr);
            if (!fn) {
                // Função folha: o endereço de volta está no topo da pilha.
                ctx.Rip = *reinterpret_cast<DWORD64 *>(ctx.Rsp);
                ctx.Rsp += 8;
            } else {
                PVOID handler = nullptr;
                DWORD64 frame = 0;
                RtlVirtualUnwind(UNW_FLAG_NHANDLER, base, ctx.Rip, fn, &ctx, &handler, &frame, nullptr);
            }
        }
    } __except (EXCEPTION_EXECUTE_HANDLER) {
    }
    return n;
}

// locationText: o local já escrito (qFatal: a mensagem e a linha do QML);
// sem ele, o módulo+deslocamento do endereço.
void writePending(const char *exception, const CONTEXT *context, DWORD64 address,
                  const char *locationText = nullptr)
{
    // Só o primeiro conta (o abort de depois de um parâmetro inválido, etc.).
    if (InterlockedExchange(&g_written, 1))
        return;
    char buffer[8192];
    char where[300];
    describe(address, where, sizeof(where));
    int len = snprintf(buffer, sizeof(buffer), "exception=%s\nlocation=%s\nstack=", exception,
                       locationText ? locationText : address ? where : "");
    if (context) {
        DWORD64 frames[40];
        const int n = walk(*context, frames, 40);
        for (int i = 0; i < n && len < int(sizeof(buffer)) - 400; ++i) {
            char frame[300];
            describe(frames[i], frame, sizeof(frame));
            len += snprintf(buffer + len, sizeof(buffer) - size_t(len), "%s%s", i ? " | " : "", frame);
        }
    }
    len += snprintf(buffer + len, sizeof(buffer) - size_t(len), "\n");
    const HANDLE file = CreateFileW(g_pendingPath, GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL,
                                    nullptr);
    if (file != INVALID_HANDLE_VALUE) {
        DWORD written = 0;
        WriteFile(file, buffer, DWORD(len), &written, nullptr);
        FlushFileBuffers(file);
        CloseHandle(file);
    }
}

LONG WINAPI onException(EXCEPTION_POINTERS *info)
{
    char code[16];
    snprintf(code, sizeof(code), "0x%08lX", info->ExceptionRecord->ExceptionCode);
    writePending(code, info->ContextRecord, reinterpret_cast<DWORD64>(info->ExceptionRecord->ExceptionAddress));
    return EXCEPTION_CONTINUE_SEARCH;
}

void currentStack(const char *exception)
{
    CONTEXT context{};
    RtlCaptureContext(&context);
    writePending(exception, &context, context.Rip);
}

void onAbort(int) { currentStack("abort"); }

void fatalReport(const QString &message, const QMessageLogContext &context)
{
    // "Object ... destroyed while one of its QML signal handlers is in
    // progress." + "NotificationsTab.qml:155": a primeira linha e o arquivo
    // do QML (ou do C++) que o Qt cita, numa linha só (sem quebras: o
    // pending.txt é chave=valor).
    QString first = message.section(u'\n', 0, 0).trimmed();
    first.replace(QRegularExpression(QStringLiteral("0x[0-9a-fA-F]+")), QStringLiteral("0x…"));
    const QRegularExpressionMatch qml = QRegularExpression(QStringLiteral("([\\w-]+\\.qml:\\d+)")).match(message);
    QString where = qml.hasMatch() ? qml.captured(1)
                  : context.file ? QStringLiteral("%1:%2").arg(QFileInfo(QString::fromUtf8(context.file)).fileName())
                                                         .arg(context.line)
                                 : QString();
    const QByteArray location = (where.isEmpty() ? first : where + QStringLiteral(" · ") + first).left(290).toUtf8();
    CONTEXT ctx{};
    RtlCaptureContext(&ctx);
    writePending("qFatal", &ctx, ctx.Rip, location.constData());
}

void onInvalidParameter(const wchar_t *, const wchar_t *, const wchar_t *, unsigned, uintptr_t)
{
    currentStack("invalid_param");
    abort();
}

QString pendingPath() { return dataDir() + QStringLiteral("/crash/pending.txt"); }

QString readTail(const QString &path, int chars)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return {};
    // Os últimos bytes, começando numa linha inteira.
    const qint64 want = qint64(chars) * 2;
    if (file.size() > want)
        file.seek(file.size() - want);
    QString text = QString::fromUtf8(file.readAll());
    if (file.size() > want) {
        const int cut = int(text.indexOf(u'\n'));
        if (cut >= 0)
            text = text.mid(cut + 1);
    }
    return text.right(chars);
}

QString osVersion() { return QSysInfo::prettyProductName().left(64); }

// Tira do texto que sai do PC a pasta do usuário (com / ou \) e o nome dele
// no Windows. O arquivo local fica como está.
QString scrub(QString text)
{
    // (padrão, troca), na ordem: a pasta antes, que contém o nome.
    static const QList<QPair<QRegularExpression, QString>> rules = [] {
        QList<QPair<QRegularExpression, QString>> out;
        const auto ci = QRegularExpression::CaseInsensitiveOption;
        const QString profile = qEnvironmentVariable("USERPROFILE");
        if (!profile.isEmpty()) {
            for (const QString &path : {QDir::toNativeSeparators(profile), QDir::fromNativeSeparators(profile)})
                out.append({QRegularExpression(QRegularExpression::escape(path), ci), QStringLiteral("%USERPROFILE%")});
        }
        const QString user = qEnvironmentVariable("USERNAME");
        if (!user.isEmpty()) {
            // Palavra inteira: "ana" não mexe em "banana".
            out.append({QRegularExpression(QStringLiteral("\\b%1\\b").arg(QRegularExpression::escape(user)), ci),
                        QStringLiteral("<usuario>")});
        }
        return out;
    }();
    for (const auto &[pattern, replacement] : rules)
        text.replace(pattern, replacement);
    return text;
}

// diagnostics.enabled do shell.json: o do usuário por cima do padrão ao lado
// do exe, como no Config. Lido direto do disco porque o vigia não tem Config.
bool uploadEnabled()
{
    wchar_t exe[MAX_PATH];
    GetModuleFileNameW(nullptr, exe, MAX_PATH);
    const QString exeDir = QFileInfo(QDir::fromNativeSeparators(QString::fromWCharArray(exe))).path();
    bool enabled = true;
    for (const QString &path : {exeDir + QStringLiteral("/config/shell.json"),
                                dataDir() + QStringLiteral("/Tamashi/shell.json")}) {
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly))
            continue;
        const QJsonValue value = QJsonDocument::fromJson(file.readAll())
                                     .object().value(QStringLiteral("diagnostics")).toObject()
                                     .value(QStringLiteral("enabled"));
        if (value.isBool())
            enabled = value.toBool();
    }
    return enabled;
}

} // namespace

QString dataDir()
{
    static const QString dir = QDir::fromNativeSeparators(QString::fromLocal8Bit(qgetenv("LOCALAPPDATA")))
                               + QStringLiteral("/Tamashi");
    return dir;
}

QString deviceId()
{
    static QString cached;
    if (!cached.isEmpty())
        return cached;
    QSettings settings(QStringLiteral("Tamashi"), QStringLiteral("Tamashi"));
    QUuid id = QUuid::fromString(settings.value(QStringLiteral("device/id")).toString());
    if (id.isNull()) {
        id = QUuid::createUuid();
        settings.setValue(QStringLiteral("device/id"), id.toString(QUuid::WithoutBraces));
        settings.sync();
    }
    cached = id.toString(QUuid::WithoutBraces);
    return cached;
}

void installLog()
{
    {
        QMutexLocker lock(&g_logMutex);
        openLog();
    }
    g_previous = qInstallMessageHandler(onMessage);
    qInfo().noquote() << "Tamashi" << TAMASHI_VERSION << "subindo," << osVersion() << "dispositivo" << deviceId();
}

void installCrashHandler()
{
    QDir().mkpath(dataDir() + QStringLiteral("/crash"));
    const std::wstring path = QDir::toNativeSeparators(pendingPath()).toStdWString();
    wcsncpy_s(g_pendingPath, path.c_str(), _TRUNCATE);
    SetUnhandledExceptionFilter(onException);
    signal(SIGABRT, onAbort);
    _set_invalid_parameter_handler(onInvalidParameter);
}

bool collectCrash(unsigned long exitCode, qint64 startedMs, qint64 endedMs)
{
    QFile pending(pendingPath());
    const bool hasPending = pending.exists();
    // Código de exceção do Windows (0xC...), breakpoint ou abort (3).
    const bool crashCode = (exitCode & 0xC0000000) == 0xC0000000 || exitCode == 0x80000003 || exitCode == 3;
    if (!hasPending && !crashCode)
        return false;

    QJsonObject report{
        {QStringLiteral("device_id"), deviceId()},
        {QStringLiteral("app_version"), QStringLiteral(TAMASHI_VERSION)},
        {QStringLiteral("os_version"), osVersion()},
        {QStringLiteral("exit_code"), exitCode ? QStringLiteral("0x%1").arg(exitCode, 8, 16, QLatin1Char('0'))
                                               : QString()},
        {QStringLiteral("uptime_s"), startedMs > 0 ? int(qMax<qint64>(0, (endedMs - startedMs) / 1000)) : 0},
        {QStringLiteral("crashed_at"), QDateTime::fromMSecsSinceEpoch(endedMs).toUTC().toString(Qt::ISODateWithMs)},
        {QStringLiteral("log_tail"), readTail(logPath(), kLogTailChars)},
    };
    if (hasPending && pending.open(QIODevice::ReadOnly)) {
        const QString text = QString::fromUtf8(pending.readAll());
        pending.close();
        for (const QString &line : text.split(u'\n')) {
            const int eq = int(line.indexOf(u'='));
            if (eq <= 0)
                continue;
            const QString key = line.left(eq), value = line.mid(eq + 1).trimmed();
            if (key == u"exception")
                report[QStringLiteral("exception")] = value.left(16);
            else if (key == u"location")
                report[QStringLiteral("location")] = value.left(300);
            else if (key == u"stack")
                report[QStringLiteral("stack")] = value.left(6000);
        }
    }
    QDir().mkpath(outboxDir());
    QFile out(outboxDir() + QStringLiteral("/%1.json").arg(endedMs));
    if (out.open(QIODevice::WriteOnly))
        out.write(QJsonDocument(report).toJson(QJsonDocument::Compact));
    QFile::remove(pendingPath());
    return true;
}

// ---- Envio ----------------------------------------------------------------

Uploader::Uploader(QObject *parent)
    : QObject(parent)
    , m_net(new QNetworkAccessManager(this))
{
    m_timer.setInterval(kUploadEveryMs);
    connect(&m_timer, &QTimer::timeout, this, [this] { runOnce(true); });
}

void Uploader::start()
{
    m_timer.start();
    // Um minuto depois de subir: a rede (e o resto do logon) já acordou.
    QTimer::singleShot(60000, this, [this] { runOnce(true); });
}

void Uploader::post(const QString &path, const QByteArray &body, std::function<void(bool)> then)
{
    QNetworkRequest req(QUrl(QString::fromLatin1(supabase::kUrl) + path));
    req.setRawHeader("apikey", supabase::kPublishableKey);
    req.setRawHeader("Prefer", "return=minimal");
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    req.setTransferTimeout(20000);
    QNetworkReply *reply = m_net->post(req, body);
    connect(reply, &QNetworkReply::finished, this, [reply, then] {
        reply->deleteLater();
        const bool ok = reply->error() == QNetworkReply::NoError;
        if (!ok)
            qWarning().noquote() << "diag: envio falhou" << reply->url().path() << reply->errorString();
        then(ok);
    });
}

void Uploader::runOnce(bool withLog, std::function<void()> done)
{
    if (m_running) {
        if (done)
            done();
        return;
    }
    // Desligado na Config: nada sai do PC (log e relatórios seguem em disco).
    // done vai pelo laço de eventos: no vigia e no --send-diag ele chama
    // quit(), que antes do exec() não faz nada.
    if (!uploadEnabled()) {
        if (done)
            QTimer::singleShot(0, this, done);
        return;
    }
    m_running = true;
    auto finish = [this, done] {
        m_running = false;
        if (done)
            done();
    };
    const QJsonObject ping{
        {QStringLiteral("p_id"), deviceId()},
        {QStringLiteral("p_version"), QStringLiteral(TAMASHI_VERSION)},
        {QStringLiteral("p_os"), osVersion()},
    };
    post(QStringLiteral("/rest/v1/rpc/device_seen"), QJsonDocument(ping).toJson(QJsonDocument::Compact),
         [this, withLog, finish](bool online) {
        // Sem rede: nada mais vai passar agora.
        if (!online)
            return finish();
        QStringList files;
        for (const QFileInfo &f : QDir(outboxDir()).entryInfoList({QStringLiteral("*.json")}, QDir::Files, QDir::Name))
            files << f.absoluteFilePath();
        sendCrashes(files, [this, withLog, finish] {
            if (withLog)
                sendLog(finish);
            else
                finish();
        });
    });
}

void Uploader::sendCrashes(QStringList files, std::function<void()> next)
{
    if (files.isEmpty())
        return next();
    const QString path = files.takeFirst();
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return sendCrashes(files, next);
    // O relatório fica em disco como foi montado; só o que sobe vai limpo.
    QJsonObject report = QJsonDocument::fromJson(file.readAll()).object();
    file.close();
    if (report.isEmpty())
        return sendCrashes(files, next); // estragado: fica onde está
    report[QStringLiteral("log_tail")] = scrub(report.value(QStringLiteral("log_tail")).toString());
    const QByteArray body = QJsonDocument(report).toJson(QJsonDocument::Compact);
    post(QStringLiteral("/rest/v1/crashes"), body, [this, files, next, path](bool ok) {
        if (!ok)
            return next();
        QFile::remove(path);
        sendCrashes(files, next);
    });
}

// Marca do que já subiu: "posição\nprimeira linha do arquivo" (girou o log,
// a primeira linha muda e recomeça do zero).
void Uploader::sendLog(std::function<void()> next)
{
    const QString markPath = dataDir() + QStringLiteral("/logs/sent.mark");
    QFile log(logPath());
    if (!log.open(QIODevice::ReadOnly))
        return next();
    const QByteArray first = log.readLine().trimmed();
    qint64 offset = 0;
    QFile mark(markPath);
    if (mark.open(QIODevice::ReadOnly)) {
        const QList<QByteArray> parts = mark.readAll().split('\n');
        if (parts.size() >= 2 && parts[1] == first)
            offset = parts[0].toLongLong();
        mark.close();
    }
    if (offset > log.size())
        offset = 0;

    // Até kLogChunksPerRound pedaços por rodada, cortados em fim de linha.
    QList<QPair<QByteArray, qint64>> chunks;
    for (int i = 0; i < kLogChunksPerRound && offset < log.size(); ++i) {
        log.seek(offset);
        QByteArray chunk = log.read(kLogChunkBytes);
        const qsizetype end = chunk.lastIndexOf('\n');
        if (end < 0)
            break; // linha ainda sendo escrita
        chunk.truncate(end + 1);
        offset += chunk.size();
        chunks.append({chunk, offset});
    }
    log.close();

    sendLogChunks(chunks, first, next);
}

void Uploader::sendLogChunks(QList<QPair<QByteArray, qint64>> chunks, QByteArray first, std::function<void()> next)
{
    if (chunks.isEmpty())
        return next();
    const QPair<QByteArray, qint64> chunk = chunks.takeFirst();
    const QByteArray bytes = chunk.first;
    const qint64 end = chunk.second;
    const QJsonObject row{
        {QStringLiteral("device_id"), deviceId()},
        {QStringLiteral("app_version"), QStringLiteral(TAMASHI_VERSION)},
        {QStringLiteral("content"), scrub(QString::fromUtf8(bytes))},
    };
    post(QStringLiteral("/rest/v1/device_logs"), QJsonDocument(row).toJson(QJsonDocument::Compact),
         [this, chunks, first, next, end](bool ok) {
        if (!ok)
            return next();
        QFile mark(dataDir() + QStringLiteral("/logs/sent.mark"));
        if (mark.open(QIODevice::WriteOnly))
            mark.write(QByteArray::number(end) + '\n' + first);
        sendLogChunks(chunks, first, next);
    });
}

} // namespace diag
