#include "notifications.h"
#include "config/config.h"
#include "shell/launch.h"

#include <QCoreApplication>
#include <QFile>
#include <QtEndian>
#include <QJSEngine>
#include <QPair>
#include <QPointer>
#include <QSet>
#include <QUrl>
#include <QXmlStreamReader>

#include <windows.h>
#include <notificationactivationcallback.h>
#include <shellapi.h>
#include <shlobj.h>
#include <mmsystem.h>
#include <winsqlite/winsqlite3.h>

#include <winrt/Windows.ApplicationModel.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.UI.Notifications.Management.h>
#include <winrt/Windows.UI.Notifications.h>

#include <algorithm>
#include <chrono>
#include <map>
#include <mutex>
#include <thread>
#include <utility>

namespace wun = winrt::Windows::UI::Notifications;
namespace wunm = winrt::Windows::UI::Notifications::Management;

NotificationService *NotificationService::s_instance = nullptr;

namespace {
bool callActivator(const QString &aumid, const QString &args);
QString fromBase64(const char *s);
}

int runToastActivate(int argc, char *argv[])
{
    if (argc < 3)
        return 2;
    if (FAILED(CoInitializeEx(nullptr, COINIT_MULTITHREADED)))
        return 1;
    const bool ok = callActivator(fromBase64(argv[2]), argc >= 4 ? fromBase64(argv[3]) : QString());
    CoUninitialize();
    return ok ? 0 : 1;
}

namespace {

// Quantas a ilha mostra; a Central do Windows pode guardar bem mais.
constexpr int kMaxItems = 30;

QString accessName(wunm::UserNotificationListenerAccessStatus status)
{
    switch (status) {
    case wunm::UserNotificationListenerAccessStatus::Allowed: return QStringLiteral("allowed");
    case wunm::UserNotificationListenerAccessStatus::Denied: return QStringLiteral("denied");
    default: return QStringLiteral("unknown");
    }
}

// O clique de uma notificação, lido do XML dela no banco da Central de
// Notificações: o UserNotificationListener não entrega o launch nem ativa a
// notificação de outro app. Acha pela id e confere o app; senão, a do mesmo
// app que chegou mais perto do horário.
struct ToastClick
{
    QString link; // activationType="protocol": link de verdade (ms-screensketch:, https:...)
    QString args; // os outros: o launch, que vai para o ativador COM do app
};

ToastClick toastClick(uint id, const QString &aumid, qint64 timeMs)
{
    if (aumid.isEmpty())
        return {};
    const QString path = QString::fromLocal8Bit(qgetenv("LOCALAPPDATA"))
        + QStringLiteral("/Microsoft/Windows/Notifications/wpndatabase.db");
    sqlite3 *db = nullptr;
    if (sqlite3_open_v2(path.toUtf8().constData(), &db, SQLITE_OPEN_READONLY, nullptr) != SQLITE_OK) {
        sqlite3_close(db);
        return {};
    }
    sqlite3_busy_timeout(db, 200);

    // ArrivalTime é FILETIME (100 ns desde 1601).
    const qint64 fileTime = (timeMs + 11644473600000LL) * 10000LL;
    const char *sql =
        "SELECT n.Payload FROM Notification n JOIN NotificationHandler h ON h.RecordId = n.HandlerId "
        "WHERE h.PrimaryId = ?1 COLLATE NOCASE AND n.Type = 'toast' "
        "ORDER BY (n.Id = ?2) DESC, abs(n.ArrivalTime - ?3) LIMIT 1";
    QByteArray payload;
    sqlite3_stmt *stmt = nullptr;
    if (sqlite3_prepare_v2(db, sql, -1, &stmt, nullptr) == SQLITE_OK) {
        const QByteArray app = aumid.toUtf8();
        sqlite3_bind_text(stmt, 1, app.constData(), int(app.size()), SQLITE_TRANSIENT);
        sqlite3_bind_int64(stmt, 2, id);
        sqlite3_bind_int64(stmt, 3, fileTime);
        if (sqlite3_step(stmt) == SQLITE_ROW)
            payload = QByteArray(static_cast<const char *>(sqlite3_column_blob(stmt, 0)),
                                 sqlite3_column_bytes(stmt, 0));
    }
    sqlite3_finalize(stmt);
    sqlite3_close(db);

    QXmlStreamReader xml(payload);
    while (xml.readNextStartElement()) {
        if (xml.name() != u"toast")
            break;
        const auto attrs = xml.attributes();
        const QString launch = attrs.value(u"launch").toString();
        if (attrs.value(u"activationType") != u"protocol")
            return {{}, launch};
        // Só link de verdade: nada de caminho de arquivo, que o ShellExecute
        // executaria.
        const QUrl url(launch.trimmed());
        if (!url.isValid() || url.scheme().size() < 2 || url.isLocalFile())
            return {};
        return {launch.trimmed(), {}};
    }
    return {};
}

// O app é um item de shell:AppsFolder (dá para abrir por ele)? Apps que só
// registram o AUMID para as notificações (Thunderbird, Firefox:
// "ThunderbirdToast-<hash>") não são, e abrir dava "O Windows não pode
// encontrar shell:AppsFolder\...".
bool inAppsFolder(const QString &aumid)
{
    IShellItem *item = nullptr;
    if (FAILED(SHCreateItemInKnownFolder(FOLDERID_AppsFolder, 0,
                                         reinterpret_cast<LPCWSTR>(aumid.utf16()), IID_PPV_ARGS(&item))))
        return false;
    item->Release();
    return true;
}

// O ativador COM que o app registrou para as notificações
// (HKCU\Software\Classes\AppUserModelId\<AUMID>, valor CustomActivator).
bool toastActivator(const QString &aumid, CLSID *clsid)
{
    const std::wstring key = (QStringLiteral("Software\\Classes\\AppUserModelId\\") + aumid).toStdWString();
    wchar_t text[64] = {};
    DWORD size = sizeof(text);
    if (RegGetValueW(HKEY_CURRENT_USER, key.c_str(), L"CustomActivator", RRF_RT_REG_SZ, nullptr, text, &size)
        != ERROR_SUCCESS)
        return false;
    return SUCCEEDED(CLSIDFromString(text, clsid));
}

// Chama o ativador do app (COM já iniciado nesta thread).
bool callActivator(const QString &aumid, const QString &args)
{
    CLSID clsid;
    if (!toastActivator(aumid, &clsid))
        return false;
    INotificationActivationCallback *callback = nullptr;
    if (FAILED(CoCreateInstance(clsid, nullptr, CLSCTX_LOCAL_SERVER, IID_PPV_ARGS(&callback))))
        return false;
    const bool ok = SUCCEEDED(callback->Activate(reinterpret_cast<LPCWSTR>(aumid.utf16()),
                                                 reinterpret_cast<LPCWSTR>(args.utf16()), nullptr, 0));
    callback->Release();
    return ok;
}

QString toBase64(const QString &s)
{
    return QString::fromLatin1(s.toUtf8().toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals));
}

QString fromBase64(const char *s)
{
    return QString::fromUtf8(QByteArray::fromBase64(QByteArray(s), QByteArray::Base64UrlEncoding));
}

// Sem link: abre o app pelo shell:AppsFolder ou, se ele não estiver lá, como
// o Windows faz no clique: chama o ativador do app com o launch da
// notificação (o Thunderbird abre a mensagem). Numa thread à parte: abrir o
// app pode levar segundos. Elevado, o COM abriria o app como administrador:
// quem chama é uma cópia comum do tamashi.exe (--toast), aberta pelo Explorer.
void activateToast(const QString &aumid, const QString &args)
{
    std::thread([aumid, args] {
        if (FAILED(CoInitializeEx(nullptr, COINIT_MULTITHREADED)))
            return;
        bool done;
        if (inAppsFolder(aumid)) {
            done = launch::shellExecute(QStringLiteral("shell:AppsFolder\\") + aumid);
        } else if (launch::isElevated()) {
            CLSID clsid;
            done = toastActivator(aumid, &clsid)
                && launch::shellExecute(QCoreApplication::applicationFilePath(),
                                        QStringLiteral("--toast %1 %2").arg(toBase64(aumid), toBase64(args)));
        } else {
            done = callActivator(aumid, args);
        }
        if (!done)
            qWarning().noquote() << "notificações: não deu para abrir o app" << aumid;
        CoUninitialize();
    }).detach();
}

// Tag e grupo de uma notificação (o histórico do Windows remove por eles),
// lidos do banco da Central pela id. Vazios se não achar.
QPair<QString, QString> toastTagGroup(uint id)
{
    const QString path = QString::fromLocal8Bit(qgetenv("LOCALAPPDATA"))
        + QStringLiteral("/Microsoft/Windows/Notifications/wpndatabase.db");
    sqlite3 *db = nullptr;
    if (sqlite3_open_v2(path.toUtf8().constData(), &db, SQLITE_OPEN_READONLY, nullptr) != SQLITE_OK) {
        sqlite3_close(db);
        return {};
    }
    sqlite3_busy_timeout(db, 200);
    QPair<QString, QString> out;
    sqlite3_stmt *stmt = nullptr;
    if (sqlite3_prepare_v2(db, "SELECT Tag, \"Group\" FROM Notification WHERE Id = ?1", -1, &stmt, nullptr) == SQLITE_OK) {
        sqlite3_bind_int64(stmt, 1, id);
        if (sqlite3_step(stmt) == SQLITE_ROW) {
            const auto text = [&](int col) {
                const auto *p = sqlite3_column_text(stmt, col);
                return p ? QString::fromUtf8(reinterpret_cast<const char *>(p)) : QString();
            };
            out = {text(0), text(1)};
        }
    }
    sqlite3_finalize(stmt);
    sqlite3_close(db);
    return out;
}

QVariantMap read(const wun::UserNotification &n)
{
    QVariantMap item;
    item[QStringLiteral("id")] = n.Id();
    try {
        const auto info = n.AppInfo();
        const QString aumid = QString::fromStdWString(std::wstring(info.AppUserModelId()));
        item[QStringLiteral("aumid")] = aumid;
        // Ícone pelo item do shell:AppsFolder (provedor appicon, em base64url).
        item[QStringLiteral("icon")] = QStringLiteral("image://appicon/app/")
            + QString::fromLatin1(aumid.toUtf8().toBase64(QByteArray::Base64UrlEncoding));
        item[QStringLiteral("app")] = QString::fromStdWString(std::wstring(info.DisplayInfo().DisplayName()));
    } catch (...) {
        // Alguns remetentes (apps de sistema) não expõem AppInfo.
    }
    item[QStringLiteral("time")] = qreal(std::chrono::duration_cast<std::chrono::milliseconds>(
                                             winrt::clock::to_sys(n.CreationTime()).time_since_epoch()).count());
    try {
        const auto binding = n.Notification().Visual().GetBinding(wun::KnownNotificationBindings::ToastGeneric());
        if (binding) {
            QStringList texts;
            for (const auto &t : binding.GetTextElements())
                texts << QString::fromStdWString(std::wstring(t.Text())).trimmed();
            texts.removeAll(QString());
            item[QStringLiteral("title")] = texts.value(0);
            item[QStringLiteral("body")] = texts.mid(1).join(u'\n');
        }
    } catch (...) {
    }
    return item;
}

// O som da notificação (assets/sounds/notify.wav, ao lado do exe), lido uma
// vez e tocado da memória pelo PlaySound: começa na hora. O MCI com mp3 abria
// o DirectShow na primeira notificação, atrasava muito e às vezes nem tocava.
// O WAV com as amostras multiplicadas pelo volume (PCM de 16 bits; outro
// formato toca como está).
QByteArray scaled(const QByteArray &wav, int volume)
{
    QByteArray out = wav;
    if (volume >= 100 || out.size() < 12)
        return out;
    const qreal gain = volume / 100.0;
    bool pcm16 = false;
    qsizetype at = 12;
    while (at + 8 <= out.size()) {
        const QByteArray id = out.mid(at, 4);
        const quint32 size = qFromLittleEndian<quint32>(out.constData() + at + 4);
        const qsizetype body = at + 8;
        if (id == "fmt " && body + 16 <= out.size())
            pcm16 = qFromLittleEndian<quint16>(out.constData() + body) == 1
                 && qFromLittleEndian<quint16>(out.constData() + body + 14) == 16;
        if (id == "data" && pcm16) {
            auto *s = reinterpret_cast<qint16 *>(out.data() + body);
            const qsizetype n = qMin<qsizetype>(size, out.size() - body) / 2;
            for (qsizetype i = 0; i < n; ++i)
                s[i] = qint16(qBound(-32768.0, s[i] * gain, 32767.0));
            break;
        }
        at = body + size + (size & 1);
    }
    return out;
}

// Volume em Config > Notificações (0 = mudo).
void playSound()
{
    static const QByteArray wav = [] {
        QFile f(QCoreApplication::applicationDirPath() + QStringLiteral("/assets/sounds/notify.wav"));
        return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
    }();
    if (wav.isEmpty())
        return;
    const int volume = qBound(0, Config::instance() ? Config::instance()->shell().value(QStringLiteral("notifications")).toMap()
                                      .value(QStringLiteral("volume"), 100).toInt() : 100, 100);
    if (volume == 0)
        return;
    // O PlaySound assíncrono lê da memória enquanto toca: cada volume fica
    // guardado (no máximo 101 cópias pequenas).
    static std::mutex lock;
    static std::map<int, QByteArray> cache;
    std::lock_guard guard(lock);
    QByteArray &buf = cache[volume];
    if (buf.isEmpty())
        buf = scaled(wav, volume);
    PlaySoundW(reinterpret_cast<LPCWSTR>(buf.constData()), nullptr, SND_MEMORY | SND_ASYNC | SND_NODEFAULT);
}

} // namespace

NotificationService::NotificationService(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    m_thread = std::thread([this] { run(); });
}

NotificationService::~NotificationService()
{
    {
        std::lock_guard lock(m_lock);
        m_stop = true;
    }
    m_wake.notify_all();
    if (m_thread.joinable())
        m_thread.join();
    if (s_instance == this)
        s_instance = nullptr;
}

NotificationService *NotificationService::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

void NotificationService::run()
{
    winrt::init_apartment(winrt::apartment_type::multi_threaded);
    wunm::UserNotificationListener listener{nullptr};
    try {
        listener = wunm::UserNotificationListener::Current();
        if (listener.GetAccessStatus() == wunm::UserNotificationListenerAccessStatus::Unspecified)
            listener.RequestAccessAsync().get();
    } catch (...) {
        listener = nullptr;
    }

    QPointer<NotificationService> self(this);
    std::unique_lock lock(m_lock);
    while (!m_stop) {
        const auto remove = std::exchange(m_remove, {});
        const bool removeAll = std::exchange(m_removeAll, false);
        const QStringList clearApps = std::exchange(m_clearApps, {});
        lock.unlock();

        QVariantList items;
        QString access = QStringLiteral("unknown");
        bool readOk = true;
        if (listener) {
            try {
                if (removeAll)
                    listener.ClearNotifications();
                for (const auto &[id, app] : remove)
                    listener.RemoveNotification(id);
            } catch (...) {
            }
            // O listener, num app fora da Store, aceita o pedido e não tira
            // nada da Central. O histórico de cada app tira de verdade.
            // Um app que falha não segura os outros.
            for (const QString &app : clearApps) {
                try {
                    wun::ToastNotificationManager::History().Clear(winrt::hstring(app.toStdWString()));
                } catch (...) {
                }
            }
            for (const auto &[id, app] : remove) {
                const auto [tag, group] = toastTagGroup(id);
                if (app.isEmpty() || tag.isEmpty())
                    continue;
                try {
                    wun::ToastNotificationManager::History().Remove(winrt::hstring(tag.toStdWString()),
                        winrt::hstring(group.toStdWString()), winrt::hstring(app.toStdWString()));
                } catch (...) {
                }
            }
            try {
                const auto status = listener.GetAccessStatus();
                access = accessName(status);
                if (status == wunm::UserNotificationListenerAccessStatus::Allowed) {
                    for (const auto &n : listener.GetNotificationsAsync(wun::NotificationKinds::Toast).get())
                        items << read(n);
                }
            } catch (...) {
                // A Central às vezes falha numa leitura isolada; tenta de novo.
                // Sem aplicar: a lista vazia (ou pela metade) apagava as
                // notificações e, na leitura seguinte, todas voltavam como
                // novas (bolha piscando, som e resumo de novo).
                readOk = false;
            }
        }
        std::sort(items.begin(), items.end(), [](const QVariant &a, const QVariant &b) {
            return a.toMap().value(QStringLiteral("time")).toReal() > b.toMap().value(QStringLiteral("time")).toReal();
        });
        if (items.size() > kMaxItems)
            items.resize(kMaxItems);
        if (readOk) {
            QMetaObject::invokeMethod(QCoreApplication::instance(), [self, items, access] {
                if (self)
                    self->apply(items, access);
            }, Qt::QueuedConnection);
        }

        lock.lock();
        m_wake.wait_for(lock, std::chrono::milliseconds(400), [this] { return m_stop || m_removeAll || !m_remove.empty(); });
    }
    lock.unlock();
    winrt::uninit_apartment();
}

void NotificationService::apply(const QVariantList &polled, const QString &access)
{
    // Uma leitura que começou antes de um dismiss ainda traz a dispensada:
    // sem o filtro ela voltaria e contaria como nova.
    QVariantList items;
    for (const QVariant &v : polled) {
        if (!m_dismissed.contains(v.toMap().value(QStringLiteral("id")).toUInt()))
            items << v;
    }

    if (access != m_access) {
        m_access = access;
        emit accessChanged();
    }

    QSet<uint> known;
    for (const QVariant &v : std::as_const(m_items))
        known.insert(v.toMap().value(QStringLiteral("id")).toUInt());
    QVariantList fresh;
    for (const QVariant &v : items) {
        if (!known.contains(v.toMap().value(QStringLiteral("id")).toUInt()))
            fresh << v;
    }
    const bool changed = items != m_items;
    m_items = items;
    if (changed)
        emit itemsChanged();

    // A primeira leitura só marca o que já estava lá.
    if (!m_primed) {
        m_primed = true;
        return;
    }
    // Sumiram da Central (vistas no Windows, dispensadas): não contam mais.
    const int unread = std::min(m_unread + int(fresh.size()), int(m_items.size()));
    if (unread != m_unread) {
        m_unread = unread;
        emit unreadChanged();
    }
    const bool enabled = Config::instance()->shell().value(QStringLiteral("notifications")).toMap()
                             .value(QStringLiteral("enabled"), true).toBool();
    if (enabled && !fresh.isEmpty())
        playSound();
    // Mais antiga primeiro, para a última a explodir ser a mais nova.
    for (auto it = fresh.crbegin(); it != fresh.crend(); ++it) {
        const QVariantMap m = it->toMap();
        emit arrived(m.value(QStringLiteral("app")).toString(), m.value(QStringLiteral("title")).toString(),
                     m.value(QStringLiteral("body")).toString());
    }
}

void NotificationService::previewSound()
{
    playSound();
}

void NotificationService::markRead()
{
    if (m_unread == 0)
        return;
    m_unread = 0;
    emit unreadChanged();
}

void NotificationService::dismiss(uint id)
{
    QVariantList items;
    QString app;
    for (const QVariant &v : std::as_const(m_items)) {
        const QVariantMap m = v.toMap();
        if (m.value(QStringLiteral("id")).toUInt() != id)
            items << v;
        else
            app = m.value(QStringLiteral("aumid")).toString();
    }
    m_items = items;
    m_dismissed.insert(id);
    emit itemsChanged();
    {
        std::lock_guard lock(m_lock);
        m_remove.emplace_back(id, app);
    }
    m_wake.notify_all();
}

void NotificationService::clear()
{
    QStringList apps;
    for (const QVariant &v : std::as_const(m_items)) {
        const QVariantMap m = v.toMap();
        m_dismissed.insert(m.value(QStringLiteral("id")).toUInt());
        const QString app = m.value(QStringLiteral("aumid")).toString();
        if (!app.isEmpty() && !apps.contains(app))
            apps << app;
    }
    m_items.clear();
    emit itemsChanged();
    markRead();
    {
        std::lock_guard lock(m_lock);
        m_removeAll = true;
        m_clearApps << apps;
    }
    m_wake.notify_all();
}

void NotificationService::open(uint id)
{
    // Chamado do clique no cartão: abrir (o ShellExecute roda um laço de
    // mensagens) e tirar da lista destruíam o cartão com o onClicked dele
    // ainda rodando, e o Qt abortava o Tamashi. Tudo na próxima volta.
    QMetaObject::invokeMethod(this, [this, id] { openNow(id); }, Qt::QueuedConnection);
}

void NotificationService::openNow(uint id)
{
    for (const QVariant &v : std::as_const(m_items)) {
        const QVariantMap m = v.toMap();
        if (m.value(QStringLiteral("id")).toUInt() != id)
            continue;
        const QString aumid = m.value(QStringLiteral("aumid")).toString();
        // Como clicar na notificação do Windows: o link dela (o print abre a
        // imagem no app de captura); sem link, só o app.
        const ToastClick click = toastClick(id, aumid, qint64(m.value(QStringLiteral("time")).toDouble()));
        if (!click.link.isEmpty())
            launch::openLater(click.link);
        else if (!aumid.isEmpty())
            activateToast(aumid, click.args);
        break;
    }
    dismiss(id);
}
