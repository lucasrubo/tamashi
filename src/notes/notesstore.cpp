#include "notesstore.h"

#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>

#include <algorithm>

namespace {

constexpr auto kMetaFile = ".tamashi.json";
constexpr auto kTrash = ".lixeira";
// Pasta das imagens coladas: fica fora das listas.
constexpr auto kAttachments = "anexos";

// Sem acento e sem caixa: "reuniao" acha "Reunião".
QString fold(const QString &s)
{
    QString out;
    out.reserve(s.size());
    for (const QChar c : s.normalized(QString::NormalizationForm_D)) {
        if (c.category() != QChar::Mark_NonSpacing)
            out += c.toLower();
    }
    return out;
}

bool hiddenSegment(const QString &relPath)
{
    for (const QString &seg : relPath.split(u'/', Qt::SkipEmptyParts)) {
        if (seg.startsWith(u'.') || seg.compare(QLatin1String(kAttachments), Qt::CaseInsensitive) == 0)
            return true;
    }
    return false;
}

bool writeText(const QString &abs, const QString &content)
{
    QDir().mkpath(QFileInfo(abs).absolutePath());
    QSaveFile f(abs);
    if (!f.open(QIODevice::WriteOnly))
        return false;
    f.write(content.toUtf8());
    return f.commit();
}

} // namespace

NotesStore::NotesStore(const QString &root)
    : m_root(QDir::cleanPath(QDir(root).absolutePath()))
{
    QDir().mkpath(m_root);
}

QString NotesStore::defaultRoot()
{
    return QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation) + QStringLiteral("/Tamashi/Notas");
}

QString NotesStore::configuredRoot()
{
    QFile f(QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation) + QStringLiteral("/shell.json"));
    if (f.open(QIODevice::ReadOnly)) {
        const QString root = QJsonDocument::fromJson(f.readAll()).object()
                                 .value(QStringLiteral("notes")).toObject()
                                 .value(QStringLiteral("root")).toString().trimmed();
        if (!root.isEmpty())
            return root;
    }
    return defaultRoot();
}

bool NotesStore::fail(const QString &message) const
{
    m_error = message;
    return false;
}

// "a\\b/./c" -> "a/b/c"; recusa .., absoluto, unidade, nomes com "." no
// começo e caracteres que o Windows não aceita.
QString NotesStore::clean(const QString &raw, bool *ok)
{
    *ok = false;
    QString p = raw.trimmed();
    p.replace(u'\\', u'/');
    if (p.startsWith(u'/') || p.contains(u':'))
        return {};
    static const QRegularExpression bad(QStringLiteral("[<>\"|?*\\x00-\\x1f]"));
    if (bad.match(p).hasMatch())
        return {};
    QStringList out;
    for (const QString &seg : p.split(u'/', Qt::SkipEmptyParts)) {
        if (seg == u"." )
            continue;
        if (seg == u".." || seg.startsWith(u'.') || seg.endsWith(u' ') || seg.endsWith(u'.') || seg.size() > 120)
            return {};
        out << seg;
    }
    *ok = true;
    return out.join(u'/');
}

QString NotesStore::notePath(const QString &path) const
{
    bool ok = false;
    QString p = clean(path, &ok);
    if (!ok || p.isEmpty())
        return {};
    if (!p.endsWith(QLatin1String(".md"), Qt::CaseInsensitive))
        p += QStringLiteral(".md");
    return p;
}

QString NotesStore::folderPath(const QString &path) const
{
    bool ok = false;
    const QString p = clean(path, &ok);
    return ok ? p : QStringLiteral("\x01");
}

QString NotesStore::absolute(const QString &rel) const
{
    return rel.isEmpty() ? m_root : m_root + u'/' + rel;
}

QList<NotesStore::Entry> NotesStore::list(const QString &folder) const
{
    QList<Entry> out;
    const QString f = folderPath(folder);
    if (f == QLatin1String("\x01")) {
        fail(QStringLiteral("Pasta inválida: %1").arg(folder));
        return out;
    }
    const QFileInfoList infos = QDir(absolute(f)).entryInfoList(QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot);
    QList<Entry> notes;
    for (const QFileInfo &i : infos) {
        const QString rel = f.isEmpty() ? i.fileName() : f + u'/' + i.fileName();
        if (hiddenSegment(rel))
            continue;
        if (i.isDir()) {
            out.append({rel, i.fileName(), true, i.lastModified(), 0});
        } else if (i.suffix().compare(QLatin1String("md"), Qt::CaseInsensitive) == 0) {
            notes.append({rel, i.completeBaseName(), false, i.lastModified(), i.size()});
        }
    }
    std::sort(out.begin(), out.end(), [](const Entry &a, const Entry &b) {
        return a.title.localeAwareCompare(b.title) < 0;
    });
    std::sort(notes.begin(), notes.end(), [](const Entry &a, const Entry &b) { return a.modified > b.modified; });
    out.append(notes);
    return out;
}

QStringList NotesStore::folders() const
{
    QStringList out;
    QDirIterator it(m_root, QDir::Dirs | QDir::NoDotAndDotDot, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        const QString rel = QDir(m_root).relativeFilePath(it.next());
        if (!hiddenSegment(rel))
            out << rel;
    }
    std::sort(out.begin(), out.end(), [](const QString &a, const QString &b) { return a.localeAwareCompare(b) < 0; });
    return out;
}

int NotesStore::count(const QString &folder) const
{
    const QString f = folderPath(folder);
    if (f == QLatin1String("\x01"))
        return 0;
    int n = 0;
    QDirIterator it(absolute(f), {QStringLiteral("*.md")}, QDir::Files, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        if (!hiddenSegment(QDir(m_root).relativeFilePath(it.next())))
            ++n;
    }
    return n;
}

QList<NotesStore::Entry> NotesStore::recent(int limit) const
{
    QList<Entry> out;
    QDirIterator it(m_root, {QStringLiteral("*.md")}, QDir::Files, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        it.next();
        const QFileInfo i = it.fileInfo();
        const QString rel = QDir(m_root).relativeFilePath(i.absoluteFilePath());
        if (!hiddenSegment(rel))
            out.append({rel, i.completeBaseName(), false, i.lastModified(), i.size()});
    }
    std::sort(out.begin(), out.end(), [](const Entry &a, const Entry &b) { return a.modified > b.modified; });
    if (limit > 0 && out.size() > limit)
        out.resize(limit);
    return out;
}

bool NotesStore::exists(const QString &path) const
{
    const QString p = notePath(path);
    return !p.isEmpty() && QFileInfo(absolute(p)).isFile();
}

bool NotesStore::read(const QString &path, QString *content)
{
    const QString p = notePath(path);
    if (p.isEmpty())
        return fail(QStringLiteral("Caminho inválido: %1").arg(path));
    QFile f(absolute(p));
    if (!f.exists())
        return fail(QStringLiteral("Nota não encontrada: %1").arg(p));
    if (f.size() > kMaxNoteBytes)
        return fail(QStringLiteral("Nota grande demais (mais de 1 MB): %1").arg(p));
    if (!f.open(QIODevice::ReadOnly))
        return fail(QStringLiteral("Não deu para abrir: %1").arg(p));
    *content = QString::fromUtf8(f.readAll());
    return true;
}

bool NotesStore::create(const QString &path, const QString &content, QString *created)
{
    const QString p = notePath(path);
    if (p.isEmpty())
        return fail(QStringLiteral("Caminho inválido: %1").arg(path));
    if (QFileInfo::exists(absolute(p)))
        return fail(QStringLiteral("Já existe uma nota em %1").arg(p));
    if (content.toUtf8().size() > kMaxNoteBytes)
        return fail(QStringLiteral("Nota grande demais (mais de 1 MB)"));
    if (!writeText(absolute(p), content))
        return fail(QStringLiteral("Não deu para gravar %1").arg(p));
    if (created)
        *created = p;
    return true;
}

bool NotesStore::write(const QString &path, const QString &content)
{
    const QString p = notePath(path);
    if (p.isEmpty())
        return fail(QStringLiteral("Caminho inválido: %1").arg(path));
    if (content.toUtf8().size() > kMaxNoteBytes)
        return fail(QStringLiteral("Nota grande demais (mais de 1 MB)"));
    if (!writeText(absolute(p), content))
        return fail(QStringLiteral("Não deu para gravar %1").arg(p));
    return true;
}

bool NotesStore::replace(const QString &path, const QString &find, const QString &with)
{
    QString text;
    if (!read(path, &text))
        return false;
    if (find.isEmpty())
        return fail(QStringLiteral("Diga o trecho a trocar"));
    const qsizetype n = text.count(find);
    if (n == 0)
        return fail(QStringLiteral("Trecho não encontrado na nota"));
    if (n > 1)
        return fail(QStringLiteral("O trecho aparece %1 vezes; mande um trecho maior, que apareça uma vez só").arg(n));
    text.replace(text.indexOf(find), find.size(), with);
    return write(path, text);
}

bool NotesStore::append(const QString &path, const QString &more)
{
    QString text;
    if (!read(path, &text))
        return false;
    if (!text.isEmpty() && !text.endsWith(u'\n'))
        text += u'\n';
    return write(path, text + more);
}

bool NotesStore::move(const QString &from, const QString &to, QString *moved)
{
    // Pasta ou nota (pelo que existe na origem).
    const QString fromFolder = folderPath(from);
    const bool isFolder = fromFolder != QLatin1String("\x01") && !fromFolder.isEmpty()
        && QFileInfo(absolute(fromFolder)).isDir();
    const QString src = isFolder ? fromFolder : notePath(from);
    const QString dst = isFolder ? folderPath(to) : notePath(to);
    if (src.isEmpty() || dst.isEmpty() || dst == QLatin1String("\x01"))
        return fail(QStringLiteral("Caminho inválido"));
    if (!QFileInfo::exists(absolute(src)))
        return fail(QStringLiteral("Não encontrado: %1").arg(src));
    if (QFileInfo::exists(absolute(dst)))
        return fail(QStringLiteral("Já existe algo em %1").arg(dst));
    if (isFolder && (dst + u'/').startsWith(src + u'/'))
        return fail(QStringLiteral("Uma pasta não vai para dentro dela mesma"));
    QDir().mkpath(QFileInfo(absolute(dst)).absolutePath());
    if (!QDir().rename(absolute(src), absolute(dst)))
        return fail(QStringLiteral("Não deu para mover %1").arg(src));
    renameInMeta(src, dst);
    if (moved)
        *moved = dst;
    return true;
}

bool NotesStore::makeFolder(const QString &path)
{
    const QString p = folderPath(path);
    if (p.isEmpty() || p == QLatin1String("\x01") || hiddenSegment(p))
        return fail(QStringLiteral("Nome de pasta inválido: %1").arg(path));
    if (QFileInfo(absolute(p)).isFile())
        return fail(QStringLiteral("Já existe um arquivo em %1").arg(p));
    if (!QDir().mkpath(absolute(p)))
        return fail(QStringLiteral("Não deu para criar %1").arg(p));
    return true;
}

bool NotesStore::remove(const QString &path)
{
    const QString folder = folderPath(path);
    const bool isFolder = folder != QLatin1String("\x01") && !folder.isEmpty() && QFileInfo(absolute(folder)).isDir();
    const QString src = isFolder ? folder : notePath(path);
    if (src.isEmpty() || !QFileInfo::exists(absolute(src)))
        return fail(QStringLiteral("Não encontrado: %1").arg(path));
    const QString trash = m_root + u'/' + QLatin1String(kTrash);
    QDir().mkpath(trash);
    const QString name = QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss-zzz-"))
        + QFileInfo(src).fileName();
    if (!QDir().rename(absolute(src), trash + u'/' + name))
        return fail(QStringLiteral("Não deu para mandar para a lixeira: %1").arg(src));
    renameInMeta(src, QString());
    return true;
}

QList<NotesStore::Hit> NotesStore::search(const QString &query, int limit) const
{
    QList<Hit> out;
    const QStringList words = fold(query).split(QRegularExpression(QStringLiteral("\\s+")), Qt::SkipEmptyParts);
    if (words.isEmpty())
        return out;
    for (const Entry &e : recent(0)) {
        QFile f(absolute(e.path));
        if (f.size() > kMaxNoteBytes || !f.open(QIODevice::ReadOnly))
            continue;
        const QString text = QString::fromUtf8(f.readAll());
        const QString hay = fold(e.title + u'\n' + text);
        if (!std::all_of(words.begin(), words.end(), [&](const QString &w) { return hay.contains(w); }))
            continue;
        // Trecho em volta da primeira palavra achada no texto.
        const QString folded = fold(text);
        const qsizetype at = folded.indexOf(words.first());
        QString snippet = at < 0 ? text.left(120) : text.mid(qMax<qsizetype>(0, at - 50), 120);
        snippet = snippet.simplified();
        out.append({e.path, e.title, snippet});
        if (limit > 0 && out.size() >= limit)
            break;
    }
    return out;
}

QJsonObject NotesStore::loadMeta() const
{
    QFile f(m_root + u'/' + QLatin1String(kMetaFile));
    if (!f.open(QIODevice::ReadOnly))
        return {};
    return QJsonDocument::fromJson(f.readAll()).object();
}

void NotesStore::saveMeta(const QJsonObject &meta) const
{
    QSaveFile f(m_root + u'/' + QLatin1String(kMetaFile));
    if (f.open(QIODevice::WriteOnly)) {
        f.write(QJsonDocument(meta).toJson(QJsonDocument::Indented));
        f.commit();
    }
}

QStringList NotesStore::pinned() const
{
    QStringList out;
    for (const QJsonValue &v : loadMeta().value(QStringLiteral("pinned")).toArray()) {
        if (exists(v.toString()))
            out << v.toString();
    }
    return out;
}

void NotesStore::setPinned(const QString &path, bool on)
{
    const QString p = notePath(path);
    if (p.isEmpty())
        return;
    QJsonObject meta = loadMeta();
    QJsonArray list = meta.value(QStringLiteral("pinned")).toArray();
    for (qsizetype i = list.size() - 1; i >= 0; --i) {
        if (list.at(i).toString() == p)
            list.removeAt(i);
    }
    if (on)
        list.append(p);
    meta.insert(QStringLiteral("pinned"), list);
    saveMeta(meta);
}

void NotesStore::recordEdit(const QString &path, const QString &by, const QString &why)
{
    const QString p = notePath(path);
    if (p.isEmpty())
        return;
    QJsonObject meta = loadMeta();
    QJsonObject edits = meta.value(QStringLiteral("edits")).toObject();
    edits.insert(p, QJsonObject{{QStringLiteral("by"), by},
                                {QStringLiteral("at"), QDateTime::currentDateTimeUtc().toString(Qt::ISODate)},
                                {QStringLiteral("why"), why.left(200)}});
    meta.insert(QStringLiteral("edits"), edits);
    saveMeta(meta);
}

QJsonObject NotesStore::lastEdit(const QString &path) const
{
    return loadMeta().value(QStringLiteral("edits")).toObject().value(notePath(path)).toObject();
}

// Nota ou pasta mudou de lugar (to vazio = apagada): fixadas e edições acompanham.
void NotesStore::renameInMeta(const QString &from, const QString &to)
{
    QJsonObject meta = loadMeta();
    if (meta.isEmpty())
        return;
    const auto moved = [&](const QString &p) -> QString {
        if (p == from)
            return to;
        if (p.startsWith(from + u'/'))
            return to.isEmpty() ? QString() : to + p.mid(from.size());
        return p;
    };
    QJsonArray pins;
    for (const QJsonValue &v : meta.value(QStringLiteral("pinned")).toArray()) {
        const QString p = moved(v.toString());
        if (!p.isEmpty())
            pins.append(p);
    }
    QJsonObject edits;
    const QJsonObject old = meta.value(QStringLiteral("edits")).toObject();
    for (auto it = old.begin(); it != old.end(); ++it) {
        const QString p = moved(it.key());
        if (!p.isEmpty())
            edits.insert(p, it.value());
    }
    meta.insert(QStringLiteral("pinned"), pins);
    meta.insert(QStringLiteral("edits"), edits);
    saveMeta(meta);
}
