#include "feedback.h"
#include "account/account.h"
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
    // Logado no app: vai com a conta, pela função que confere o token.
    const QString token = Account::instance() ? Account::instance()->token() : QString();
    QJsonObject body = row;
    QString path = QStringLiteral("/rest/v1/feedback");
    if (!token.isEmpty()) {
        path = QStringLiteral("/rest/v1/rpc/app_feedback");
        body = QJsonObject{{QStringLiteral("p_token"), token},
                           {QStringLiteral("p_kind"), row.value(QStringLiteral("kind"))},
                           {QStringLiteral("p_message"), text},
                           {QStringLiteral("p_app_version"), row.value(QStringLiteral("app_version"))},
                           {QStringLiteral("p_os_version"), row.value(QStringLiteral("os_version"))},
                           {QStringLiteral("p_dispositivo"), diag::deviceId()}};
    }
    QNetworkRequest req(QUrl(QString::fromLatin1(supabase::kUrl) + path));
    req.setRawHeader("apikey", supabase::kPublishableKey);
    req.setRawHeader("Prefer", "return=minimal");
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    req.setTransferTimeout(20000);

    setState(QStringLiteral("sending"));
    QNetworkReply *reply = m_net->post(req, QJsonDocument(body).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        reply->deleteLater();
        // A função responde false com o token vencido (ou revogado).
        const bool ok = reply->error() == QNetworkReply::NoError && reply->readAll().trimmed() != "false";
        setState(ok ? QStringLiteral("sent") : QStringLiteral("error"));
    });
}
