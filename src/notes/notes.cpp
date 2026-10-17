#include "notes.h"

#include "config/config.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDesktopServices>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImage>
#include <QJSEngine>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSaveFile>
#include <QUrl>

Notes *Notes::s_instance = nullptr;

namespace {

QString configRoot()
{
    const QString r = Config::instance() ? Config::instance()->shell().value(QStringLiteral("notes")).toMap()
                                               .value(QStringLiteral("root")).toString().trimmed()
                                         : QString();
    return r.isEmpty() ? NotesStore::defaultRoot() : r;
}

// Primeira linha com texto (sem # nem marcador de lista), para a lista.
QString previewOf(const QString &abs)
{
    QFile f(abs);
    if (!f.open(QIODevice::ReadOnly))
        return {};
    const QString text = QString::fromUtf8(f.read(4096));
    static const QRegularExpression marks(QStringLiteral("^\\s*(#+|[-*+]\\s+\\[[ xX]\\]|[-*+]|\\d+\\.)\\s*"));
    for (QString line : text.split(u'\n')) {
        line.remove(marks);
        line = line.trimmed();
        if (!line.isEmpty() && !line.startsWith(QLatin1String("![")))
            return line.left(120);
    }
    return {};
}

} // namespace

Notes::Notes(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(300);
    connect(&m_debounce, &QTimer::timeout, this, [this] {
        rewatch();
        ++m_revision;
        emit changed();
    });
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_debounce, qOverload<>(&QTimer::start));
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_debounce, qOverload<>(&QTimer::start));
    if (Config::instance())
        connect(Config::instance(), &Config::changed, this, &Notes::reload);
    reload();
}

Notes::~Notes()
{
    if (s_instance == this)
        s_instance = nullptr;
}

Notes *Notes::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

QString Notes::root() const
{
    return m_store ? m_store->root() : QString();
}

void Notes::reload()
{
    const QString wanted = QDir::cleanPath(QDir(configRoot()).absolutePath());
    if (m_store && m_store->root() == wanted)
        return;
    m_store = std::make_unique<NotesStore>(wanted);
    rewatch();
    ++m_revision;
    emit rootChanged();
    emit changed();
}

// Vigia a raiz e cada pasta (o vigia do Windows não é recursivo aqui), e
// os arquivos das notas, para ver a edição feita por fora.
void Notes::rewatch()
{
    if (!m_watcher.directories().isEmpty())
        m_watcher.removePaths(m_watcher.directories());
    if (!m_watcher.files().isEmpty())
        m_watcher.removePaths(m_watcher.files());
    if (!m_store)
        return;
    QStringList paths{m_store->root()};
    for (const QString &f : m_store->folders())
        paths << m_store->absolute(f);
    for (const NotesStore::Entry &e : m_store->recent(200))
        paths << m_store->absolute(e.path);
    m_watcher.addPaths(paths);
}

QString Notes::claudeCodeCommand() const
{
    return QStringLiteral("claude mcp add tamashi -- \"%1\" --mcp")
        .arg(QDir::toNativeSeparators(QCoreApplication::applicationFilePath()));
}

QVariantMap Notes::entryMap(const NotesStore::Entry &e) const
{
    return {{QStringLiteral("path"), e.path},
            {QStringLiteral("title"), e.title},
            {QStringLiteral("folder"), e.folder},
            {QStringLiteral("modified"), e.modified},
            {QStringLiteral("preview"), e.folder ? QString() : previewOf(m_store->absolute(e.path))},
            {QStringLiteral("claude"), !e.folder && m_store->lastEdit(e.path).value(QStringLiteral("by")).toString()
                                                      == QLatin1String("claude")}};
}

QVariantList Notes::folders() const
{
    QVariantList out;
    if (!m_store)
        return out;
    out << QVariantMap{{QStringLiteral("path"), QString()}, {QStringLiteral("name"), tr("Tudo")},
                       {QStringLiteral("depth"), 0}, {QStringLiteral("count"), m_store->count(QString())}};
    for (const QString &f : m_store->folders()) {
        out << QVariantMap{{QStringLiteral("path"), f},
                           {QStringLiteral("name"), f.section(u'/', -1)},
                           {QStringLiteral("depth"), int(f.count(u'/'))},
                           {QStringLiteral("count"), m_store->count(f)}};
    }
    return out;
}

QVariantList Notes::list(const QString &folder) const
{
    QVariantList out;
    if (!m_store)
        return out;
    // "Tudo": todas as notas, mais novas primeiro.
    if (folder.isEmpty())
        return recent(500);
    for (const NotesStore::Entry &e : m_store->list(folder)) {
        if (!e.folder)
            out << entryMap(e);
    }
    return out;
}

QVariantList Notes::recent(int limit) const
{
    QVariantList out;
    if (!m_store)
        return out;
    for (const NotesStore::Entry &e : m_store->recent(limit))
        out << entryMap(e);
    return out;
}

QVariantList Notes::pinned() const
{
    QVariantList out;
    if (!m_store)
        return out;
    for (const QString &p : m_store->pinned()) {
        const QFileInfo i(m_store->absolute(p));
        out << entryMap({p, i.completeBaseName(), false, i.lastModified(), i.size()});
    }
    return out;
}

QVariantList Notes::search(const QString &query) const
{
    QVariantList out;
    if (!m_store)
        return out;
    for (const NotesStore::Hit &h : m_store->search(query, 100)) {
        const QFileInfo i(m_store->absolute(h.path));
        QVariantMap m = entryMap({h.path, h.title, false, i.lastModified(), i.size()});
        m.insert(QStringLiteral("preview"), h.snippet);
        out << m;
    }
    return out;
}

QString Notes::read(const QString &path) const
{
    QString text;
    if (m_store)
        m_store->read(path, &text);
    return text;
}

bool Notes::save(const QString &path, const QString &text)
{
    if (!m_store)
        return false;
    QString old;
    if (m_store->read(path, &old) && old == text)
        return true;
    if (!m_store->write(path, text))
        return false;
    m_store->recordEdit(path, QStringLiteral("voce"), QString());
    return true;
}

QString Notes::createNote(const QString &folder)
{
    if (!m_store)
        return {};
    const QString base = (folder.isEmpty() ? QString() : folder + u'/') + tr("Sem título");
    QString path = base;
    for (int n = 2; m_store->exists(path); ++n)
        path = base + u' ' + QString::number(n);
    QString created;
    if (!m_store->create(path, QString(), &created))
        return {};
    return created;
}

bool Notes::createFolder(const QString &path)
{
    return m_store && m_store->makeFolder(path);
}

QString Notes::rename(const QString &path, const QString &newName)
{
    if (!m_store)
        return {};
    const QString name = newName.trimmed();
    const QString dir = path.section(u'/', 0, -2);
    QString moved;
    if (!m_store->move(path, (dir.isEmpty() ? QString() : dir + u'/') + name, &moved))
        return {};
    return moved;
}

QString Notes::move(const QString &from, const QString &to)
{
    QString moved;
    if (!m_store || !m_store->move(from, to, &moved))
        return {};
    return moved;
}

bool Notes::remove(const QString &path)
{
    return m_store && m_store->remove(path);
}

bool Notes::isPinned(const QString &path) const
{
    return m_store && m_store->pinned().contains(m_store->notePath(path));
}

void Notes::setPinned(const QString &path, bool on)
{
    if (!m_store)
        return;
    m_store->setPinned(path, on);
    ++m_revision;
    emit changed();
}

QVariantMap Notes::lastEdit(const QString &path) const
{
    return m_store ? m_store->lastEdit(path).toVariantMap() : QVariantMap();
}

QString Notes::pasteImage(const QString &notePath)
{
    if (!m_store)
        return {};
    const QString note = m_store->notePath(notePath);
    const QImage img = QGuiApplication::clipboard()->image();
    if (note.isEmpty() || img.isNull())
        return {};
    // anexos/<nome-da-nota>-<data>.png, ao lado da nota.
    QString slug = QFileInfo(note).completeBaseName().toLower();
    slug.replace(QRegularExpression(QStringLiteral("[^\\p{L}\\p{N}]+")), QStringLiteral("-"));
    slug = slug.left(40).remove(QRegularExpression(QStringLiteral("^-+|-+$")));
    const QString file = (slug.isEmpty() ? QStringLiteral("imagem") : slug) + u'-'
        + QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss")) + QStringLiteral(".png");
    const QString dir = QFileInfo(m_store->absolute(note)).absolutePath() + QStringLiteral("/anexos");
    QDir().mkpath(dir);
    if (!img.save(dir + u'/' + file, "PNG"))
        return {};
    return QStringLiteral("![](anexos/%1)").arg(QString::fromUtf8(QUrl::toPercentEncoding(file)));
}

QString Notes::folderUrl(const QString &notePath) const
{
    if (!m_store)
        return {};
    const QString note = m_store->notePath(notePath);
    return QUrl::fromLocalFile(QFileInfo(m_store->absolute(note)).absolutePath() + u'/').toString();
}

void Notes::openFolder() const
{
    if (m_store)
        QDesktopServices::openUrl(QUrl::fromLocalFile(m_store->root()));
}

QString Notes::connectClaudeDesktop() const
{
    // Instalador: %APPDATA%\Claude. Store: o mesmo dentro do pacote.
    QStringList dirs;
    const QString appData = qEnvironmentVariable("APPDATA");
    if (!appData.isEmpty() && QFileInfo(appData + QStringLiteral("/Claude")).isDir())
        dirs << appData + QStringLiteral("/Claude");
    const QString local = qEnvironmentVariable("LOCALAPPDATA");
    if (!local.isEmpty()) {
        const QFileInfoList packages = QDir(local + QStringLiteral("/Packages"))
            .entryInfoList({QStringLiteral("Claude_*")}, QDir::Dirs | QDir::NoDotAndDotDot);
        for (const QFileInfo &p : packages) {
            const QString d = p.absoluteFilePath() + QStringLiteral("/LocalCache/Roaming/Claude");
            if (QFileInfo(d).isDir())
                dirs << d;
        }
    }
    if (dirs.isEmpty())
        return tr("Não achei o Claude Desktop neste PC. No Claude Code, use o comando abaixo.");

    int done = 0;
    for (const QString &dir : dirs) {
        const QString path = dir + QStringLiteral("/claude_desktop_config.json");
        QJsonObject cfg;
        QFile in(path);
        if (in.open(QIODevice::ReadOnly)) {
            QJsonParseError err{};
            const QJsonDocument doc = QJsonDocument::fromJson(in.readAll(), &err);
            in.close();
            // JSON quebrado: não sobrescreve o que a pessoa escreveu.
            if (err.error != QJsonParseError::NoError)
                continue;
            cfg = doc.object();
        }
        QJsonObject servers = cfg.value(QStringLiteral("mcpServers")).toObject();
        servers.insert(QStringLiteral("tamashi"), QJsonObject{
            {QStringLiteral("command"), QDir::toNativeSeparators(QCoreApplication::applicationFilePath())},
            {QStringLiteral("args"), QJsonArray{QStringLiteral("--mcp")}}});
        cfg.insert(QStringLiteral("mcpServers"), servers);
        QSaveFile out(path);
        if (out.open(QIODevice::WriteOnly)) {
            out.write(QJsonDocument(cfg).toJson(QJsonDocument::Indented));
            if (out.commit())
                ++done;
        }
    }
    return done > 0 ? tr("Pronto! Feche e abra o Claude Desktop: as notas aparecem nas ferramentas dele.")
                    : tr("Não deu para gravar a configuração do Claude Desktop.");
}

void Notes::copyText(const QString &text) const
{
    QGuiApplication::clipboard()->setText(text);
}
