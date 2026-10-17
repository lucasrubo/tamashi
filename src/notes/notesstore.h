#pragma once

#include <QDateTime>
#include <QJsonObject>
#include <QList>
#include <QString>

// Notas do Tamashi: um .md por nota, pastas de verdade, tudo dentro de uma
// pasta raiz (Documentos\Tamashi\Notas por padrão). Só QtCore: usado pela
// aba Notas e pelo servidor MCP (tamashi.exe --mcp).
//
// Caminhos são relativos à raiz, com "/" (o .md é opcional nas notas).
// Nada sai da raiz: "..", caminho absoluto e nomes começando com "." são
// recusados. Apagar move para .lixeira/; .tamashi.json guarda as fixadas e
// quem editou por último.
class NotesStore
{
public:
    explicit NotesStore(const QString &root);

    struct Entry {
        QString path;      // relativo, com .md nas notas
        QString title;     // nome sem .md
        bool folder = false;
        QDateTime modified;
        qint64 size = 0;
    };
    struct Hit {
        QString path;
        QString title;
        QString snippet;
    };

    static constexpr qint64 kMaxNoteBytes = 1024 * 1024;

    // Documentos\Tamashi\Notas, ou notes.root do shell.json do usuário.
    static QString defaultRoot();
    static QString configuredRoot();

    QString root() const { return m_root; }
    // Último erro (mensagem para a pessoa ou para a IA).
    QString error() const { return m_error; }

    // Pastas e notas de uma pasta (pastas antes, depois notas por data).
    QList<Entry> list(const QString &folder) const;
    // Todas as pastas (recursivo), em ordem.
    QStringList folders() const;
    // Quantas notas tem a pasta (com subpastas).
    int count(const QString &folder) const;
    // Todas as notas, mais novas primeiro (até limit).
    QList<Entry> recent(int limit) const;

    bool exists(const QString &path) const;
    bool read(const QString &path, QString *content);
    bool create(const QString &path, const QString &content, QString *created = nullptr);
    bool write(const QString &path, const QString &content);
    // Troca um trecho que aparece exatamente uma vez.
    bool replace(const QString &path, const QString &find, const QString &with);
    bool append(const QString &path, const QString &text);
    bool move(const QString &from, const QString &to, QString *moved = nullptr);
    bool makeFolder(const QString &path);
    bool remove(const QString &path);
    QList<Hit> search(const QString &query, int limit) const;

    // Metadados (.tamashi.json).
    QStringList pinned() const;
    void setPinned(const QString &path, bool on);
    // Quem editou por último: by ("voce" ou o nome da IA, ex.: "Claude", "Cursor"), quando e por quê.
    void recordEdit(const QString &path, const QString &by, const QString &why);
    QJsonObject lastEdit(const QString &path) const;

    // Caminho de nota normalizado (com .md) ou vazio se inválido.
    QString notePath(const QString &path) const;
    // Pasta normalizada ("" = raiz) ou "\x01" se inválida.
    QString folderPath(const QString &path) const;
    // Absoluto dentro da raiz.
    QString absolute(const QString &rel) const;

private:
    bool fail(const QString &message) const;
    QJsonObject loadMeta() const;
    void saveMeta(const QJsonObject &meta) const;
    void renameInMeta(const QString &from, const QString &to);
    static QString clean(const QString &raw, bool *ok);

    QString m_root;
    mutable QString m_error;
};
