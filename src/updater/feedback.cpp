#include "feedback.h"
#include "diag/diag.h"
#include "supabase.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QSysInfo>

Feedback::Feedback(QObject *parent)
    : QObject(parent)
    , m_net(new QNetworkAccessManager(this))
{
}

void Feedback::setState(const QString &state)
{
    m_state = state;
    emit changed();
}

void Feedback::reset()
{
    if (m_state != QLatin1String("sending"))
        setState(QStringLiteral("idle"));
}

void Feedback::send(const QString &kind, const QString &message)
{
    const QString text = message.trimmed().left(2000);
    if (text.isEmpty() || m_state == QLatin1String("sending"))
        return;

    const QJsonObject row{
        {QStringLiteral("kind"), kind == QLatin1String("bug") ? QStringLiteral("bug") : QStringLiteral("ideia")},
        {QStringLiteral("message"), text},
        {QStringLiteral("app_version"), QStringLiteral(TAMASHI_VERSION)},
        {QStringLiteral("os_version"), QSysInfo::prettyProductName().left(64)},
        {QStringLiteral("device_id"), diag::deviceId()},
    };
    QNetworkRequest req(QUrl(QString::fromLatin1(supabase::kUrl) + QStringLiteral("/rest/v1/feedback")));
    req.setRawHeader("apikey", supabase::kPublishableKey);
    req.setRawHeader("Prefer", "return=minimal");
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    req.setTransferTimeout(20000);

    setState(QStringLiteral("sending"));
    QNetworkReply *reply = m_net->post(req, QJsonDocument(row).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        reply->deleteLater();
        setState(reply->error() == QNetworkReply::NoError ? QStringLiteral("sent") : QStringLiteral("error"));
    });
}
