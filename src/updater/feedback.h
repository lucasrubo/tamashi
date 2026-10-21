#pragma once

#include <QObject>
#include <QUrl>
#include <QtQml/qqmlregistration.h>

class QNetworkAccessManager;

// Config > Sistema > Enviar feedback: grava a mensagem (bug ou ideia) com a
// versão do app e do Windows na tabela feedback do Supabase. Um print colado
// (Ctrl+V) sobe antes no bucket feedback-prints e vai junto pelo caminho.
class Feedback : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // "idle", "sending", "sent" ou "error".
    Q_PROPERTY(QString state READ state NOTIFY changed)
    // Arquivo temporário do print colado, para a miniatura; vazio sem print.
    Q_PROPERTY(QUrl print READ print NOTIFY changed)

public:
    explicit Feedback(QObject *parent = nullptr);

    QString state() const { return m_state; }
    QUrl print() const { return m_printUrl; }

    // kind: "bug" ou "ideia".
    Q_INVOKABLE void send(const QString &kind, const QString &message);
    // Volta para "idle" (escrever outro), sem print.
    Q_INVOKABLE void reset();
    // Ctrl+V: pega a imagem da área de transferência (troca a anterior).
    // false sem imagem, para o texto colar normal.
    Q_INVOKABLE bool pasteImage();
    Q_INVOKABLE void clearPrint();

signals:
    void changed();

private:
    void setState(const QString &state);
    void post(const QString &kind, const QString &text, const QString &print);

    QNetworkAccessManager *m_net;
    QString m_state = QStringLiteral("idle");
    QByteArray m_printPng;
    QUrl m_printUrl;
};
