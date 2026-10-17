#include "account.h"

#include "diag/diag.h"
#include "updater/supabase.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QImage>
#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QPainter>
#include <QPainterPath>
#include <QRandomGenerator>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>
#include <QUrlQuery>

#include <windows.h>
#include <dpapi.h>

Account *Account::s_instance = nullptr;

namespace {

// Site do Tamashi (o mesmo SITE_URL da Vercel).
constexpr auto kSiteUrl = "https://tamashi.rubo.tec.br";
// O segredo do desafio vale enquanto o código do site vale (5 min), com folga.
constexpr qint64 kVerifierTtlMs = 15 * 60 * 1000;

QByteArray base64url(const QByteArray &bytes)
{
    return bytes.toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals);
}

// DPAPI: só este usuário do Windows, neste PC, decifra.
QByteArray protect(const QByteArray &plain)
{
    DATA_BLOB in{DWORD(plain.size()), reinterpret_cast<BYTE *>(const_cast<char *>(plain.data()))};
    DATA_BLOB out{};
    if (!CryptProtectData(&in, L"Tamashi", nullptr, nullptr, nullptr, CRYPTPROTECT_UI_FORBIDDEN, &out))
        return {};
    QByteArray result(reinterpret_cast<const char *>(out.pbData), int(out.cbData));
    LocalFree(out.pbData);
    return result;
}

QByteArray unprotect(const QByteArray &cipher)
{
    DATA_BLOB in{DWORD(cipher.size()), reinterpret_cast<BYTE *>(const_cast<char *>(cipher.data()))};
    DATA_BLOB out{};
    if (!CryptUnprotectData(&in, nullptr, nullptr, nullptr, nullptr, CRYPTPROTECT_UI_FORBIDDEN, &out))
        return {};
    QByteArray result(reinterpret_cast<const char *>(out.pbData), int(out.cbData));
    SecureZeroMemory(out.pbData, out.cbData);
    LocalFree(out.pbData);
    return result;
}

QSettings &settings()
{
    static QSettings s(QStringLiteral("Tamashi"), QStringLiteral("Tamashi"));
    return s;
}

} // namespace

Account::Account(QObject *parent)
    : QObject(parent)
    , m_net(new QNetworkAccessManager(this))
    , m_dir(QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation))
{
    s_instance = this;
    QDir().mkpath(m_dir);
    registerProtocol();

    // Login começado antes de fechar o Tamashi: o navegador pode voltar
    // depois, numa cópia nova.
    const qint64 at = settings().value(QStringLiteral("account/verifierAt")).toLongLong();
    if (QDateTime::currentMSecsSinceEpoch() - at < kVerifierTtlMs)
        m_verifier = settings().value(QStringLiteral("account/verifier")).toString();

    if (load()) {
        setState(m_beta == QLatin1String("liberado") ? QStringLiteral("ready") : QStringLiteral("queued"));
        // O perfil (e a foto, se mudou) só ao abrir o Tamashi.
        QMetaObject::invokeMethod(this, &Account::refresh, Qt::QueuedConnection);
    } else if (!m_verifier.isEmpty()) {
        m_state = QStringLiteral("waiting");
    }
}

Account::~Account()
{
    if (s_instance == this)
        s_instance = nullptr;
}

Account *Account::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

QString Account::avatar() const
{
    if (!m_hasAvatarFile)
        return {};
    return QUrl::fromLocalFile(m_dir + QStringLiteral("/avatar.png")).toString()
        + QStringLiteral("?v=") + QString::number(m_avatarRevision);
}

void Account::signIn()
{
    // Segredo novo a cada tentativa; o site só recebe o hash dele.
    QByteArray raw(32, Qt::Uninitialized);
    QRandomGenerator::system()->fillRange(reinterpret_cast<quint32 *>(raw.data()), raw.size() / 4);
    m_verifier = QString::fromLatin1(base64url(raw));
    settings().setValue(QStringLiteral("account/verifier"), m_verifier);
    settings().setValue(QStringLiteral("account/verifierAt"), QDateTime::currentMSecsSinceEpoch());
    settings().sync();

    const QByteArray challenge = base64url(QCryptographicHash::hash(m_verifier.toLatin1(), QCryptographicHash::Sha256));
    QDesktopServices::openUrl(QUrl(QString::fromLatin1(kSiteUrl) + QStringLiteral("/app/conectar?desafio=")
                                   + QString::fromLatin1(challenge)));
    setError({});
    setState(QStringLiteral("waiting"));
}

void Account::cancelSignIn()
{
    m_verifier.clear();
    settings().remove(QStringLiteral("account/verifier"));
    settings().remove(QStringLiteral("account/verifierAt"));
    setError({});
    setState(QStringLiteral("signedOut"));
}

void Account::handleUrl(const QString &raw)
{
    const QUrl url(raw.trimmed());
    if (url.scheme() != QLatin1String("tamashi") || url.host() != QLatin1String("entrar"))
        return;
    const QString code = QUrlQuery(url).queryItemValue(QStringLiteral("codigo"));
    static const QRegularExpression hex48(QStringLiteral("^[0-9a-f]{48}$"));
    if (!hex48.match(code).hasMatch())
        return;
    if (m_verifier.isEmpty()) {
        // Link de outro login (ou velho): pede para começar daqui.
        setError(tr("Esse link não é deste Tamashi. Clique em Entrar de novo."));
        if (m_token.isEmpty())
            setState(QStringLiteral("signedOut"));
        return;
    }

    QJsonObject args{{QStringLiteral("p_codigo"), code},
                     {QStringLiteral("p_verificador"), m_verifier},
                     {QStringLiteral("p_dispositivo"), diag::deviceId()}};
    m_busy = true;
    emit changed();
    rpc(QStringLiteral("app_login_trocar"), args, [this](bool ok, const QJsonValue &v) {
        m_busy = false;
        if (!ok) {
            setError(tr("Sem conexão com o Tamashi agora. Tente de novo."));
            emit changed();
            return;
        }
        const QString token = v.toString();
        if (token.isEmpty()) {
            cancelSignIn();
            setError(tr("O link expirou. Clique em Entrar de novo."));
            return;
        }
        m_verifier.clear();
        settings().remove(QStringLiteral("account/verifier"));
        settings().remove(QStringLiteral("account/verifierAt"));
        m_token = token;
        save();
        qInfo() << "conta: entrou no app";
        refresh();
        emit signedIn();
    });
}

void Account::refresh()
{
    if (m_token.isEmpty())
        return;
    m_busy = true;
    emit changed();
    rpc(QStringLiteral("app_eu"), {{QStringLiteral("p_token"), m_token}}, [this](bool ok, const QJsonValue &v) {
        m_busy = false;
        if (!ok) {
            // Offline: segue com o perfil guardado.
            emit changed();
            return;
        }
        const QJsonArray rows = v.toArray();
        if (rows.isEmpty()) {
            // Token revogado (saiu pelo site, conta excluída): entra de novo.
            qInfo() << "conta: sessão do app não vale mais";
            clearSession();
            setState(QStringLiteral("signedOut"));
            return;
        }
        applyProfile(rows.first().toObject(), true);
        save();
    });
}

void Account::applyProfile(const QJsonObject &p, bool fromServer)
{
    m_username = p.value(QStringLiteral("username")).toString();
    m_email = p.value(QStringLiteral("email")).toString();
    m_beta = p.value(QStringLiteral("beta")).toString();
    m_position = p.value(QStringLiteral("posicao")).toInt();
    m_total = p.value(QStringLiteral("total")).toInt();
    const QString url = p.value(QStringLiteral("avatar_url")).toString();
    m_hasAvatarFile = QFile::exists(m_dir + QStringLiteral("/avatar.png"));
    if (fromServer && (url != m_avatarUrl || !m_hasAvatarFile)) {
        m_avatarUrl = url;
        fetchAvatar(url);
    } else {
        m_avatarUrl = url;
    }
    setError({});
    setState(m_beta == QLatin1String("liberado") ? QStringLiteral("ready") : QStringLiteral("queued"));
    emit changed();
}

void Account::fetchAvatar(const QString &url)
{
    const QString path = m_dir + QStringLiteral("/avatar.png");
    if (url.isEmpty()) {
        QFile::remove(path);
        m_hasAvatarFile = false;
        emit changed();
        return;
    }
    QNetworkRequest req{QUrl(url)};
    req.setTransferTimeout(30000);
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    QNetworkReply *reply = m_net->get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply, path] {
        reply->deleteLater();
        // Até 5 MB; guarda em PNG pequeno (vale também como checagem de imagem).
        const QByteArray bytes = reply->error() == QNetworkReply::NoError ? reply->read(5 * 1024 * 1024) : QByteArray();
        QImage img = QImage::fromData(bytes);
        if (img.isNull()) {
            qWarning() << "conta: não baixou a foto" << reply->errorString();
            return;
        }
        // Redonda já no arquivo: o QML só mostra.
        img = img.scaled(128, 128, Qt::KeepAspectRatioByExpanding, Qt::SmoothTransformation)
                  .copy(0, 0, 128, 128);
        QImage round(128, 128, QImage::Format_ARGB32_Premultiplied);
        round.fill(Qt::transparent);
        {
            QPainter painter(&round);
            painter.setRenderHint(QPainter::Antialiasing);
            QPainterPath circle;
            circle.addEllipse(0, 0, 128, 128);
            painter.setClipPath(circle);
            painter.drawImage(QPoint(0, 0), img);
        }
        if (round.save(path, "PNG")) {
            m_hasAvatarFile = true;
            ++m_avatarRevision;
            emit changed();
        }
    });
}

void Account::signOut()
{
    if (!m_token.isEmpty())
        rpc(QStringLiteral("app_sair"), {{QStringLiteral("p_token"), m_token}}, [](bool, const QJsonValue &) {});
    qInfo() << "conta: saiu no app";
    clearSession();
    setState(QStringLiteral("signedOut"));
}

void Account::openAccountPage()
{
    QDesktopServices::openUrl(QUrl(QString::fromLatin1(kSiteUrl) + QStringLiteral("/conta")));
}

void Account::rpc(const QString &fn, const QJsonObject &args, std::function<void(bool, const QJsonValue &)> done)
{
    QNetworkRequest req(QUrl(QString::fromLatin1(supabase::kUrl) + QStringLiteral("/rest/v1/rpc/") + fn));
    req.setRawHeader("apikey", supabase::kPublishableKey);
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    req.setTransferTimeout(20000);
    QNetworkReply *reply = m_net->post(req, QJsonDocument(args).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::finished, this, [reply, fn, done = std::move(done)] {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            qWarning() << "conta:" << fn << "falhou" << reply->errorString();
            done(false, {});
            return;
        }
        // Escalar (texto/null) ou lista: o PostgREST devolve JSON puro.
        const QByteArray body = reply->readAll();
        const QJsonDocument doc = QJsonDocument::fromJson("[" + body + "]");
        const QJsonArray wrap = doc.array();
        done(true, wrap.isEmpty() ? QJsonValue() : wrap.first());
    });
}

void Account::setState(const QString &state)
{
    if (m_state == state)
        return;
    m_state = state;
    emit changed();
}

void Account::setError(const QString &error)
{
    if (m_error == error)
        return;
    m_error = error;
    emit changed();
}

bool Account::load()
{
    QFile f(m_dir + QStringLiteral("/conta.dat"));
    if (!f.open(QIODevice::ReadOnly))
        return false;
    const QJsonObject o = QJsonDocument::fromJson(unprotect(f.readAll())).object();
    m_token = o.value(QStringLiteral("token")).toString();
    if (m_token.isEmpty())
        return false;
    applyProfile(o.value(QStringLiteral("profile")).toObject(), false);
    return true;
}

void Account::save() const
{
    const QJsonObject profile{{QStringLiteral("username"), m_username},
                              {QStringLiteral("email"), m_email},
                              {QStringLiteral("avatar_url"), m_avatarUrl},
                              {QStringLiteral("beta"), m_beta},
                              {QStringLiteral("posicao"), m_position},
                              {QStringLiteral("total"), m_total}};
    const QByteArray plain = QJsonDocument(QJsonObject{{QStringLiteral("token"), m_token},
                                                       {QStringLiteral("profile"), profile}}).toJson(QJsonDocument::Compact);
    const QByteArray cipher = protect(plain);
    if (cipher.isEmpty())
        return;
    QSaveFile f(m_dir + QStringLiteral("/conta.dat"));
    if (f.open(QIODevice::WriteOnly)) {
        f.write(cipher);
        f.commit();
    }
}

void Account::clearSession()
{
    m_token.clear();
    m_username.clear();
    m_email.clear();
    m_avatarUrl.clear();
    m_beta.clear();
    m_position = m_total = 0;
    m_hasAvatarFile = false;
    QFile::remove(m_dir + QStringLiteral("/conta.dat"));
    QFile::remove(m_dir + QStringLiteral("/avatar.png"));
    emit changed();
}

// tamashi:// abre este exe (HKCU, sem admin). Refeito a cada subida: vale
// também para uma cópia fora do instalador.
void Account::registerProtocol()
{
    const std::wstring exe = QDir::toNativeSeparators(QCoreApplication::applicationFilePath()).toStdWString();
    const std::wstring command = L"\"" + exe + L"\" \"%1\"";
    const std::wstring icon = L"\"" + exe + L"\",0";
    const wchar_t *base = L"Software\\Classes\\tamashi";
    const auto set = [](const std::wstring &key, const wchar_t *name, const std::wstring &value) {
        RegSetKeyValueW(HKEY_CURRENT_USER, key.c_str(), name, REG_SZ, value.c_str(),
                        DWORD((value.size() + 1) * sizeof(wchar_t)));
    };
    set(base, nullptr, L"URL:Tamashi");
    set(base, L"URL Protocol", L"");
    set(std::wstring(base) + L"\\DefaultIcon", nullptr, icon);
    set(std::wstring(base) + L"\\shell\\open\\command", nullptr, command);
}
