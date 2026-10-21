#include "feedback.h"
#include "account/account.h"
#include "diag/diag.h"
#include "supabase.h"

#include <QBuffer>
#include <QClipboard>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QImage>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QSysInfo>
#include <QUuid>

namespace {
// Mesmo limite do bucket feedback-prints (migração feedback_print).
constexpr qsizetype kPrintMax = 3 * 1024 * 1024;
}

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
    if (m_state == QLatin1String("sending"))
        return;
    clearPrint();
    setState(QStringLiteral("idle"));
}

bool Feedback::pasteImage()
{
    QImage img = QGuiApplication::clipboard()->image();
    if (img.isNull() || m_state == QLatin1String("sending"))
        return false;
    // No máximo 1920 de largura; se o PNG passar do limite, diminui mais.
    if (img.width() > 1920)
        img = img.scaledToWidth(1920, Qt::SmoothTransformation);
    QByteArray png;
    for (;;) {
        png.clear();
        QBuffer buf(&png);
        buf.open(QIODevice::WriteOnly);
        if (!img.save(&buf, "PNG", 0))
            return false;
        if (png.size() <= kPrintMax || img.width() <= 320)
            break;
        img = img.scaledToWidth(img.width() * 3 / 4, Qt::SmoothTransformation);
    }
    if (png.size() > kPrintMax)
        return false;

    // Nome novo a cada colada, para a miniatura não vir do cache.
    clearPrint();
    const QString file = QDir::temp().filePath(QStringLiteral("tamashi-feedback-%1.png")
                                                   .arg(QUuid::createUuid().toString(QUuid::Id128)));
    QFile out(file);
    if (!out.open(QIODevice::WriteOnly) || out.write(png) != png.size())
        return false;
    m_printPng = png;
    m_printUrl = QUrl::fromLocalFile(file);
    emit changed();
    return true;
}

void Feedback::clearPrint()
{
    if (m_printUrl.isEmpty())
        return;
    QFile::remove(m_printUrl.toLocalFile());
    m_printPng.clear();
    m_printUrl.clear();
    emit changed();
}

void Feedback::send(const QString &kind, const QString &message)
{
    const QString text = message.trimmed().left(2000);
    if (text.isEmpty() || m_state == QLatin1String("sending"))
        return;

    setState(QStringLiteral("sending"));
    if (m_printPng.isEmpty()) {
        post(kind, text, QString());
        return;
    }
    // O print sobe primeiro; se falhar, nada é gravado.
    const QString path = QStringLiteral("app/%1.png").arg(QUuid::createUuid().toString(QUuid::WithoutBraces));
    QNetworkRequest req(QUrl(QString::fromLatin1(supabase::kUrl) + QStringLiteral("/storage/v1/object/feedback-prints/") + path));
    req.setRawHeader("apikey", supabase::kPublishableKey);
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("image/png"));
    req.setTransferTimeout(60000);
    QNetworkReply *reply = m_net->post(req, m_printPng);
    connect(reply, &QNetworkReply::finished, this, [this, reply, kind, text, path] {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            setState(QStringLiteral("error"));
            return;
        }
        post(kind, text, path);
    });
}

void Feedback::post(const QString &kind, const QString &text, const QString &print)
{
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
    if (!print.isEmpty())
        body.insert(QStringLiteral("print"), print);
    QString path = QStringLiteral("/rest/v1/feedback");
    if (!token.isEmpty()) {
        path = QStringLiteral("/rest/v1/rpc/app_feedback");
        body = QJsonObject{{QStringLiteral("p_token"), token},
                           {QStringLiteral("p_kind"), row.value(QStringLiteral("kind"))},
                           {QStringLiteral("p_message"), text},
                           {QStringLiteral("p_app_version"), row.value(QStringLiteral("app_version"))},
                           {QStringLiteral("p_os_version"), row.value(QStringLiteral("os_version"))},
                           {QStringLiteral("p_dispositivo"), diag::deviceId()}};
        if (!print.isEmpty())
            body.insert(QStringLiteral("p_print"), print);
    }
    QNetworkRequest req(QUrl(QString::fromLatin1(supabase::kUrl) + path));
    req.setRawHeader("apikey", supabase::kPublishableKey);
    req.setRawHeader("Prefer", "return=minimal");
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    req.setTransferTimeout(20000);

    QNetworkReply *reply = m_net->post(req, QJsonDocument(body).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        reply->deleteLater();
        // A função responde false com o token vencido (ou revogado).
        const bool ok = reply->error() == QNetworkReply::NoError && reply->readAll().trimmed() != "false";
        if (ok)
            clearPrint();
        setState(ok ? QStringLiteral("sent") : QStringLiteral("error"));
    });
}
