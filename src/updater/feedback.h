#pragma once

#include <QObject>
#include <QtQml/qqmlregistration.h>

class QNetworkAccessManager;

// Config > Sistema > Enviar feedback: grava a mensagem (bug ou ideia) com a
// versão do app e do Windows na tabela feedback do Supabase.
class Feedback : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // "idle", "sending", "sent" ou "error".
    Q_PROPERTY(QString state READ state NOTIFY changed)

public:
    explicit Feedback(QObject *parent = nullptr);

    QString state() const { return m_state; }

    // kind: "bug" ou "ideia".
    Q_INVOKABLE void send(const QString &kind, const QString &message);
    // Volta para "idle" (escrever outro).
    Q_INVOKABLE void reset();

signals:
    void changed();

private:
    void setState(const QString &state);

    QNetworkAccessManager *m_net;
    QString m_state = QStringLiteral("idle");
};
