#pragma once

#include "notesstore.h"

#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

#include <memory>

class QQmlEngine;
class QJSEngine;

// Notas para a ilha (aba Notas, painel na borda, janela de tela cheia). A
// pasta vem de notes.root (Config > Notas) ou Documentos\Tamashi\Notas; um
// vigia avisa (revision) quando algo muda lá fora, pelo MCP ou outro editor.
class Notes : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QString root READ root NOTIFY rootChanged)
    Q_PROPERTY(QString defaultRoot READ defaultRoot CONSTANT)
    // Sobe a cada mudança nos arquivos: a QML relê o que mostra.
    Q_PROPERTY(int revision READ revision NOTIFY changed)
    // Comando para o Claude Code (claude mcp add ...).
    Q_PROPERTY(QString claudeCodeCommand READ claudeCodeCommand CONSTANT)
    // Para qualquer IA com MCP: o comando ("...tamashi.exe" --mcp) e o JSON
    // {"mcpServers": {"tamashi": ...}} que a maioria aceita.
    Q_PROPERTY(QString mcpCommand READ mcpCommand CONSTANT)
    Q_PROPERTY(QString mcpConfig READ mcpConfig CONSTANT)

public:
    explicit Notes(QObject *parent);
    ~Notes() override;

    static Notes *instance() { return s_instance; }
    static Notes *create(QQmlEngine *, QJSEngine *);

    QString root() const;
    QString defaultRoot() const { return NotesStore::defaultRoot(); }
    int revision() const { return m_revision; }
    QString claudeCodeCommand() const;
    QString mcpCommand() const;
    QString mcpConfig() const;

    // [{path, name, depth, count}], a raiz primeiro ("" = Tudo).
    Q_INVOKABLE QVariantList folders() const;
    // [{path, title, folder, modified, preview, ai}]; ai = nome da IA que editou por último, ou vazio.
    Q_INVOKABLE QVariantList list(const QString &folder) const;
    Q_INVOKABLE QVariantList recent(int limit) const;
    Q_INVOKABLE QVariantList pinned() const;
    Q_INVOKABLE QVariantList search(const QString &query) const;
    Q_INVOKABLE QString read(const QString &path) const;
    Q_INVOKABLE bool save(const QString &path, const QString &text);
    // Nota nova "Sem título" (ou "Sem título 2"...) na pasta; devolve o caminho.
    Q_INVOKABLE QString createNote(const QString &folder);
    Q_INVOKABLE bool createFolder(const QString &path);
    // Renomeia mantendo a pasta; devolve o caminho novo ("" se falhou).
    Q_INVOKABLE QString rename(const QString &path, const QString &newName);
    Q_INVOKABLE QString move(const QString &from, const QString &to);
    Q_INVOKABLE bool remove(const QString &path);
    Q_INVOKABLE bool isPinned(const QString &path) const;
    Q_INVOKABLE void setPinned(const QString &path, bool on);
    // {by, at, why, ai} da última edição, ou vazio; ai como em list().
    Q_INVOKABLE QVariantMap lastEdit(const QString &path) const;
    // Imagem da área de transferência vira anexos/<nota>-<data>.png; devolve
    // o Markdown para pôr no texto ("" sem imagem).
    Q_INVOKABLE QString pasteImage(const QString &notePath);
    // Pasta da nota (para as imagens relativas), como URL.
    Q_INVOKABLE QString folderUrl(const QString &notePath) const;
    Q_INVOKABLE QString lastError() const { return m_store ? m_store->error() : QString(); }
    Q_INVOKABLE void openFolder() const;
    // Grava o Tamashi no config de MCP de cada IA instalada (Claude Desktop,
    // Cursor, Windsurf, Gemini CLI, LM Studio, VS Code). Devolve a mensagem.
    Q_INVOKABLE QString connectAis() const;
    Q_INVOKABLE void copyText(const QString &text) const;

signals:
    void rootChanged();
    void changed();

private:
    void reload();
    void rewatch();
    QVariantMap entryMap(const NotesStore::Entry &e) const;

    static Notes *s_instance;
    std::unique_ptr<NotesStore> m_store;
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
    int m_revision = 0;
};
