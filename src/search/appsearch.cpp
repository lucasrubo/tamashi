#include "appsearch.h"
#include "filesearch.h"
#include "shell/launch.h"
#include "windows/windowlist.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDesktopServices>
#include <QDir>
#include <QFileInfo>
#include <QPointer>
#include <QSettings>
#include <QThreadPool>

#include <thread>
#include <QGuiApplication>
#include <QJSEngine>
#include <QRegularExpression>
#include <QUrl>

#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <propsys.h>

namespace {

// PKEY_Link_TargetParsingPath, sem depender de INITGUID/propkey.h
const PROPERTYKEY kLinkTargetParsingPath = {{0xB9B4B3FC, 0x2B51, 0x4A42, {0xB5, 0xD8, 0x32, 0x41, 0x46, 0xAF, 0xCF, 0x25}}, 2};

constexpr int kMaxResults = 8;
constexpr int kMaxFiles = 3;
// Janelas que casam com o texto (sem texto, até kMaxResults).
constexpr int kMaxWindows = 3;
constexpr int kMaxSettings = 2;
// Recentes guardados e quantos aparecem com a busca vazia.
constexpr int kKeepRecent = 20;
constexpr int kShowRecent = 3;
// Sem texto e com Recentes, as janelas abertas cedem lugar.
constexpr int kWindowsWithRecent = 3;
// Sem texto, linhas no total: uma a menos que kMaxResults, para os títulos
// Abertas e Recentes caberem na altura da ilha.
constexpr int kMaxEmpty = 7;
// Item aberto há pouco sobe na lista ao digitar.
constexpr int kRecentBoost = 200;

// Páginas das Configurações do Windows (e alguns painéis clássicos), com
// palavras em português e inglês para achar pelo que a pessoa lembrar.
struct SettingPage { const char *name; const char *keywords; const char *uri; };
const SettingPage kSettings[] = {
    {QT_TRANSLATE_NOOP("AppSearch", "Sobre"), "about sistema system pc computador especificações specs nome do pc versão windows", "ms-settings:about"},
    {QT_TRANSLATE_NOOP("AppSearch", "Tela"), "display monitor resolução resolution escala scale hdr brilho", "ms-settings:display"},
    {QT_TRANSLATE_NOOP("AppSearch", "Som"), "sound audio áudio volume alto-falante speaker microfone microphone", "ms-settings:sound"},
    {QT_TRANSLATE_NOOP("AppSearch", "Bluetooth e dispositivos"), "bluetooth devices dispositivos fone headphone", "ms-settings:bluetooth"},
    {QT_TRANSLATE_NOOP("AppSearch", "Wi-Fi"), "wifi wi-fi wireless rede sem fio", "ms-settings:network-wifi"},
    {QT_TRANSLATE_NOOP("AppSearch", "Rede e internet"), "network rede internet ethernet ip", "ms-settings:network"},
    {QT_TRANSLATE_NOOP("AppSearch", "VPN"), "vpn proxy", "ms-settings:network-vpn"},
    {QT_TRANSLATE_NOOP("AppSearch", "Windows Update"), "update atualização atualizar windows update", "ms-settings:windowsupdate"},
    {QT_TRANSLATE_NOOP("AppSearch", "Aplicativos instalados"), "apps aplicativos programas desinstalar uninstall installed", "ms-settings:appsfeatures"},
    {QT_TRANSLATE_NOOP("AppSearch", "Aplicativos padrão"), "default apps padrão navegador browser abrir com", "ms-settings:defaultapps"},
    {QT_TRANSLATE_NOOP("AppSearch", "Inicialização"), "startup inicialização iniciar com o windows", "ms-settings:startupapps"},
    {QT_TRANSLATE_NOOP("AppSearch", "Personalização"), "personalization personalizar aparência", "ms-settings:personalization"},
    {QT_TRANSLATE_NOOP("AppSearch", "Plano de fundo"), "background wallpaper papel de parede plano de fundo", "ms-settings:personalization-background"},
    {QT_TRANSLATE_NOOP("AppSearch", "Cores"), "colors cores modo escuro dark mode claro light accent destaque", "ms-settings:colors"},
    {QT_TRANSLATE_NOOP("AppSearch", "Temas"), "themes temas", "ms-settings:themes"},
    {QT_TRANSLATE_NOOP("AppSearch", "Barra de tarefas"), "taskbar barra de tarefas", "ms-settings:taskbar"},
    {QT_TRANSLATE_NOOP("AppSearch", "Notificações"), "notifications notificações não perturbe do not disturb", "ms-settings:notifications"},
    {QT_TRANSLATE_NOOP("AppSearch", "Energia e bateria"), "power energia bateria battery sleep suspender economia", "ms-settings:powersleep"},
    {QT_TRANSLATE_NOOP("AppSearch", "Armazenamento"), "storage armazenamento disco disk espaço", "ms-settings:storagesense"},
    {QT_TRANSLATE_NOOP("AppSearch", "Mouse"), "mouse cursor ponteiro touchpad", "ms-settings:mousetouchpad"},
    {QT_TRANSLATE_NOOP("AppSearch", "Teclado"), "keyboard teclado digitação typing", "ms-settings:typing"},
    {QT_TRANSLATE_NOOP("AppSearch", "Impressoras"), "printers impressora scanner", "ms-settings:printers"},
    {QT_TRANSLATE_NOOP("AppSearch", "Data e hora"), "date time data hora fuso relógio clock", "ms-settings:dateandtime"},
    {QT_TRANSLATE_NOOP("AppSearch", "Idioma e região"), "language idioma região region", "ms-settings:regionlanguage"},
    {QT_TRANSLATE_NOOP("AppSearch", "Privacidade e segurança"), "privacy privacidade permissões permissions câmera camera localização location", "ms-settings:privacy"},
    {QT_TRANSLATE_NOOP("AppSearch", "Contas"), "accounts contas usuário user senha password login", "ms-settings:yourinfo"},
    {QT_TRANSLATE_NOOP("AppSearch", "Acessibilidade"), "accessibility acessibilidade lupa narrador", "ms-settings:easeofaccess"},
    {QT_TRANSLATE_NOOP("AppSearch", "Jogos"), "gaming jogos game bar xbox", "ms-settings:gaming-gamebar"},
    {QT_TRANSLATE_NOOP("AppSearch", "Área de transferência"), "clipboard área de transferência histórico copiar", "ms-settings:clipboard"},
    {QT_TRANSLATE_NOOP("AppSearch", "Multitarefa"), "multitasking multitarefa snap ajustar janelas área de trabalho virtual", "ms-settings:multitasking"},
    {QT_TRANSLATE_NOOP("AppSearch", "Luz noturna"), "night light luz noturna filtro azul", "ms-settings:nightlight"},
    {QT_TRANSLATE_NOOP("AppSearch", "Segurança do Windows"), "security segurança antivírus defender firewall vírus", "windowsdefender:"},
    {QT_TRANSLATE_NOOP("AppSearch", "Gerenciador de dispositivos"), "device manager gerenciador de dispositivos drivers", "devmgmt.msc"},
    {QT_TRANSLATE_NOOP("AppSearch", "Painel de controle"), "control panel painel de controle", "control"},
    {QT_TRANSLATE_NOOP("AppSearch", "Gerenciador de tarefas"), "task manager gerenciador de tarefas processos", "taskmgr"},
};

// Pontua o nome contra a busca: começo do nome > começo de palavra >
// iniciais > trecho. -1 = não combina.
int score(const QString &name, const QString &q)
{
    if (name.startsWith(q))
        return 1000 - name.size();
    const int at = name.indexOf(q);
    if (at > 0) {
        const QChar before = name.at(at - 1);
        return (before.isLetterOrNumber() ? 250 : 800) - at;
    }
    // Iniciais das palavras ("vsc" -> "visual studio code").
    QString initials;
    bool wordStart = true;
    for (QChar c : name) {
        if (c.isLetterOrNumber()) {
            if (wordStart)
                initials += c;
            wordStart = false;
        } else {
            wordStart = true;
        }
    }
    return q.size() >= 2 && initials.startsWith(q) ? 300 - name.size() : -1;
}

// Só aceita expressões de calculadora: dígitos, operadores, parênteses.
bool looksLikeMath(const QString &q)
{
    static const QRegularExpression re(QStringLiteral(R"(^[\d\s\.\,\+\-\*\/\(\)\^%]+$)"));
    return re.match(q).hasMatch() && q.contains(QRegularExpression(QStringLiteral(R"([\+\-\*\/\^%])")))
           && q.contains(QRegularExpression(QStringLiteral(R"(\d)")));
}

QString evaluate(QString expr)
{
    expr.replace(u',', u'.').replace(u'^', QStringLiteral("**"));
    QJSEngine js;
    const QJSValue v = js.evaluate(expr);
    if (v.isError() || !v.isNumber() || !std::isfinite(v.toNumber()))
        return {};
    return QLocale(QLocale::Portuguese, QLocale::Brazil).toString(v.toNumber(), 'g', 12);
}

} // namespace

AppSearch::AppSearch(QObject *parent)
    : QAbstractListModel(parent)
{
    m_fileDebounce.setSingleShot(true);
    // Espera a digitação assentar antes de ir ao índice de arquivos.
    m_fileDebounce.setInterval(350);
    connect(&m_fileDebounce, &QTimer::timeout, this, &AppSearch::queryFiles);
    // Já monta a lista de apps e abre a conexão com o índice de arquivos ao
    // subir: a primeira Pesquisa abre pronta.
    loadRecent();
    buildIndex();
    filesearch::warmUp();
}

void AppSearch::loadRecent()
{
    m_recent.clear();
    const QVariantList list = QSettings().value(QStringLiteral("search/recent")).toList();
    for (const QVariant &v : list) {
        const QVariantMap m = v.toMap();
        Result r{m.value(QStringLiteral("kind")).toString(), m.value(QStringLiteral("name")).toString(),
                 m.value(QStringLiteral("detail")).toString(), m.value(QStringLiteral("target")).toString(), true};
        if (!r.kind.isEmpty() && !r.target.isEmpty())
            m_recent.append(r);
    }
}

void AppSearch::saveRecent() const
{
    QVariantList list;
    for (const Result &r : m_recent)
        list.append(QVariantMap{{QStringLiteral("kind"), r.kind}, {QStringLiteral("name"), r.name},
                                {QStringLiteral("detail"), r.detail}, {QStringLiteral("target"), r.target}});
    QSettings().setValue(QStringLiteral("search/recent"), list);
}

// O mais novo vai para o topo; o mesmo item não se repete.
void AppSearch::remember(const Result &r)
{
    if (r.kind != u"app" && r.kind != u"file" && r.kind != u"setting" && r.kind != u"web")
        return;
    for (qsizetype i = 0; i < m_recent.size(); ++i) {
        if (m_recent[i].kind == r.kind && m_recent[i].target == r.target) {
            m_recent.removeAt(i);
            break;
        }
    }
    Result stored = r;
    stored.recent = true;
    m_recent.prepend(stored);
    while (m_recent.size() > kKeepRecent)
        m_recent.removeLast();
    saveRecent();
}

bool AppSearch::isRecent(const QString &kind, const QString &target) const
{
    for (const Result &r : m_recent) {
        if (r.kind == kind && r.target == target)
            return true;
    }
    return false;
}

void AppSearch::forget(int row)
{
    if (row < 0 || row >= m_results.size() || !m_results[row].recent)
        return;
    const Result gone = m_results[row];
    for (qsizetype i = 0; i < m_recent.size(); ++i) {
        if (m_recent[i].kind == gone.kind && m_recent[i].target == gone.target) {
            m_recent.removeAt(i);
            break;
        }
    }
    saveRecent();
    search();
}

void AppSearch::refreshIndex()
{
    // Lista velha: refaz em segundo plano e segue com a atual enquanto isso.
    // As janelas mudam o tempo todo: refaz a busca de qualquer jeito.
    if (!m_indexedAt.isValid() || m_indexedAt.secsTo(QDateTime::currentDateTime()) >= 60)
        buildIndex();
    search();
}

// Ler shell:AppsFolder leva de décimos a mais de um segundo: era feito na
// thread da interface ao abrir a Pesquisa, e a ilha travava. Agora numa
// thread própria; a resposta substitui a lista e refaz a busca.
void AppSearch::buildIndex()
{
    if (m_indexing)
        return;
    m_indexing = true;
    QPointer<AppSearch> self(this);
    std::thread([self] {
        const HRESULT com = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
        QList<App> apps = collectApps();
        if (SUCCEEDED(com))
            CoUninitialize();
        QMetaObject::invokeMethod(QCoreApplication::instance(), [self, apps] {
            if (!self)
                return;
            self->m_indexing = false;
            self->m_apps = apps;
            self->m_indexedAt = QDateTime::currentDateTime();
            self->search();
        }, Qt::QueuedConnection);
    }).detach();
}

QList<AppSearch::App> AppSearch::collectApps()
{
    QList<App> apps;
    IShellItem *folder = nullptr;
    if (FAILED(SHGetKnownFolderItem(FOLDERID_AppsFolder, KF_FLAG_DEFAULT, nullptr, IID_PPV_ARGS(&folder))))
        return apps;

    IEnumShellItems *items = nullptr;
    if (SUCCEEDED(folder->BindToHandler(nullptr, BHID_EnumItems, IID_PPV_ARGS(&items)))) {
        IShellItem *item = nullptr;
        while (items->Next(1, &item, nullptr) == S_OK) {
            LPWSTR display = nullptr, parsing = nullptr;
            if (SUCCEEDED(item->GetDisplayName(SIGDN_NORMALDISPLAY, &display))
                && SUCCEEDED(item->GetDisplayName(SIGDN_PARENTRELATIVEPARSING, &parsing))) {
                const QString name = QString::fromWCharArray(display);
                apps.append({name, name.toLower(), QString::fromWCharArray(parsing)});
            }
            CoTaskMemFree(display);
            CoTaskMemFree(parsing);
            item->Release();
        }
        items->Release();
    }
    folder->Release();
    return apps;
}

void AppSearch::setQuery(const QString &query)
{
    if (query == m_query)
        return;
    m_query = query;
    emit queryChanged();
    search();
}

void AppSearch::search()
{
    const QString q = m_query.trimmed().toLower();
    m_windows.clear();
    m_settings.clear();
    m_local.clear();
    // Arquivos: os da busca anterior ficam até a nova responder, para a lista
    // não encolher e crescer a cada tecla.
    if (q.size() < 2)
        m_files.clear();

    // Páginas das Configurações: pelo nome ou por uma das palavras.
    if (!q.isEmpty()) {
        QList<std::pair<int, const SettingPage *>> pages;
        for (const SettingPage &page : kSettings) {
            // Pelo nome no idioma da tela e pelo original em português.
            const int byName = qMax(score(tr(page.name).toLower(), q), score(QString::fromUtf8(page.name).toLower(), q));
            const int byWord = score(QString::fromUtf8(page.keywords), q);
            int s = qMax(byName, byWord >= 0 ? byWord - 1 : -1);
            if (s >= 0 && isRecent(QStringLiteral("setting"), QString::fromLatin1(page.uri)))
                s += kRecentBoost;
            if (s >= 0)
                pages.append({s, &page});
        }
        std::stable_sort(pages.begin(), pages.end(),
                         [](const auto &a, const auto &b) { return a.first > b.first; });
        for (const auto &[s, page] : pages.mid(0, kMaxSettings)) {
            const QString uri = QString::fromLatin1(page->uri);
            m_settings.append({QStringLiteral("setting"), tr(page->name),
                               tr("Configurações"), uri, isRecent(QStringLiteral("setting"), uri)});
        }
    }

    // Recentes que ainda existem (arquivo apagado sai da lista).
    QList<Result> recent;
    if (q.isEmpty()) {
        for (const Result &r : std::as_const(m_recent)) {
            if (recent.size() >= kShowRecent)
                break;
            if (r.kind == u"file" && !QFileInfo::exists(r.target))
                continue;
            recent.append(r);
        }
    }

    // Janelas abertas: pelo título ou pelo nome do app.
    const int maxWindows = !q.isEmpty() ? kMaxWindows
                         : recent.isEmpty() ? kMaxResults : qMax(kWindowsWithRecent, kMaxEmpty - int(recent.size()));
    for (const WindowList::Open &w : WindowList::openWindows()) {
        if (m_windows.size() >= maxWindows)
            break;
        if (!q.isEmpty() && score(w.title.toLower(), q) < 0 && score(w.app.toLower(), q) < 0)
            continue;
        m_windows.append({QStringLiteral("window"), w.title,
                          w.app.isEmpty() ? QStringLiteral("Aberta") : w.app, QString::number(w.hwnd)});
    }

    // Sem texto: os Recentes vêm logo depois das janelas (compose).
    m_local = recent.mid(0, qMax(0, kMaxResults - int(m_windows.size())));

    if (!q.isEmpty()) {
        if (looksLikeMath(q)) {
            const QString value = evaluate(q);
            if (!value.isEmpty())
                m_local.append({QStringLiteral("calc"), value, m_query.trimmed() + QStringLiteral(" ="), value});
        }

        QList<std::pair<int, const App *>> ranked;
        for (const App &app : std::as_const(m_apps)) {
            int s = score(app.lower, q);
            if (s >= 0 && isRecent(QStringLiteral("app"), app.parsingName))
                s += kRecentBoost;
            if (s >= 0)
                ranked.append({s, &app});
        }
        std::stable_sort(ranked.begin(), ranked.end(),
                         [](const auto &a, const auto &b) { return a.first > b.first; });
        for (const auto &[s, app] : ranked) {
            if (m_local.size() >= kMaxResults - 1)
                break;
            m_local.append({QStringLiteral("app"), app->name, QStringLiteral("App"), app->parsingName,
                            isRecent(QStringLiteral("app"), app->parsingName)});
        }
    }

    compose();
    // Arquivos: espera a digitação parar um instante antes de ir ao índice.
    ++m_generation;
    if (q.size() >= 2)
        m_fileDebounce.start();
    else
        m_fileDebounce.stop();
}

void AppSearch::queryFiles()
{
    const quint64 generation = m_generation;
    const QString text = m_query.trimmed();
    QPointer<AppSearch> self(this);
    // Thread de busca com a conexão ao Windows Search já aberta (filesearch).
    filesearch::queryAsync(text, kMaxFiles, [self, generation](QList<filesearch::Hit> hits) {
        QMetaObject::invokeMethod(QCoreApplication::instance(), [self, generation, hits] {
            // Resposta de uma busca antiga: o texto já mudou.
            if (!self || generation != self->m_generation)
                return;
            self->m_files.clear();
            for (const filesearch::Hit &h : hits)
                self->m_files.append({QStringLiteral("file"), h.name, QFileInfo(h.path).dir().dirName(), h.path,
                                      self->isRecent(QStringLiteral("file"), h.path)});
            self->compose();
        }, Qt::QueuedConnection);
    });
}

void AppSearch::compose()
{
    // Janelas abertas primeiro, calculadora e apps, depois arquivos, e a web
    // por último; apps cedem lugar para caber tudo na ilha. Sem texto, só as
    // janelas e os Recentes.
    QList<Result> out = m_windows;
    if (m_query.trimmed().isEmpty()) {
        out += m_local;
    } else {
        const int room = kMaxResults - 1 - int(m_files.size()) - int(m_windows.size()) - int(m_settings.size());
        out += m_local.mid(0, qMax(0, room));
        out += m_settings;
        out += m_files;
        out.append({QStringLiteral("web"), m_query.trimmed(), QStringLiteral("Pesquisar na web"),
                    m_query.trimmed(), isRecent(QStringLiteral("web"), m_query.trimmed())});
    }

    beginResetModel();
    m_results = out;
    endResetModel();
    emit countChanged();
}

int AppSearch::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : int(m_results.size());
}

QVariant AppSearch::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_results.size())
        return {};
    const Result &r = m_results[index.row()];
    switch (role) {
    case NameRole: return r.name;
    case KindRole: return r.kind;
    case DetailRole: return r.detail;
    case RecentRole: return r.recent;
    case IconRole:
        // base64url: caminhos com acento ou barra não sobrevivem ao id da URL.
        if (r.kind == u"window")
            return QStringLiteral("image://appicon/%1").arg(r.target);
        if (r.kind == u"app" || r.kind == u"file")
            return QStringLiteral("image://appicon/%1/%2").arg(r.kind, QString::fromLatin1(
                r.target.toUtf8().toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals)));
        return QString();
    }
    return {};
}

QHash<int, QByteArray> AppSearch::roleNames() const
{
    return {{NameRole, "name"}, {KindRole, "kind"}, {IconRole, "icon"}, {DetailRole, "detail"},
            {RecentRole, "recent"}};
}

bool AppSearch::launch(int row)
{
    if (row < 0 || row >= m_results.size())
        return false;
    // Cópia: guardar nos Recentes não pode mexer no item em uso.
    const Result r = m_results[row];
    remember(r);
    if (r.kind == u"window") {
        if (WindowList *windows = WindowList::instance())
            windows->activate(r.target.toULongLong());
        return true;
    }
    // Fora do clique (launch::openLater): a ilha fecha na hora, sem esperar.
    if (r.kind == u"setting") {
        launch::openLater(r.target);
        return true;
    }
    if (r.kind == u"app") {
        launch::openLater(QStringLiteral("shell:AppsFolder\\") + r.target);
        return true;
    }
    if (r.kind == u"file") {
        launch::openLater(QDir::toNativeSeparators(r.target));
        return true;
    }
    if (r.kind == u"web") {
        QUrl url(QStringLiteral("https://www.google.com/search"));
        url.setQuery(QStringLiteral("q=") + QString::fromLatin1(QUrl::toPercentEncoding(r.target)));
        return QDesktopServices::openUrl(url);
    }
    // Calculadora: Enter copia o resultado.
    QGuiApplication::clipboard()->setText(r.target);
    return true;
}

QString AppSearch::filePath(const Result &r)
{
    if (r.kind == u"file")
        return QDir::toNativeSeparators(r.target);
    if (r.kind != u"app")
        return {};
    // Item de shell:AppsFolder: o atalho do Iniciar aponta para o .exe.
    const std::wstring name = (QStringLiteral("shell:AppsFolder\\") + r.target).toStdWString();
    IShellItem2 *item = nullptr;
    if (FAILED(SHCreateItemFromParsingName(name.c_str(), nullptr, IID_PPV_ARGS(&item))))
        return {};
    QString path;
    PWSTR value = nullptr;
    if (SUCCEEDED(item->GetString(kLinkTargetParsingPath, &value)) && value) {
        path = QString::fromWCharArray(value);
        CoTaskMemFree(value);
    }
    item->Release();
    return QFileInfo::exists(path) ? QDir::toNativeSeparators(path) : QString();
}

bool AppSearch::canElevate(const Result &r)
{
    // Só app de desktop com .exe de verdade: app da Store (AUMID com "!") e
    // atalho para site não rodam como administrador.
    if (r.kind == u"app")
        return !r.target.contains(u'!') && filePath(r).endsWith(QStringLiteral(".exe"), Qt::CaseInsensitive);
    if (r.kind == u"file") {
        static const QStringList runnable{QStringLiteral("exe"), QStringLiteral("bat"), QStringLiteral("cmd"),
                                          QStringLiteral("msi"), QStringLiteral("lnk")};
        return runnable.contains(QFileInfo(r.target).suffix().toLower());
    }
    return false;
}

QVariantList AppSearch::actions(int row) const
{
    if (row < 0 || row >= m_results.size())
        return {};
    const Result &r = m_results[row];
    const auto item = [](const char *what, const QString &label, char16_t glyph) {
        return QVariantMap{{QStringLiteral("what"), QString::fromLatin1(what)},
                           {QStringLiteral("label"), label},
                           {QStringLiteral("glyph"), QString(QChar(glyph))}};
    };
    // Janela aberta: as ações do menu da aba Apps.
    if (r.kind == u"window") {
        const HWND hwnd = reinterpret_cast<HWND>(r.target.toULongLong());
        const bool minimized = IsIconic(hwnd);
        return {item("open", QStringLiteral("Mostrar"), 0xE8A7),
                item("new", QStringLiteral("Nova janela"), 0xE710),
                item("location", QStringLiteral("Abrir local do arquivo"), 0xE838),
                item("properties", QStringLiteral("Propriedades"), 0xE946),
                minimized ? item("restore", QStringLiteral("Restaurar"), 0xE923)
                          : item("minimize", QStringLiteral("Minimizar"), 0xE921),
                item("close", QStringLiteral("Fechar janela"), 0xE711)};
    }
    if (r.kind != u"app" && r.kind != u"file")
        return {};
    QVariantList out{item("open", QStringLiteral("Abrir"), 0xE8A7)};
    if (canElevate(r))
        out << item("admin", QStringLiteral("Executar como administrador"), 0xE7EF);
    if (!filePath(r).isEmpty()) {
        out << item("location", QStringLiteral("Abrir local do arquivo"), 0xE838)
            << item("copyPath", QStringLiteral("Copiar caminho"), 0xE8C8)
            << item("properties", QStringLiteral("Propriedades"), 0xE946);
    }
    return out;
}

bool AppSearch::runAction(int row, const QString &what)
{
    if (row < 0 || row >= m_results.size())
        return false;
    if (what == u"open")
        return launch(row);
    const Result r = m_results[row];
    if (r.kind == u"window") {
        WindowList *windows = WindowList::instance();
        if (!windows)
            return false;
        const quintptr hwnd = r.target.toULongLong();
        if (what == u"close")
            windows->close(hwnd);
        else
            windows->action(hwnd, what);
        // Só o que traz uma janela para a frente fecha a ilha.
        return what == u"new" || what == u"restore" || what == u"location" || what == u"properties";
    }
    const QString path = filePath(r);
    const std::wstring wpath = path.toStdWString();

    if (what == u"admin") {
        if (!canElevate(r))
            return false;
        remember(r);
        SHELLEXECUTEINFOW info{sizeof(info)};
        info.lpVerb = L"runas";
        info.nShow = SW_SHOWNORMAL;
        std::wstring file;
        PIDLIST_ABSOLUTE pidl = nullptr;
        if (r.kind == u"file") {
            file = wpath;
            info.lpFile = file.c_str();
        } else {
            // App do Iniciar: o verbo "runas" do próprio item (como no menu
            // do Iniciar), que acha o .exe pelo atalho.
            const std::wstring name = (QStringLiteral("shell:AppsFolder\\") + r.target).toStdWString();
            if (FAILED(SHParseDisplayName(name.c_str(), nullptr, &pidl, 0, nullptr)))
                return false;
            info.fMask = SEE_MASK_INVOKEIDLIST;
            info.lpIDList = pidl;
        }
        // Cancelar o UAC também cai aqui como falha; não é erro nosso.
        const bool ok = ShellExecuteExW(&info);
        if (pidl)
            CoTaskMemFree(pidl);
        if (!ok && r.kind == u"app" && !path.isEmpty()) {
            if (GetLastError() == ERROR_CANCELLED)
                return false;
            return reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, L"runas", wpath.c_str(), nullptr, nullptr,
                                                            SW_SHOWNORMAL)) > 32;
        }
        return ok;
    }
    if (path.isEmpty())
        return false;
    if (what == u"location") {
        if (PIDLIST_ABSOLUTE pidl = ILCreateFromPathW(wpath.c_str())) {
            SHOpenFolderAndSelectItems(pidl, 0, nullptr, 0);
            ILFree(pidl);
            return true;
        }
        return false;
    }
    if (what == u"copyPath") {
        QGuiApplication::clipboard()->setText(path);
        return true;
    }
    if (what == u"properties")
        return SHObjectProperties(nullptr, SHOP_FILEPATH, wpath.c_str(), nullptr);
    return false;
}
