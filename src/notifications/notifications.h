#pragma once

#include <QObject>
#include <QSet>
#include <QStringList>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

#include <condition_variable>
#include <mutex>
#include <thread>

class QQmlEngine;
class QJSEngine;

// tamashi.exe --toast <aumid> <launch> (base64url): chama o ativador de
// notificação do app. O Tamashi elevado abre esta cópia comum pelo Explorer,
// para o app não abrir como administrador.
int runToastActivate(int argc, char *argv[]);

// Notificações do Windows (as da Central de Notificações), lidas pelo
// UserNotificationListener. O evento NotificationChanged não chega a apps
// sem pacote, então uma thread confere a lista a cada 400 ms e compara.
class NotificationService : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Notifications)
    QML_SINGLETON
    // Mais novas primeiro: {id, app, aumid, icon, title, body, time (epoch ms)}.
    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)
    // Chegaram desde a última vez que a lista foi vista (markRead).
    Q_PROPERTY(int unread READ unread NOTIFY unreadChanged)
    // "allowed", "denied" (Privacidade > Notificações) ou "unknown".
    Q_PROPERTY(QString access READ access NOTIFY accessChanged)

public:
    explicit NotificationService(QObject *parent);
    ~NotificationService() override;

    static NotificationService *create(QQmlEngine *, QJSEngine *);

    QVariantList items() const { return m_items; }
    int unread() const { return m_unread; }
    QString access() const { return m_access; }

    Q_INVOKABLE void markRead();
    // Toca o som da notificação no volume da Config (para testar).
    Q_INVOKABLE void previewSound();
    // Tira da Central de Notificações do Windows também.
    Q_INVOKABLE void dismiss(uint id);
    Q_INVOKABLE void clear();
    // Abre o app que mandou e tira a notificação.
    Q_INVOKABLE void open(uint id);

signals:
    void itemsChanged();
    void unreadChanged();
    void accessChanged();
    // Uma notificação nova (não as que já estavam lá quando o Tamashi abriu).
    void arrived(const QString &app, const QString &title, const QString &body);

private:
    void openNow(uint id);
    void run();
    void apply(const QVariantList &items, const QString &access);

    static NotificationService *s_instance;
    QVariantList m_items;
    int m_unread = 0;
    QString m_access = QStringLiteral("unknown");
    bool m_primed = false;
    // Dispensadas pela ilha (ids não se repetem numa sessão do Windows).
    QSet<uint> m_dismissed;

    std::thread m_thread;
    std::mutex m_lock;
    std::condition_variable m_wake;
    bool m_stop = false;
    // Pedidos do QML para a thread do WinRT: remover {id, app}, ou tudo
    // (com os apps que estavam na lista).
    std::vector<std::pair<uint, QString>> m_remove;
    bool m_removeAll = false;
    QStringList m_clearApps;
};
