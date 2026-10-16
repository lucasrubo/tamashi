#include "claudeusage.h"
#include "config/config.h"

#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QThreadPool>

#include <algorithm>

namespace {

constexpr qint64 kHour = 3600LL * 1000;
constexpr qint64 kDay = 24 * kHour;

QString claudeDir()
{
    return QDir::homePath() + QStringLiteral("/.claude");
}

qint64 isoMs(const QString &text)
{
    const QDateTime t = QDateTime::fromString(text, Qt::ISODateWithMs);
    return t.isValid() ? t.toMSecsSinceEpoch() : 0;
}

QVariantMap claudeConfig()
{
    return Config::instance() ? Config::instance()->shell().value(QStringLiteral("claude")).toMap() : QVariantMap();
}

} // namespace

ClaudeUsage::ClaudeUsage(QObject *parent)
    : QObject(parent)
{
    m_timer.setInterval(60 * 1000);
    m_timer.callOnTimeout(this, [this] { poll(false); });
}

ClaudeUsage::~ClaudeUsage()
{
    // A leitura no pool usa m_records/m_offsets: espera ela acabar.
    QThreadPool::globalInstance()->waitForDone(2000);
}

bool ClaudeUsage::available() const
{
    return QFileInfo::exists(claudeDir());
}

bool ClaudeUsage::limitsOn() const
{
    return claudeConfig().value(QStringLiteral("limits"), false).toBool();
}

void ClaudeUsage::setActive(bool active)
{
    if (active == m_active)
        return;
    m_active = active;
    emit activeChanged();
    if (active) {
        poll(false);
        m_timer.start();
    } else {
        m_timer.stop();
    }
}

void ClaudeUsage::refresh()
{
    poll(true);
}

void ClaudeUsage::poll(bool force)
{
    scan();
    fetchLimits();
    Q_UNUSED(force);
}

void ClaudeUsage::scan()
{
    if (m_scanning.exchange(true))
        return;
    emit loadingChanged();
    QThreadPool::globalInstance()->start([this] {
        QHash<QString, Usage> copy;
        {
            QMutexLocker lock(&m_scanLock);
            const qint64 now = QDateTime::currentMSecsSinceEpoch();
            const qint64 since = now - 8 * kDay;
            QDirIterator it(claudeDir() + QStringLiteral("/projects"), {QStringLiteral("*.jsonl")}, QDir::Files,
                            QDirIterator::Subdirectories);
            while (it.hasNext()) {
                const QString path = it.next();
                const QFileInfo info = it.fileInfo();
                // Só as sessões mexidas na última semana (e um dia de folga).
                if (info.lastModified().toMSecsSinceEpoch() < since)
                    continue;
                qint64 &offset = m_offsets[path];
                if (info.size() < offset)
                    offset = 0;
                if (info.size() == offset)
                    continue;
                QFile f(path);
                if (!f.open(QIODevice::ReadOnly) || !f.seek(offset))
                    continue;
                const QByteArray chunk = f.readAll();
                // Só linhas completas: a última pode estar sendo escrita.
                const qsizetype end = chunk.lastIndexOf('\n');
                if (end < 0)
                    continue;
                offset += end + 1;
                for (const QByteArray &line : chunk.left(end).split('\n')) {
                    if (!line.contains("\"usage\""))
                        continue;
                    const QJsonObject o = QJsonDocument::fromJson(line).object();
                    if (o.value(QStringLiteral("type")).toString() != u"assistant")
                        continue;
                    const QJsonObject msg = o.value(QStringLiteral("message")).toObject();
                    const QJsonObject u = msg.value(QStringLiteral("usage")).toObject();
                    if (u.isEmpty())
                        continue;
                    // A mesma resposta aparece numa linha por bloco de conteúdo,
                    // com o uso repetido: conta uma vez por id.
                    QString id = msg.value(QStringLiteral("id")).toString();
                    if (id.isEmpty())
                        id = o.value(QStringLiteral("requestId")).toString();
                    if (id.isEmpty())
                        id = o.value(QStringLiteral("uuid")).toString();
                    const qint64 at = isoMs(o.value(QStringLiteral("timestamp")).toString());
                    if (id.isEmpty() || at == 0)
                        continue;
                    Usage &r = m_records[id];
                    r.at = r.at ? std::min(r.at, at) : at;
                    r.input = std::max(r.input, u.value(QStringLiteral("input_tokens")).toDouble());
                    r.output = std::max(r.output, u.value(QStringLiteral("output_tokens")).toDouble());
                    r.cacheRead = std::max(r.cacheRead, u.value(QStringLiteral("cache_read_input_tokens")).toDouble());
                    r.cacheWrite = std::max(r.cacheWrite, u.value(QStringLiteral("cache_creation_input_tokens")).toDouble());
                }
            }
            for (auto i = m_records.begin(); i != m_records.end();) {
                if (i->at < since)
                    i = m_records.erase(i);
                else
                    ++i;
            }
            copy = m_records;
        }
        QMetaObject::invokeMethod(this, [this, copy] {
            applyScan(copy);
            m_scanning = false;
            emit loadingChanged();
        }, Qt::QueuedConnection);
    });
}

void ClaudeUsage::applyScan(const QHash<QString, Usage> &records)
{
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    const QDate today = QDate::currentDate();
    // Meia-noite (hora local) de cada um dos 7 dias, do mais antigo a hoje.
    qint64 starts[8];
    for (int i = 0; i < 7; ++i)
        starts[i] = QDateTime(today.addDays(i - 6), QTime(0, 0)).toMSecsSinceEpoch();
    starts[7] = QDateTime(today.addDays(1), QTime(0, 0)).toMSecsSinceEpoch();

    double perDay[7] = {};
    Totals t;
    double last5h = 0, week = 0;
    int weekResponses = 0;
    for (const Usage &r : records) {
        const double total = r.input + r.output + r.cacheRead + r.cacheWrite;
        if (r.at >= now - 5 * kHour)
            last5h += total;
        for (int i = 0; i < 7; ++i) {
            if (r.at >= starts[i] && r.at < starts[i + 1]) {
                perDay[i] += total;
                week += total;
                ++weekResponses;
                if (i == 6) {
                    t.input += r.input;
                    t.output += r.output;
                    t.cacheRead += r.cacheRead;
                    t.cacheWrite += r.cacheWrite;
                    ++t.responses;
                }
                break;
            }
        }
    }
    m_today = t;
    m_tokens5h = last5h;
    m_tokens7d = week;
    m_responses7d = weekResponses;
    m_days.clear();
    for (int i = 0; i < 7; ++i)
        m_days.append(QVariantMap{{QStringLiteral("day"), starts[i]}, {QStringLiteral("tokens"), perDay[i]}});
    m_updatedAt = now;
    emit changed();
}

void ClaudeUsage::fetchLimits()
{
    if (!limitsOn()) {
        if (m_hasLimits || !m_limitsError.isEmpty()) {
            m_hasLimits = false;
            m_limitsError.clear();
            emit changed();
        }
        return;
    }
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    // No máximo uma consulta a cada 30 s, mesmo com o botão de atualizar.
    if (m_fetching || now - m_lastFetch < 30 * 1000)
        return;

    auto fail = [this](const QString &why) {
        m_hasLimits = false;
        m_limitsError = why;
        emit changed();
    };

    QFile f(claudeDir() + QStringLiteral("/.credentials.json"));
    if (!f.open(QIODevice::ReadOnly))
        return fail(QStringLiteral("Sem login do Claude neste PC"));
    const QJsonObject oauth = QJsonDocument::fromJson(f.readAll()).object()
                                  .value(QStringLiteral("claudeAiOauth")).toObject();
    const QString token = oauth.value(QStringLiteral("accessToken")).toString();
    const qint64 expires = qint64(oauth.value(QStringLiteral("expiresAt")).toDouble());
    m_plan = oauth.value(QStringLiteral("subscriptionType")).toString();
    if (token.isEmpty())
        return fail(QStringLiteral("Sem login do Claude neste PC"));
    // O Tamashi não renova o login (isso é do Claude): só avisa.
    if (expires > 0 && expires < now)
        return fail(QStringLiteral("Login do Claude expirou: abra o Claude para renovar"));

    QNetworkRequest req(QUrl(QStringLiteral("https://api.anthropic.com/api/oauth/usage")));
    req.setRawHeader("Authorization", "Bearer " + token.toUtf8());
    req.setRawHeader("anthropic-beta", "oauth-2025-04-20");
    req.setRawHeader("Accept", "application/json");
    req.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("Tamashi"));
    req.setTransferTimeout(15000);
    m_fetching = true;
    m_lastFetch = now;
    emit loadingChanged();
    QNetworkReply *reply = m_net.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        reply->deleteLater();
        m_fetching = false;
        emit loadingChanged();
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (reply->error() != QNetworkReply::NoError) {
            m_hasLimits = false;
            m_limitsError = status == 401 || status == 403
                ? QStringLiteral("Login recusado: abra o Claude para renovar")
                : status > 0 ? QStringLiteral("A consulta falhou (%1)").arg(status)
                             : QStringLiteral("Sem conexão com a Anthropic");
            emit changed();
            return;
        }
        const QJsonObject o = QJsonDocument::fromJson(reply->readAll()).object();
        // {"five_hour": {"utilization": 38.0, "resets_at": "..."}, "seven_day": {...}}
        // utilization vem em porcentagem.
        auto read = [&o](const char *key, qreal &value, qint64 &resets) {
            const QJsonObject w = o.value(QLatin1StringView(key)).toObject();
            if (w.isEmpty())
                return false;
            value = qBound(0.0, w.value(QStringLiteral("utilization")).toDouble() / 100.0, 1.0);
            resets = isoMs(w.value(QStringLiteral("resets_at")).toString());
            return true;
        };
        const bool five = read("five_hour", m_session, m_sessionResets);
        const bool seven = read("seven_day", m_week, m_weekResets);
        m_hasLimits = five || seven;
        m_limitsError = m_hasLimits ? QString() : QStringLiteral("A resposta não trouxe os limites");
        emit changed();
    });
}
