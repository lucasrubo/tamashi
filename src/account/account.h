#pragma once

#include <QObject>
#include <QString>
#include <QtQml/qqmlregistration.h>

#include <functional>

class QNetworkAccessManager;
class QJsonValue;
class QJsonObject;
class QQmlEngine;
class QJSEngine;

// WM_COPYDATA do tamashi://entrar?codigo=... para a cópia aberta (dwData).
constexpr unsigned long kLoginMessage = 0x544C4731; // "TLG1"

// Conta do site no app (parte 4 das contas). Entrar abre o site com um
// desafio (PKCE); logado lá, o navegador devolve tamashi://entrar?codigo=...
// e o app troca código + segredo por um token próprio, guardado cifrado
// (DPAPI) em %APPDATA%/Tamashi. O perfil vem do servidor só ao abrir o
// Tamashi (e ao entrar); a foto fica em cache no disco.
//
// state: "signedOut" (pede para entrar), "waiting" (site aberto, esperando
// o navegador voltar), "queued" (conta na fila do beta) ou "ready".
class Account : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QString state READ state NOTIFY changed)
    Q_PROPERTY(bool locked READ locked NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString username READ username NOTIFY changed)
    Q_PROPERTY(QString email READ email NOTIFY changed)
    // file:///.../avatar.png?v=N, ou vazio sem foto.
    Q_PROPERTY(QString avatar READ avatar NOTIFY changed)
    Q_PROPERTY(int queuePosition READ queuePosition NOTIFY changed)
    Q_PROPERTY(int queueTotal READ queueTotal NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)

public:
    explicit Account(QObject *parent);
    ~Account() override;

    static Account *instance() { return s_instance; }
    static Account *create(QQmlEngine *, QJSEngine *);

    QString state() const { return m_state; }
    bool locked() const { return m_state != QLatin1String("ready"); }
    bool busy() const { return m_busy; }
    QString username() const { return m_username; }
    QString email() const { return m_email; }
    QString avatar() const;
    int queuePosition() const { return m_position; }
    int queueTotal() const { return m_total; }
    QString error() const { return m_error; }

    // Abre o site para entrar (de novo, se já estava esperando).
    Q_INVOKABLE void signIn();
    Q_INVOKABLE void cancelSignIn();
    Q_INVOKABLE void signOut();
    // Lê o perfil de novo (ao abrir o Tamashi; na fila, "Verificar de novo").
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void openAccountPage();

    // tamashi://entrar?codigo=... (da linha de comando ou de outra cópia).
    void handleUrl(const QString &url);
    // Token da sessão do app (só C++: o feedback vai com a conta).
    QString token() const { return m_token; }

signals:
    void changed();
    // Acabou de entrar (a ilha mostra quem é).
    void signedIn();

private:
    void rpc(const QString &fn, const QJsonObject &args, std::function<void(bool ok, const QJsonValue &)> done);
    void applyProfile(const QJsonObject &p, bool fromServer);
    void fetchAvatar(const QString &url);
    void setState(const QString &state);
    void setError(const QString &error);
    bool load();
    void save() const;
    void clearSession();
    static void registerProtocol();

    static Account *s_instance;
    QNetworkAccessManager *m_net = nullptr;
    QString m_dir;
    QString m_state = QStringLiteral("signedOut");
    QString m_token;
    QString m_verifier;
    bool m_busy = false;
    QString m_username;
    QString m_email;
    QString m_avatarUrl;   // do perfil (Google, Discord, Storage)
    int m_avatarRevision = 0;
    bool m_hasAvatarFile = false;
    QString m_beta;
    int m_position = 0;
    int m_total = 0;
    QString m_error;
};
