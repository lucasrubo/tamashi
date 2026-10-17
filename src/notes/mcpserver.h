#pragma once

#include "notesstore.h"

#include <QByteArray>
#include <QJsonObject>
#include <QString>

// Servidor MCP das notas (tamashi.exe --mcp): JSON-RPC 2.0, uma mensagem
// por linha no stdin, a resposta numa linha no stdout. Só QtCore: o laço de
// leitura fica no main (no Windows, direto nos handles do console/pipe).
class McpServer
{
public:
    McpServer(const QString &root, const QString &version);

    // Uma linha recebida; devolve a resposta (vazio para notificações).
    QByteArray handle(const QByteArray &line);

    // Nome da IA para "Atualizada por ..." a partir do clientInfo do
    // initialize: os conhecidos com o nome da marca, os outros como vierem.
    static QString aiName(const QJsonObject &clientInfo);

private:
    QJsonObject tools() const;
    QJsonObject call(const QString &name, const QJsonObject &args);
    QJsonObject text(const QString &body, bool error = false) const;

    NotesStore m_store;
    QString m_version;
    QString m_client = QStringLiteral("IA");
};
