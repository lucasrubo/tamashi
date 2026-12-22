#include "updater.h"

#include <QDebug>
#include <QDir>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QProcess>
#include <QSettings>
#include <QStandardPaths>
#include <QVersionNumber>

#include <algorithm>
#include <utility>

#ifndef TAMASHI_UPDATE_REPO
#define TAMASHI_UPDATE_REPO "lucasrubo/tamashi"
#endif

namespace {

constexpr auto kAssetName = "Tamashi-Setup.exe";

// Ao abrir: consulta logo e, com versão nova, baixa e instala sozinho
// (atualização obrigatória). Sem internet ainda (logon), tenta de novo
// algumas vezes. Depois, a cada 6 horas, só avisa na ilha.
constexpr int kFirstCheckMs = 4 * 1000;
constexpr int kStartupRetryMs = 60 * 1000;
constexpr int kStartupTries = 5;
constexpr int kCheckEveryMs = 6 * 60 * 60 * 1000;

QNetworkRequest githubRequest(const QString &url, int timeoutMs)
{
    QNetworkRequest req{QUrl(url)};
    // A API do GitHub exige um User-Agent; nada do usuário vai nele.
    req.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("Tamashi-Updater"));
    req.setTransferTimeout(timeoutMs);
    return req;
}

bool isSha256(const QString &hex)
{
    return hex.size() == 64 && std::all_of(hex.begin(), hex.end(), [](QChar c) {
        return (c >= u'0' && c <= u'9') || (c >= u'a' && c <= u'f');
    });
}

} // namespace

Updater::Updater(QObject *parent)
    : QObject(parent)
    , m_net(new QNetworkAccessManager(this))
{
    m_dismissed = QSettings().value(QStringLiteral("update/dismissed")).toString();
    m_timer.setSingleShot(true);
    m_forced = true;
    connect(&m_timer, &QTimer::timeout, this, [this] {
        check();
        m_timer.start(m_forced ? kStartupRetryMs : kCheckEveryMs);
    });
    m_timer.start(kFirstCheckMs);
}

QString Updater::currentVersion() const
{
    return QStringLiteral(TAMASHI_VERSION);
}

void Updater::setState(const QString &state, const QString &error)
{
    m_state = state;
    m_error = error;
    emit changed();
}

void Updater::check()
{
    // Baixando ou instalando: a consulta trocaria a versão no meio do caminho.
    if (m_state == QLatin1String("downloading") || m_state == QLatin1String("installing"))
        return;

    QNetworkRequest req = githubRequest(
        QStringLiteral("https://api.github.com/repos/" TAMASHI_UPDATE_REPO "/releases/latest"), 30000);
    req.setRawHeader("Accept", "application/vnd.github+json");
    m_checking = true;
    emit changed();
    QNetworkReply *reply = m_net->get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply] { onCheckFinished(reply); });
}

void Updater::onCheckFinished(QNetworkReply *reply)
{
    reply->deleteLater();
    const bool manual = std::exchange(m_manual, false);
    m_checking = false;
    m_upToDate = false;
    // 404: o repositório ainda não tem Release publicado; é "nada novo".
    const bool noRelease = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() == 404;
    if (reply->error() != QNetworkReply::NoError && !noRelease) {
        // Sem internet não é erro para o usuário: tenta de novo na próxima.
        qWarning() << "updater: consulta falhou" << reply->errorString();
        if (m_forced && ++m_startupTries >= kStartupTries)
            m_forced = false;
        emit changed();
        return;
    }
    const QJsonObject r = noRelease ? QJsonObject() : QJsonDocument::fromJson(reply->readAll()).object();
    // A tag é "v0.8.0"; a versão, "0.8.0".
    QString version = r.value(QStringLiteral("tag_name")).toString();
    if (version.startsWith(u'v'))
        version.remove(0, 1);
    // Consultou ao abrir: daqui em diante, só as consultas de 6 em 6 horas.
    const bool forced = std::exchange(m_forced, false);
    if (version.isEmpty() || QVersionNumber::fromString(version) <= QVersionNumber::fromString(currentVersion())) {
        m_upToDate = true;
        if (m_state == QLatin1String("available") || m_state == QLatin1String("error"))
            setState(QStringLiteral("idle"));
        else
            emit changed();
        return;
    }
    QString url, hashUrl, sha256;
    for (const QJsonValue &v : r.value(QStringLiteral("assets")).toArray()) {
        const QJsonObject asset = v.toObject();
        const QString name = asset.value(QStringLiteral("name")).toString();
        const QString link = asset.value(QStringLiteral("browser_download_url")).toString();
        if (name == QLatin1String(kAssetName)) {
            url = link;
            const QString digest = asset.value(QStringLiteral("digest")).toString();
            if (digest.startsWith(QLatin1String("sha256:")))
                sha256 = digest.mid(7).toLower();
        } else if (name == QLatin1String(kAssetName) + QStringLiteral(".sha256")) {
            hashUrl = link;
        }
    }
    if (url.isEmpty()) {
        qWarning() << "updater: o Release" << version << "não tem" << kAssetName;
        emit changed();
        return;
    }
    // Procurar de novo na Config mostra até a versão que o × escondeu (e ao
    // abrir ela é instalada de qualquer jeito).
    if (version == m_dismissed && !manual && !forced) {
        emit changed();
        return;
    }
    m_version = version;
    m_notes = r.value(QStringLiteral("body")).toString().trimmed();
    m_url = url;
    m_hashUrl = hashUrl;
    m_sha256 = sha256;
    setState(QStringLiteral("available"));
    if (forced) {
        qInfo().noquote() << "updater: versão" << version << "ao abrir; instalando";
        install();
    }
}

void Updater::checkNow()
{
    m_manual = true;
    check();
}

void Updater::dismiss()
{
    if (m_state != QLatin1String("available") && m_state != QLatin1String("error"))
        return;
    m_dismissed = m_version;
    QSettings().setValue(QStringLiteral("update/dismissed"), m_dismissed);
    setState(QStringLiteral("idle"));
}

void Updater::install()
{
    if (m_state != QLatin1String("available") && m_state != QLatin1String("error"))
        return;
    m_progress = 0;
    setState(QStringLiteral("downloading"));
    if (m_sha256.isEmpty() && !m_hashUrl.isEmpty())
        fetchHash();
    else
        startDownload();
}

// Tamashi-Setup.exe.sha256: "<hex>  Tamashi-Setup.exe".
void Updater::fetchHash()
{
    QNetworkReply *reply = m_net->get(githubRequest(m_hashUrl, 30000));
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            setState(QStringLiteral("error"), tr("download falhou"));
            return;
        }
        m_sha256 = QString::fromLatin1(reply->read(4096)).trimmed().section(u' ', 0, 0).toLower();
        startDownload();
    });
}

void Updater::startDownload()
{
    // Sem o hash para conferir, nem baixa.
    if (!isSha256(m_sha256)) {
        m_sha256.clear();
        setState(QStringLiteral("error"), tr("arquivo não confere"));
        return;
    }
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::TempLocation);
    m_file.setFileName(QDir(dir).filePath(QStringLiteral("Tamashi-Setup-%1.exe").arg(m_version)));
    if (!m_file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        setState(QStringLiteral("error"), tr("não deu para gravar o instalador"));
        return;
    }
    m_hash.reset();

    m_download = m_net->get(githubRequest(m_url, 60000));
    connect(m_download, &QNetworkReply::readyRead, this, [this] {
        const QByteArray chunk = m_download->readAll();
        m_hash.addData(chunk);
        m_file.write(chunk);
    });
    connect(m_download, &QNetworkReply::downloadProgress, this, [this](qint64 got, qint64 total) {
        if (total > 0) {
            m_progress = qreal(got) / qreal(total);
            emit changed();
        }
    });
    connect(m_download, &QNetworkReply::finished, this, &Updater::onDownloadFinished);
}

void Updater::onDownloadFinished()
{
    m_download->deleteLater();
    const QByteArray rest = m_download->readAll();
    m_hash.addData(rest);
    m_file.write(rest);
    m_file.close();

    if (m_download->error() != QNetworkReply::NoError) {
        m_file.remove();
        setState(QStringLiteral("error"), tr("download falhou"));
        return;
    }
    // Sem o hash conferido não roda: um arquivo trocado no caminho viraria
    // um executável qualquer rodando com o usuário.
    if (QString::fromLatin1(m_hash.result().toHex()) != m_sha256) {
        m_file.remove();
        setState(QStringLiteral("error"), tr("arquivo não confere"));
        return;
    }

    setState(QStringLiteral("installing"));
    // O instalador fecha esta cópia pelo --quit e abre a nova no fim.
    if (!QProcess::startDetached(m_file.fileName(),
            {QStringLiteral("/VERYSILENT"), QStringLiteral("/SUPPRESSMSGBOXES"), QStringLiteral("/NORESTART")})) {
        setState(QStringLiteral("error"), tr("não deu para abrir o instalador"));
        return;
    }
    // O instalador fecha esta cópia; ainda aberta depois de um tempo, ele
    // desistiu: erro (dá para tentar de novo) em vez de "Instalando" para sempre.
    QTimer::singleShot(3 * 60 * 1000, this, [this] {
        if (m_state == QLatin1String("installing")) {
            qWarning() << "updater: o instalador não fechou o Tamashi";
            setState(QStringLiteral("error"), tr("a instalação não terminou"));
        }
    });
}
