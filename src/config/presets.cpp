#include "presets.h"
#include "config/config.h"
#include "config/presetcore.h"

#include <QCoreApplication>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJSEngine>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUuid>

#include <windows.h>
#include <shlobj.h>
#include <shobjidl.h>

#include <iterator>

Presets *Presets::s_instance = nullptr;

namespace {

const QString kExt = QStringLiteral("tamashi-preset");

QVariantMap readJson(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly))
        return {};
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll());
    return doc.isObject() ? doc.object().toVariantMap() : QVariantMap();
}

bool writeJson(const QString &path, const QVariantMap &map)
{
    QSaveFile f(path);
    if (!f.open(QIODevice::WriteOnly))
        return false;
    f.write(QJsonDocument(QJsonObject::fromVariantMap(map)).toJson(QJsonDocument::Indented));
    return f.commit();
}

QString userFile()
{
    return Config::instance()->userDir() + QStringLiteral("/presets.json");
}

// Diálogo de arquivo do Windows (abrir ou salvar); vazio = cancelou.
QString fileDialog(bool saving, const QString &title, const QString &suggested)
{
    IFileDialog *dialog = nullptr;
    if (FAILED(CoCreateInstance(saving ? CLSID_FileSaveDialog : CLSID_FileOpenDialog, nullptr, CLSCTX_INPROC_SERVER,
                                IID_PPV_ARGS(&dialog))))
        return {};
    FILEOPENDIALOGOPTIONS opts = 0;
    dialog->GetOptions(&opts);
    dialog->SetOptions(opts | FOS_FORCEFILESYSTEM | (saving ? FOS_OVERWRITEPROMPT : FOS_FILEMUSTEXIST));
    const std::wstring presets = QCoreApplication::translate("Presets", "Presets do Tamashi").toStdWString();
    const std::wstring all = QCoreApplication::translate("Presets", "Todos os arquivos").toStdWString();
    const COMDLG_FILTERSPEC filters[] = {
        {presets.c_str(), L"*.tamashi-preset;*.json"},
        {all.c_str(), L"*.*"},
    };
    dialog->SetFileTypes(saving ? 1 : UINT(std::size(filters)), filters);
    dialog->SetDefaultExtension(L"tamashi-preset");
    const std::wstring t = title.toStdWString();
    dialog->SetTitle(t.c_str());
    if (!suggested.isEmpty()) {
        const std::wstring name = suggested.toStdWString();
        dialog->SetFileName(name.c_str());
    }
    IShellItem *start = nullptr;
    if (SUCCEEDED(SHGetKnownFolderItem(FOLDERID_Downloads, KF_FLAG_DEFAULT, nullptr, IID_PPV_ARGS(&start)))) {
        dialog->SetFolder(start);
        start->Release();
    }
    QString path;
    if (SUCCEEDED(dialog->Show(nullptr))) {
        IShellItem *item = nullptr;
        if (SUCCEEDED(dialog->GetResult(&item))) {
            PWSTR p = nullptr;
            if (SUCCEEDED(item->GetDisplayName(SIGDN_FILESYSPATH, &p))) {
                path = QString::fromWCharArray(p);
                CoTaskMemFree(p);
            }
            item->Release();
        }
    }
    dialog->Release();
    return path;
}

} // namespace

Presets::Presets(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    m_settle.setSingleShot(true);
    m_settle.setInterval(1500);
    connect(&m_settle, &QTimer::timeout, this, [this] {
        takeBaseline();
        save();
    });
    load();
    if (Config *cfg = Config::instance())
        connect(cfg, &Config::changed, this, &Presets::updateDirty);
    updateDirty();
}

Presets::~Presets()
{
    if (s_instance == this)
        s_instance = nullptr;
}

Presets *Presets::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

void Presets::load()
{
    m_factory = readJson(QCoreApplication::applicationDirPath() + QStringLiteral("/config/presets.json"))
                    .value(QStringLiteral("list")).toList();
    const QVariantMap user = readJson(userFile());
    m_user = user.value(QStringLiteral("list")).toList();
    m_active = user.value(QStringLiteral("active")).toString();
    m_baseline = user.value(QStringLiteral("baseline")).toString().toUtf8();
}

void Presets::save()
{
    QVariantMap m{{"list", m_user}, {"active", m_active}, {"baseline", QString::fromUtf8(m_baseline)}};
    if (!writeJson(userFile(), m))
        qWarning() << "presets: não gravou" << userFile();
    emit changed();
}

QList<Presets::Entry> Presets::entries() const
{
    QList<Entry> out;
    QStringList seen;
    for (const QVariant &v : m_factory) {
        const QVariantMap f = v.toMap();
        Entry e;
        e.id = f.value("id").toString();
        e.name = f.value("name").toString();
        e.shell = f.value("shell").toMap();
        e.tokens = f.value("tokens").toMap();
        e.factory = true;
        seen << e.id;
        const int i = userIndex(e.id);
        if (i >= 0) {
            const QVariantMap u = m_user.at(i).toMap();
            if (u.value("hidden").toBool())
                continue;
            e.name = u.value("name", e.name).toString();
            e.shell = u.value("shell").toMap();
            e.tokens = u.value("tokens").toMap();
            e.edited = true;
        }
        out << e;
    }
    for (const QVariant &v : m_user) {
        const QVariantMap u = v.toMap();
        if (seen.contains(u.value("id").toString()) || u.value("hidden").toBool())
            continue;
        Entry e;
        e.id = u.value("id").toString();
        e.name = u.value("name").toString();
        e.shell = u.value("shell").toMap();
        e.tokens = u.value("tokens").toMap();
        out << e;
    }
    return out;
}

QVariantList Presets::list() const
{
    QVariantList out;
    for (const Entry &e : entries())
        out << QVariantMap{{"id", e.id}, {"name", e.name}, {"factory", e.factory}, {"edited", e.edited}};
    return out;
}

bool Presets::factoryHidden() const
{
    for (const QVariant &v : m_user)
        if (v.toMap().value("hidden").toBool())
            return true;
    return false;
}

int Presets::userIndex(const QString &id) const
{
    for (int i = 0; i < m_user.size(); ++i)
        if (m_user.at(i).toMap().value("id").toString() == id)
            return i;
    return -1;
}

QVariantMap Presets::userEntry(const Entry &e) const
{
    return {{"id", e.id}, {"name", e.name}, {"shell", e.shell}, {"tokens", e.tokens}};
}

void Presets::putUser(const Entry &e)
{
    const int i = userIndex(e.id);
    if (i >= 0)
        m_user[i] = userEntry(e);
    else
        m_user << userEntry(e);
}

QByteArray Presets::current() const
{
    const Config *cfg = Config::instance();
    return presetcore::canonical(presetcore::capture(cfg->userShell()), cfg->userTokens());
}

void Presets::takeBaseline()
{
    m_baseline = current();
    updateDirty();
}

void Presets::updateDirty()
{
    const bool d = !m_active.isEmpty() && !m_settle.isActive() && current() != m_baseline;
    if (d != m_dirty) {
        m_dirty = d;
        emit dirtyChanged();
    }
}

QString Presets::freeName(const QString &base) const
{
    const QString b = base.trimmed().isEmpty() ? tr("Meu preset") : base.trimmed();
    QStringList names;
    for (const Entry &e : entries())
        names << e.name.toLower();
    QString name = b;
    for (int n = 2; names.contains(name.toLower()); ++n)
        name = QStringLiteral("%1 %2").arg(b).arg(n);
    return name;
}

void Presets::apply(const QString &id)
{
    QTimer::singleShot(0, this, [this, id] {
        for (const Entry &e : entries()) {
            if (e.id != id)
                continue;
            Config *cfg = Config::instance();
            m_active = id;
            m_settle.start();
            cfg->replaceUser(presetcore::apply(cfg->userShell(), e.shell), e.tokens);
            qInfo() << "presets: aplicou" << id;
            save();
            updateDirty();
            return;
        }
    });
}

QString Presets::saveAs(const QString &name)
{
    const Config *cfg = Config::instance();
    Entry e;
    e.id = QStringLiteral("u") + QUuid::createUuid().toString(QUuid::Id128).left(8);
    e.name = freeName(name);
    e.shell = presetcore::capture(cfg->userShell());
    e.tokens = cfg->userTokens();
    putUser(e);
    m_active = e.id;
    takeBaseline();
    save();
    return e.id;
}

void Presets::overwrite(const QString &id)
{
    const Config *cfg = Config::instance();
    for (Entry e : entries()) {
        if (e.id != id)
            continue;
        e.shell = presetcore::capture(cfg->userShell());
        e.tokens = cfg->userTokens();
        putUser(e);
        m_active = id;
        takeBaseline();
        save();
        return;
    }
}

void Presets::rename(const QString &id, const QString &name)
{
    const QString n = name.trimmed();
    if (n.isEmpty())
        return;
    for (Entry e : entries()) {
        if (e.id != id || e.name == n)
            continue;
        e.name = n;
        putUser(e);
        save();
        return;
    }
}

void Presets::remove(const QString &id)
{
    bool factory = false;
    for (const QVariant &v : m_factory)
        factory = factory || v.toMap().value("id").toString() == id;
    const int i = userIndex(id);
    if (factory) {
        const QVariantMap hidden{{"id", id}, {"hidden", true}};
        if (i >= 0)
            m_user[i] = hidden;
        else
            m_user << hidden;
    } else if (i >= 0) {
        m_user.removeAt(i);
    }
    if (m_active == id)
        m_active.clear();
    save();
    updateDirty();
}

void Presets::restore(const QString &id)
{
    const int i = userIndex(id);
    bool factory = false;
    for (const QVariant &v : m_factory)
        factory = factory || v.toMap().value("id").toString() == id;
    if (!factory || i < 0)
        return;
    m_user.removeAt(i);
    save();
    // O ativo voltou ao original: aplica de novo para a tela bater com ele.
    if (m_active == id)
        apply(id);
}

void Presets::restoreFactory()
{
    for (int i = m_user.size() - 1; i >= 0; --i)
        if (m_user.at(i).toMap().value("hidden").toBool())
            m_user.removeAt(i);
    save();
}

void Presets::exportPreset(const QString &id)
{
    QTimer::singleShot(0, this, [this, id] {
        for (const Entry &e : entries()) {
            if (e.id != id)
                continue;
            const QString path = fileDialog(true, tr("Exportar preset"),
                                            presetcore::fileName(e.name) + u'.' + kExt);
            if (path.isEmpty())
                return;
            const QVariantMap file{{"tamashiPreset", 1}, {"name", e.name}, {"shell", e.shell}, {"tokens", e.tokens}};
            if (writeJson(path, file))
                emit exported(path);
            else
                emit failed(tr("Não deu para gravar %1").arg(QDir::toNativeSeparators(path)));
            return;
        }
    });
}

void Presets::importPreset()
{
    QTimer::singleShot(0, this, [this] {
        const QString path = fileDialog(false, tr("Importar preset"), QString());
        if (path.isEmpty())
            return;
        const QString name = importFile(path);
        if (name.isEmpty())
            emit failed(tr("%1 não é um preset do Tamashi").arg(QFileInfo(path).fileName()));
    });
}

QString Presets::importFile(const QString &path)
{
    const QVariantMap file = readJson(path);
    if (!file.contains("tamashiPreset") || file.value("shell").typeId() != QMetaType::QVariantMap)
        return {};
    Entry e;
    e.id = QStringLiteral("u") + QUuid::createUuid().toString(QUuid::Id128).left(8);
    e.name = freeName(file.value("name", QFileInfo(path).completeBaseName()).toString().left(60));
    // Só o recorte: nada pessoal entra por um arquivo de outra pessoa.
    e.shell = presetcore::capture(file.value("shell").toMap());
    e.tokens = file.value("tokens").toMap();
    putUser(e);
    save();
    emit imported(e.name);
    return e.name;
}
