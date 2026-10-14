#include "notifications.h"
#include "config.h"

#include <QCoreApplication>
#include <QDir>
#include <QJSEngine>
#include <QPointer>
#include <QSet>

#include <windows.h>
#include <shellapi.h>
#include <mmsystem.h>

#include <winrt/Windows.ApplicationModel.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.UI.Notifications.Management.h>
#include <winrt/Windows.UI.Notifications.h>

#include <algorithm>
#include <chrono>
#include <utility>

namespace wun = winrt::Windows::UI::Notifications;
namespace wunm = winrt::Windows::UI::Notifications::Management;

NotificationService *NotificationService::s_instance = nullptr;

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

// O som da notificação (assets/sounds/notify.mp3, ao lado do exe) pelo MCI:
// toca sem bloquear e sem precisar do Qt Multimedia.
void playSound()
{
    static bool opened = false;
    if (!opened) {
        const QString path = QCoreApplication::applicationDirPath() + QStringLiteral("/assets/sounds/notify.mp3");
        const std::wstring open = L"open \"" + QDir::toNativeSeparators(path).toStdWString()
                                + L"\" type mpegvideo alias tamashiNotify";
        opened = mciSendStringW(open.c_str(), nullptr, 0, nullptr) == 0;
        if (!opened)
            return;
    }
    mciSendStringW(L"play tamashiNotify from 0", nullptr, 0, nullptr);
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
        const std::vector<uint> remove = std::exchange(m_remove, {});
        const bool removeAll = std::exchange(m_removeAll, false);
        lock.unlock();

        QVariantList items;
        QString access = QStringLiteral("unknown");
        if (listener) {
            try {
                if (removeAll)
                    listener.ClearNotifications();
                for (uint id : remove)
                    listener.RemoveNotification(id);
                const auto status = listener.GetAccessStatus();
                access = accessName(status);
                if (status == wunm::UserNotificationListenerAccessStatus::Allowed) {
                    for (const auto &n : listener.GetNotificationsAsync(wun::NotificationKinds::Toast).get())
                        items << read(n);
                }
            } catch (...) {
                // A Central às vezes falha numa leitura isolada; tenta de novo.
            }
        }
        std::sort(items.begin(), items.end(), [](const QVariant &a, const QVariant &b) {
            return a.toMap().value(QStringLiteral("time")).toReal() > b.toMap().value(QStringLiteral("time")).toReal();
        });
        if (items.size() > kMaxItems)
            items.resize(kMaxItems);
        QMetaObject::invokeMethod(QCoreApplication::instance(), [self, items, access] {
            if (self)
                self->apply(items, access);
        }, Qt::QueuedConnection);

        lock.lock();
        m_wake.wait_for(lock, std::chrono::seconds(1), [this] { return m_stop || m_removeAll || !m_remove.empty(); });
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
    for (const QVariant &v : std::as_const(m_items)) {
        if (v.toMap().value(QStringLiteral("id")).toUInt() != id)
            items << v;
    }
    m_items = items;
    m_dismissed.insert(id);
    emit itemsChanged();
    {
        std::lock_guard lock(m_lock);
        m_remove.push_back(id);
    }
    m_wake.notify_all();
}

void NotificationService::clear()
{
    for (const QVariant &v : std::as_const(m_items))
        m_dismissed.insert(v.toMap().value(QStringLiteral("id")).toUInt());
    m_items.clear();
    emit itemsChanged();
    markRead();
    {
        std::lock_guard lock(m_lock);
        m_removeAll = true;
    }
    m_wake.notify_all();
}

void NotificationService::open(uint id)
{
    for (const QVariant &v : std::as_const(m_items)) {
        const QVariantMap m = v.toMap();
        if (m.value(QStringLiteral("id")).toUInt() != id)
            continue;
        const QString aumid = m.value(QStringLiteral("aumid")).toString();
        if (!aumid.isEmpty()) {
            const std::wstring target = (QStringLiteral("shell:AppsFolder\\") + aumid).toStdWString();
            ShellExecuteW(nullptr, L"open", target.c_str(), nullptr, nullptr, SW_SHOWNORMAL);
        }
        break;
    }
    dismiss(id);
}
