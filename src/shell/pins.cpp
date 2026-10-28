#include "pins.h"
#include "shell/launch.h"
#include "config/config.h"
#include "windows/appwindows.h"
#include "windows/docks.h"
#include "windows/windowlist.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QHash>
#include <QJSEngine>

#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <knownfolders.h>

Pins *Pins::s_instance = nullptr;

namespace {

const QString kLeft = QStringLiteral("island.bubbles.left");

// Onde o menu do Explorer mora: arquivos, pastas e o fundo da pasta aberta
// (este fixa a própria pasta, %V).
struct MenuKey {
    const wchar_t *key;
    const wchar_t *arg;
};
constexpr MenuKey kMenuKeys[] = {
    {L"Software\\Classes\\*\\shell\\Tamashi", L"%1"},
    {L"Software\\Classes\\Directory\\shell\\Tamashi", L"%1"},
    {L"Software\\Classes\\Directory\\Background\\shell\\Tamashi", L"%V"},
};

QString withoutNul(QString text)
{
    text.remove(QChar(0));
    return text;
}

// App da Store fixado pelo menu: "shell:AppsFolder\<AUMID>", não é arquivo.
bool isShellTarget(const QString &path)
{
    return path.startsWith(QLatin1StringView("shell:"), Qt::CaseInsensitive);
}

QString normalized(const QString &path)
{
    if (isShellTarget(path))
        return withoutNul(path);
    return QDir::toNativeSeparators(QDir::cleanPath(QFileInfo(withoutNul(path)).absoluteFilePath()));
}

bool isScript(const QString &suffix)
{
    return suffix == u"ps1" || suffix == u"bat" || suffix == u"cmd" || suffix == u"py";
}

QVariantMap entryFor(const QString &path)
{
    if (isShellTarget(path))
        return {{QStringLiteral("type"), QStringLiteral("app")}, {QStringLiteral("target"), path},
                {QStringLiteral("name"), path.section(u'\\', -1).section(u'!', -1)}};
    const QFileInfo fi(path);
    const QString suffix = fi.suffix().toLower();
    QString type = QStringLiteral("file");
    if (fi.isDir())
        type = QStringLiteral("folder");
    else if (suffix == u"exe" || suffix == u"lnk" || suffix == u"url" || suffix == u"appref-ms")
        type = QStringLiteral("app");
    else if (isScript(suffix))
        type = QStringLiteral("script");
    // Atalho e exe sem a extensão; raiz de disco ("C:\") pelo caminho.
    QString name = type == u"app" ? fi.completeBaseName() : fi.fileName();
    if (name.isEmpty())
        name = path;
    return {{QStringLiteral("type"), type}, {QStringLiteral("target"), path}, {QStringLiteral("name"), name}};
}

// Script fixado: o programa e os argumentos, sem janela de console.
void prepareScript(QProcess &p, const QString &target)
{
    const QFileInfo fi(target);
    const QString suffix = fi.suffix().toLower();
    if (fi.isFile() && suffix == u"ps1") {
        p.setProgram(QStringLiteral("powershell.exe"));
        p.setArguments({QStringLiteral("-NoProfile"), QStringLiteral("-ExecutionPolicy"), QStringLiteral("Bypass"),
                        QStringLiteral("-File"), QDir::toNativeSeparators(target)});
    } else {
        // .bat, .cmd, .py (pela associação) ou um comando escrito na config.
        p.setProgram(QStringLiteral("cmd.exe"));
        const QString line = fi.isFile() && isScript(suffix)
            ? u'"' + QDir::toNativeSeparators(target) + u'"' : target;
        p.setNativeArguments(QStringLiteral("/d /s /c \"") + line + u'"');
    }
    p.setWorkingDirectory(fi.isFile() ? fi.absolutePath() : QDir::homePath());
    p.setCreateProcessArgumentsModifier([](QProcess::CreateProcessArguments *args) {
        args->flags |= CREATE_NO_WINDOW;
    });
}

} // namespace

Pins::Pins(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    // Fixados por versões que deixavam o \0 do --pin no caminho: conserta.
    QVariantList items = list();
    bool fixed = false;
    for (QVariant &v : items) {
        QVariantMap m = v.toMap();
        const QString target = m.value(QStringLiteral("target")).toString();
        if (!target.contains(QChar(0)))
            continue;
        // O \0 também escondia a extensão (o exe virava arquivo comum):
        // refaz o item pelo caminho limpo, mantendo o intervalo do script.
        QVariantMap fresh = entryFor(withoutNul(target));
        if (m.contains(QStringLiteral("interval")))
            fresh.insert(QStringLiteral("interval"), m.value(QStringLiteral("interval")));
        v = fresh;
        fixed = true;
    }
    if (fixed)
        save(items);
}

Pins::~Pins()
{
    if (s_instance == this)
        s_instance = nullptr;
}

Pins *Pins::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        new Pins(nullptr);
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

QVariantList Pins::list()
{
    if (!Config::instance())
        return {};
    return Config::instance()->shell().value(QStringLiteral("island")).toMap()
        .value(QStringLiteral("bubbles")).toMap().value(QStringLiteral("left")).toList();
}

void Pins::save(const QVariantList &items)
{
    if (Config::instance())
        Config::instance()->setValue(QStringLiteral("shell"), kLeft, items);
}

bool Pins::toggle(const QString &path)
{
    const QString target = normalized(path);
    QVariantList items = list();
    for (qsizetype i = 0; i < items.size(); ++i) {
        const QString t = items[i].toMap().value(QStringLiteral("target")).toString();
        if (t.compare(target, Qt::CaseInsensitive) == 0) {
            items.removeAt(i);
            save(items);
            return false;
        }
    }
    items.append(entryFor(target));
    save(items);
    return true;
}

void Pins::received(const QString &path)
{
    if (path.isEmpty())
        return;
    const bool added = toggle(path);
    if (s_instance)
        emit s_instance->pinned(entryFor(normalized(path)).value(QStringLiteral("name")).toString(), added);
}

void Pins::pickShortcut(const QString &dockId)
{
    QTimer::singleShot(0, this, [dockId] {
        IFileOpenDialog *dialog = nullptr;
        if (FAILED(CoCreateInstance(CLSID_FileOpenDialog, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&dialog))))
            return;
        // Atalho (.lnk) escolhido fica atalho: guarda os argumentos e o ícone dele.
        FILEOPENDIALOGOPTIONS opts = 0;
        dialog->GetOptions(&opts);
        dialog->SetOptions(opts | FOS_FORCEFILESYSTEM | FOS_FILEMUSTEXIST | FOS_NODEREFERENCELINKS);
        const std::wstring apps = QCoreApplication::translate("Pins", "Apps e atalhos").toStdWString();
        const std::wstring all = QCoreApplication::translate("Pins", "Todos os arquivos").toStdWString();
        const COMDLG_FILTERSPEC filters[] = {
            {apps.c_str(), L"*.exe;*.lnk;*.url;*.appref-ms;*.bat;*.cmd;*.ps1;*.py"},
            {all.c_str(), L"*.*"},
        };
        dialog->SetFileTypes(UINT(std::size(filters)), filters);
        const std::wstring title = QCoreApplication::translate("Pins", "Escolha o app do atalho").toStdWString();
        dialog->SetTitle(title.c_str());
        // Começa no menu Iniciar, onde ficam os atalhos dos apps instalados.
        IShellItem *start = nullptr;
        if (SUCCEEDED(SHGetKnownFolderItem(FOLDERID_CommonPrograms, KF_FLAG_DEFAULT, nullptr, IID_PPV_ARGS(&start)))) {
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
        if (path.isEmpty())
            return;
        const QString id = QStringLiteral("shortcut:")
            + QString::fromLatin1(normalized(path).toUtf8().toBase64(QByteArray::Base64UrlEncoding));
        if (Docks *docks = Docks::instance())
            docks->placeWidget(id, dockId, -1);
    });
}

QVariantMap Pins::shortcut(const QString &widgetId) const
{
    static const QString prefix = QStringLiteral("shortcut:");
    if (!widgetId.startsWith(prefix))
        return {};
    const QString path = QString::fromUtf8(QByteArray::fromBase64(widgetId.mid(prefix.size()).toLatin1(),
                                                                  QByteArray::Base64UrlEncoding));
    if (path.isEmpty())
        return {};
    QVariantMap entry = entryFor(path);
    // Exe: o nome que o app dá a si mesmo (FileDescription), como na lista de janelas.
    if (QFileInfo(path).suffix().compare(u"exe", Qt::CaseInsensitive) == 0) {
        const QString friendly = appwin::friendlyName(path);
        if (!friendly.isEmpty())
            entry.insert(QStringLiteral("name"), friendly);
    }
    entry.insert(QStringLiteral("icon"), iconUrl(path));
    return entry;
}

QString Pins::iconUrl(const QString &path) const
{
    return QStringLiteral("image://appicon/file/")
        + QString::fromLatin1(path.toUtf8().toBase64(QByteArray::Base64UrlEncoding));
}

void Pins::open(const QVariantMap &entry)
{
    const QString type = entry.value(QStringLiteral("type")).toString();
    const QString target = entry.value(QStringLiteral("target")).toString();
    if (target.isEmpty() || type == u"widget")
        return;
    if (type == u"script") {
        QProcess p;
        prepareScript(p, target);
        p.startDetached();
        return;
    }
    if (type != u"app") {
        launch::openLater(target);
        return;
    }
    // App já aberto: vai para a janela dele, como a barra do Windows. Fora do
    // clique do QML (o atalho é lido por COM).
    QTimer::singleShot(0, this, [target] {
        const appwin::AppIdentity id = appwin::appIdentity(target);
        if (!WindowList::focusApp(id.aumid, id.exe))
            launch::openLater(target);
    });
}

void Pins::remove(int index)
{
    QVariantList items = list();
    if (index < 0 || index >= items.size())
        return;
    items.removeAt(index);
    save(items);
}

void Pins::move(int from, int to)
{
    QVariantList items = list();
    if (from < 0 || from >= items.size() || to < 0 || to >= items.size() || from == to)
        return;
    items.move(from, to);
    save(items);
}

void Pins::addWidget(const QString &name)
{
    static const QHash<QString, QString> names = {
        {QStringLiteral("cpu"), QStringLiteral("CPU")},
        {QStringLiteral("ram"), QStringLiteral("Memória")},
        {QStringLiteral("battery"), QStringLiteral("Bateria")},
        {QStringLiteral("media"), QStringLiteral("Mídia")},
    };
    if (!names.contains(name))
        return;
    QVariantList items = list();
    items.append(QVariantMap{{QStringLiteral("type"), QStringLiteral("widget")},
                             {QStringLiteral("target"), name},
                             {QStringLiteral("name"), names.value(name)}});
    save(items);
}

bool Pins::has(const QString &target) const
{
    const QString t = normalized(target);
    for (const QVariant &v : list()) {
        if (v.toMap().value(QStringLiteral("target")).toString().compare(t, Qt::CaseInsensitive) == 0)
            return true;
    }
    return false;
}

void Pins::toggleTarget(const QString &target, const QString &name)
{
    if (target.isEmpty())
        return;
    if (!toggle(target) || name.isEmpty())
        return;
    // Fixou: troca o nome deduzido do caminho pelo nome do app.
    QVariantList items = list();
    if (items.isEmpty())
        return;
    QVariantMap last = items.last().toMap();
    last.insert(QStringLiteral("name"), name);
    items.last() = last;
    save(items);
}

bool Pins::explorerMenu() const
{
    HKEY key = nullptr;
    if (RegOpenKeyExW(HKEY_CURRENT_USER, kMenuKeys[0].key, 0, KEY_READ, &key) != ERROR_SUCCESS)
        return false;
    RegCloseKey(key);
    return true;
}

void Pins::setExplorerMenu(bool on)
{
    if (on == explorerMenu())
        return;
    const std::wstring exe = QDir::toNativeSeparators(QCoreApplication::applicationFilePath()).toStdWString();
    for (const MenuKey &k : kMenuKeys) {
        if (!on) {
            RegDeleteTreeW(HKEY_CURRENT_USER, k.key);
            continue;
        }
        auto set = [](const std::wstring &sub, const wchar_t *name, const std::wstring &value) {
            RegSetKeyValueW(HKEY_CURRENT_USER, sub.c_str(), name, REG_SZ, value.c_str(),
                            DWORD((value.size() + 1) * sizeof(wchar_t)));
        };
        const std::wstring sub = k.key;
        set(sub, L"MUIVerb", tr("Fixar no Tamashi").toStdWString());
        set(sub, L"Icon", exe + L",0");
        set(sub + L"\\command", nullptr, L"\"" + exe + L"\" --pin \"" + k.arg + L"\"");
    }
    emit explorerMenuChanged();
}

ScriptOutput::ScriptOutput(QObject *parent)
    : QObject(parent)
{
    m_timer.callOnTimeout(this, &ScriptOutput::runNow);
    // Script travado não segura a bolha: 10 s e encerra.
    m_timeout.setSingleShot(true);
    m_timeout.setInterval(10000);
    m_timeout.callOnTimeout(this, [this] {
        if (m_process)
            m_process->kill();
    });
}

ScriptOutput::~ScriptOutput()
{
    if (m_process) {
        m_process->disconnect(this);
        m_process->kill();
        m_process->waitForFinished(500);
    }
}

void ScriptOutput::setCommand(const QString &command)
{
    if (command == m_command)
        return;
    m_command = command;
    emit commandChanged();
    update();
}

void ScriptOutput::setInterval(int seconds)
{
    if (seconds == m_interval)
        return;
    m_interval = seconds;
    emit intervalChanged();
    update();
}

void ScriptOutput::setActive(bool active)
{
    if (active == m_active)
        return;
    m_active = active;
    emit activeChanged();
    update();
}

void ScriptOutput::update()
{
    const bool on = m_active && m_interval > 0 && !m_command.isEmpty();
    if (!on) {
        m_timer.stop();
        return;
    }
    // Pelo menos 5 s entre rodadas.
    m_timer.setInterval(qMax(5, m_interval) * 1000);
    if (!m_timer.isActive()) {
        m_timer.start();
        runNow();
    }
}

void ScriptOutput::runNow()
{
    if (m_process)
        return;
    m_process = new QProcess(this);
    prepareScript(*m_process, m_command);
    connect(m_process, &QProcess::finished, this, [this] {
        m_timeout.stop();
        const QString out = QString::fromLocal8Bit(m_process->readAllStandardOutput());
        m_process->deleteLater();
        m_process = nullptr;
        QString line;
        for (const QString &l : out.split(u'\n')) {
            line = l.trimmed();
            if (!line.isEmpty())
                break;
        }
        line = line.left(80);
        if (line != m_output) {
            m_output = line;
            emit outputChanged();
        }
    });
    connect(m_process, &QProcess::errorOccurred, this, [this](QProcess::ProcessError e) {
        // Não abriu: finished não vem.
        if (e == QProcess::FailedToStart && m_process) {
            m_timeout.stop();
            m_process->deleteLater();
            m_process = nullptr;
        }
    });
    m_process->start();
    m_timeout.start();
}
