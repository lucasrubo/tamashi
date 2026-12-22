#include "diag.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMutex>
#include <QSysInfo>

#include <windows.h>

#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <cstring>

namespace diag {

namespace {

constexpr qint64 kLogRotateBytes = 2 * 1024 * 1024;
// Relatórios de crash guardados; os mais antigos saem.
constexpr int kMaxReports = 20;
constexpr int kLogTailChars = 16000;

QString logPath() { return dataDir() + QStringLiteral("/logs/tamashi.log"); }
QString reportsDir() { return dataDir() + QStringLiteral("/crash/reports"); }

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

} // namespace

QString dataDir()
{
    static const QString dir = QDir::fromNativeSeparators(QString::fromLocal8Bit(qgetenv("LOCALAPPDATA")))
                               + QStringLiteral("/Tamashi");
    return dir;
}

void installLog()
{
    {
        QMutexLocker lock(&g_logMutex);
        openLog();
    }
    g_previous = qInstallMessageHandler(onMessage);
    qInfo().noquote() << "Tamashi" << TAMASHI_VERSION << "subindo," << osVersion();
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
    QDir reports(reportsDir());
    reports.mkpath(QStringLiteral("."));
    QFile out(reports.filePath(QStringLiteral("%1.json").arg(endedMs)));
    if (out.open(QIODevice::WriteOnly))
        out.write(QJsonDocument(report).toJson());
    const QStringList saved = reports.entryList({QStringLiteral("*.json")}, QDir::Files, QDir::Name);
    for (int i = 0; i < saved.size() - kMaxReports; ++i)
        reports.remove(saved.at(i));
    QFile::remove(pendingPath());
    return true;
}

} // namespace diag
