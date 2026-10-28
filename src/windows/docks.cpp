#include "docks.h"
#include "appwindows.h"
#include "dockcore.h"
#include "config/config.h"

#include <QGuiApplication>
#include <QJSEngine>
#include <QHash>
#include <QJSValue>
#include <QPointer>
#include <QQuickWindow>
#include <QScreen>

#include <windows.h>

Docks *Docks::s_instance = nullptr;

namespace {

// Campos que o QML pode trocar com set().
const QStringList kSettable{"edge", "offset", "attach", "behavior", "style", "shape",
                            "iconSize", "group", "name", "screen", "pinned", "locked", "apps",
                            "allScreens", "screenApps"};

QStringList idsOf(const QVariantList &list)
{
    QStringList ids;
    for (const QVariant &v : list)
        ids << v.toMap().value("id").toString();
    return ids;
}

// Objeto ou lista vindos do JavaScript chegam como QJSValue.
QVariant plain(const QVariant &v)
{
    if (v.metaType() == QMetaType::fromType<QJSValue>())
        return v.value<QJSValue>().toVariant(QJSValue::ConvertJSObjects);
    return v;
}

// Janelas maximizadas vistas pelo hook: HWND -> monitor (só as maximizadas). Mover ou
// redimensionar sem mudar isso não agenda nada (arrastar solta dezenas de eventos por segundo).
QHash<HWND, HMONITOR> g_zoomed;

void CALLBACK onWinEvent(HWINEVENTHOOK, DWORD event, HWND hwnd, LONG idObject, LONG idChild, DWORD, DWORD)
{
    // Só eventos da janela em si, não de filhos, menus, cursor etc. Os de OBJID_WINDOW também
    // vêm de janelas filhas (controles): só as de nível de cima contam.
    if (!hwnd || idObject != OBJID_WINDOW || idChild != CHILDID_SELF || GetAncestor(hwnd, GA_ROOT) != hwnd)
        return;
    if (event == EVENT_OBJECT_LOCATIONCHANGE) {
        const HMONITOR now = IsZoomed(hwnd) ? MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST) : nullptr;
        if (g_zoomed.value(hwnd) == now)
            return;
        if (now)
            g_zoomed.insert(hwnd, now);
        else
            g_zoomed.remove(hwnd);
    } else if (event == EVENT_OBJECT_HIDE) {
        g_zoomed.remove(hwnd);
    }
    if (Docks *d = Docks::instance())
        d->scheduleMaximizedRefresh();
}

} // namespace

Docks::Docks(QObject *parent)
    : QObject(parent)
{
    s_instance = this;

    // Primeira execução da versão com docks: as fixadas do usuário viram a dock "main" (desligada).
    // Instalação nova (sem shell.json do usuário): nasce sem docks (liga na Config) e já
    // grava docks.enabled=false, para o shell.json criado depois por outra config (fixar,
    // bandeja...) não ser tratado como usuário antigo e migrado na próxima execução.
    if (Config *cfg = Config::instance()) {
        const bool exists = cfg->userShellExists();
        const QVariantMap m = dockcore::migrate(cfg->userShell(), exists);
        if (!m.isEmpty())
            cfg->setValue(QStringLiteral("shell"), QStringLiteral("docks"), m);
        else if (!exists)
            cfg->setValue(QStringLiteral("shell"), QStringLiteral("docks.enabled"), false);
    }
    // Debounce: o Windows solta rajadas de eventos ao mover/abrir janelas.
    m_maxTimer.setSingleShot(true);
    m_maxTimer.setInterval(120);
    connect(&m_maxTimer, &QTimer::timeout, this, &Docks::refreshMaximized);
    // Os hooks das maximizadas só existem com docks ligadas e alguma "maximized".
    connect(this, &Docks::changed, this, &Docks::updateHooks);
    // Painéis da borda num lugar coberto por uma dock entram nela: depois que os trechos
    // assentam (a dock cresce enquanto os apps chegam) e a cada mudança da config.
    m_conflictTimer.setSingleShot(true);
    m_conflictTimer.setInterval(300);
    connect(&m_conflictTimer, &QTimer::timeout, this, &Docks::resolveSpotConflicts);
    connect(this, &Docks::spansChanged, &m_conflictTimer, qOverload<>(&QTimer::start));

    reload();
    if (Config *cfg = Config::instance()) {
        connect(cfg, &Config::changed, this, &Docks::reload);
        connect(cfg, &Config::changed, this, [this] {
            if (!m_spans.isEmpty())
                m_conflictTimer.start();
        });
    }
}

Docks::~Docks()
{
    uninstallHooks();
    if (s_instance == this)
        s_instance = nullptr;
}

Docks *Docks::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

QVariantMap Docks::docksMap() const
{
    return {{"enabled", m_enabled}, {"windowsDock", m_windowsDock}, {"list", m_list}};
}

void Docks::reload()
{
    const QVariantMap raw = Config::instance()->shell().value("docks").toMap();
    const QVariantList list = dockcore::normalize(raw);
    // normalize dá ids novos a ids vazios/repetidos; grava uma vez para os ids ficarem estáveis.
    // Se a gravação falhar (disco), o guarda evita recursão: segue com a lista normalizada em memória.
    if (!m_persisting && idsOf(raw.value("list").toList()) != idsOf(list)) {
        m_persisting = true;
        Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.list"), list);
        m_persisting = false;
        return; // o setValue já recarregou (e chamou este método de novo) com a lista estável
    }
    const bool enabled = raw.value("enabled", true).toBool();
    const QString windowsDock = dockcore::windowsDockId(raw, list);
    if (m_loaded && enabled == m_enabled && list == m_list && windowsDock == m_windowsDock)
        return;
    m_loaded = true;
    m_enabled = enabled;
    m_list = list;
    m_windowsDock = windowsDock;
    emit changed();
    // Ligar/desligar e a ordem da lista mudam os lugares cobertos.
    emit spansChanged();
}

void Docks::writeList(const QVariantList &list)
{
    Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.list"), list);
}

QString Docks::add(const QVariantMap &init)
{
    QVariantMap dock = init;
    const QString id = dockcore::newId(idsOf(m_list));
    dock.insert("id", id);
    QVariantList list = m_list;
    list << dock;
    // normalize preenche o que faltou e troca o inválido pelo padrão
    writeList(dockcore::normalize({{"list", list}}));
    return id;
}

void Docks::remove(const QString &id)
{
    if (m_list.size() <= 1 || !idsOf(m_list).contains(id))
        return;
    QVariantList list;
    for (const QVariant &v : m_list)
        if (v.toMap().value("id").toString() != id)
            list << v;
    const bool wasWindows = id == m_windowsDock;
    const QString next = list.first().toMap().value("id").toString();
    // A nova dock das janelas volta a mostrar os apps (como no setWindowsDock).
    if (wasWindows) {
        QVariantMap first = list.first().toMap();
        if (!first.value("apps", true).toBool()) {
            first.insert("apps", true);
            list.first() = first;
        }
    }
    writeList(list);
    if (wasWindows)
        Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.windowsDock"), next);
    emit removed(id);
}

void Docks::set(const QString &id, const QString &key, const QVariant &value)
{
    if (!kSettable.contains(key))
        return;
    // A dock das janelas sempre mostra os apps (as janelas sem dono moram nela).
    if (key == u"apps" && id == m_windowsDock && !plain(value).toBool())
        return;
    QVariantList list = m_list;
    bool found = false;
    for (QVariant &v : list) {
        QVariantMap dock = v.toMap();
        if (dock.value("id").toString() != id)
            continue;
        dock.insert(key, plain(value));
        v = dock;
        found = true;
        break;
    }
    if (!found)
        return;
    const QVariantList normalized = dockcore::normalize({{"list", list}});
    if (normalized != m_list)
        writeList(normalized);
}

void Docks::setWindowsDock(const QString &id)
{
    if (!idsOf(m_list).contains(id) || id == m_windowsDock)
        return;
    // Uma dock só de widgets que vira a das janelas volta a mostrar os apps.
    QVariantList list = m_list;
    bool flipped = false;
    for (QVariant &v : list) {
        QVariantMap dock = v.toMap();
        if (dock.value("id").toString() == id && !dock.value("apps", true).toBool()) {
            dock.insert("apps", true);
            v = dock;
            flipped = true;
        }
    }
    if (flipped)
        writeList(list);
    Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.windowsDock"), id);
}

void Docks::setEnabled(bool on)
{
    if (on != m_enabled)
        Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.enabled"), on);
}

bool Docks::placeWidget(const QString &panel, const QString &dockId, int index)
{
    QVariantMap shell = Config::instance()->shell();
    shell.insert("docks", docksMap());
    const QVariantMap r = dockcore::placeWidget(shell, panel, dockId, index);
    if (r.isEmpty())
        return false;
    Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks"), r.value("docks"));
    Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("widgets.corners"), r.value("corners"));
    return true;
}

QString Docks::widgetDock(const QString &panel) const
{
    for (const QVariant &v : m_list) {
        const QVariantMap dock = v.toMap();
        if (dock.value("widgets").toStringList().contains(panel))
            return dock.value("id").toString();
    }
    return {};
}

QVariantMap Docks::corners() const
{
    const QVariantMap c = Config::instance()->shell().value("widgets").toMap().value("corners").toMap();
    return dockcore::effectiveCorners(c, m_list, m_enabled);
}

void Docks::setReserve(const QString &dock, const QString &screen, const QString &edge, qreal px)
{
    const int v = qMax(0, qRound(px));
    const auto it = m_reserves.constFind(dock);
    if (v == 0) {
        if (it == m_reserves.cend())
            return;
        m_reserves.erase(it);
    } else {
        if (it != m_reserves.cend() && it->screen == screen && it->edge == edge && it->px == v)
            return;
        m_reserves.insert(dock, {screen, edge, v});
    }
    emit reservesChanged();
}

int Docks::reserveFor(const QString &screen, const QString &edge) const
{
    return dockcore::maxReserve(m_reserves.values(), screen, edge);
}

void Docks::setSpan(const QString &dock, const QString &screen, const QString &edge,
                    qreal start, qreal end, qreal length)
{
    const auto it = m_spans.constFind(dock);
    if (screen.isEmpty() || length <= 0) {
        if (it == m_spans.cend())
            return;
        m_spans.erase(it);
    } else {
        // Px inteiros: meio px de diferença (animação, arredondamento) não refaz nada.
        // Cópia de uma dock "em todas as telas" ("<id>@<tela>"): o trecho é da dock.
        const dockcore::Span s{dock.section(u'@', 0, 0), screen, edge, double(qRound(start)), double(qRound(end)),
                               double(qRound(length))};
        if (it != m_spans.cend() && it->screen == s.screen && it->edge == s.edge && it->start == s.start
            && it->end == s.end && it->length == s.length)
            return;
        m_spans.insert(dock, s);
    }
    emit spansChanged();
}

QList<dockcore::Span> Docks::spans() const
{
    // Na ordem da lista (empate em dockAtSpot: a primeira dock); só com docks ligadas.
    QList<dockcore::Span> out;
    if (!m_enabled)
        return out;
    // As cópias de uma dock "em todas as telas" vêm como "<id>@<tela>".
    for (const QString &id : idsOf(m_list)) {
        for (auto it = m_spans.cbegin(); it != m_spans.cend(); ++it)
            if (it.key() == id || it.key().startsWith(id + u'@'))
                out << *it;
    }
    return out;
}

QStringList Docks::blockedSpots(const QString &screen) const
{
    return dockcore::blockedSpots(spans(), screen);
}

QString Docks::dockAtSpot(const QString &spot, const QString &screen) const
{
    return dockcore::dockAtSpot(spans(), spot, screen);
}

QVariantMap Docks::blocked() const
{
    QVariantMap out;
    const QList<dockcore::Span> all = spans();
    for (const dockcore::Span &s : all)
        if (!out.contains(s.screen))
            out.insert(s.screen, dockcore::blockedSpots(all, s.screen));
    return out;
}

void Docks::resolveSpotConflicts()
{
    const QList<dockcore::Span> all = spans();
    if (all.isEmpty())
        return;
    const QVariantMap shell = Config::instance()->shell();
    const QVariantMap screensCfg = shell.value("screens").toMap();
    const QVariantMap widgets = shell.value("widgets").toMap();
    const QVariantMap island = shell.value("island").toMap();
    dockcore::SpotContext ctx;
    ctx.extend = screensCfg.value("widgets").toString() == u"extend";
    ctx.islandPrimaryOnly = screensCfg.value("island").toString() == u"primary";
    if (QScreen *p = QGuiApplication::primaryScreen())
        ctx.primary = p->name();
    for (QScreen *s : QGuiApplication::screens())
        ctx.screens << s->name();
    ctx.panelScreens = widgets.value("screens").toMap();
    ctx.islandPosition = island.value("position", island.value("edge", "top")).toString();
    ctx.off = widgets.value("off").toStringList();

    QStringList stuck;
    const QList<dockcore::Move> moves = dockcore::spotConflicts(corners(), all, ctx, &stuck);
    // Só avisa quando muda (isto roda a cada mudança da config).
    if (stuck != m_stuck) {
        m_stuck = stuck;
        for (const QString &p : std::as_const(stuck))
            qInfo("docks: %s fica num lugar coberto por uma dock (não entra em dock)", qPrintable(p));
    }
    // Avisa só o que entrou de fato (placeWidget pode recusar).
    for (const dockcore::Move &m : moves) {
        if (placeWidget(m.panel, m.dock, -1))
            qInfo("docks: %s estava num lugar coberto pela dock %s: entrou nela", qPrintable(m.panel), qPrintable(m.dock));
    }
}

void Docks::scheduleMaximizedRefresh()
{
    // Sem reiniciar: numa rajada contínua o resultado sai a cada 120 ms em vez de nunca.
    if (!m_maxTimer.isActive())
        m_maxTimer.start();
}

void Docks::refreshMaximized()
{
    // Cada varredura também refaz o cache do hook com as maximizadas de agora: uma janela que já
    // estava maximizada quando os hooks entraram precisa estar nele, senão restaurá-la não agenda nada.
    struct Scan {
        QStringList names;
        QHash<HWND, HMONITOR> zoomed;
    } scan;
    EnumWindows([](HWND hwnd, LPARAM lp) -> BOOL {
        if (!IsZoomed(hwnd))
            return TRUE;
        auto *out = reinterpret_cast<Scan *>(lp);
        const HMONITOR mon = MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
        out->zoomed.insert(hwnd, mon);
        if (IsIconic(hwnd) || !appwin::isAppWindow(hwnd))
            return TRUE;
        const QString name = appwin::screenName(mon);
        if (!name.isEmpty() && !out->names.contains(name))
            out->names.append(name);
        return TRUE;
    }, reinterpret_cast<LPARAM>(&scan));
    if (!m_hooks.isEmpty())
        g_zoomed = scan.zoomed;
    QStringList &names = scan.names;
    names.sort();
    if (names == m_maximized)
        return;
    m_maximized = names;
    emit maximizedChanged();
}

void Docks::updateHooks()
{
    bool wanted = false;
    if (m_enabled)
        for (const QVariant &v : std::as_const(m_list))
            wanted = wanted || v.toMap().value("behavior").toString() == u"maximized";
    if (wanted && m_hooks.isEmpty()) {
        installHooks();
        refreshMaximized();
    } else if (!wanted && !m_hooks.isEmpty()) {
        uninstallHooks();
        m_maxTimer.stop();
        if (!m_maximized.isEmpty()) {
            m_maximized.clear();
            emit maximizedChanged();
        }
    }
}

void Docks::uninstallHooks()
{
    for (void *h : std::as_const(m_hooks))
        UnhookWinEvent(HWINEVENTHOOK(h));
    m_hooks.clear();
    g_zoomed.clear();
}

void Docks::registerWindow(QQuickWindow *window, bool on)
{
    m_windows.removeAll(nullptr);
    if (!window)
        return;
    if (on && !m_windows.contains(window))
        m_windows << window;
    else if (!on)
        m_windows.removeAll(window);
}

void Docks::raiseWindows()
{
    // Todas topmost: a última subida fica por cima. A ilha (Shell) acabou de subir e a moldura
    // dela pegaria o mouse na faixa da dock escondida; as docks voltam para cima dela e os
    // menus e popovers abertos das docks sobem de novo (windowsRaised).
    bool any = false;
    for (const QPointer<QQuickWindow> &w : std::as_const(m_windows)) {
        if (!w || !w->isVisible())
            continue;
        SetWindowPos(reinterpret_cast<HWND>(w->winId()), HWND_TOPMOST, 0, 0, 0, 0,
                     SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
        any = true;
    }
    if (any)
        emit windowsRaised();
}

void Docks::installHooks()
{
    struct Range { DWORD lo, hi; };
    const Range ranges[] = {
        {EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND},
        {EVENT_SYSTEM_MINIMIZESTART, EVENT_SYSTEM_MINIMIZEEND},
        {EVENT_OBJECT_SHOW, EVENT_OBJECT_HIDE},
        {EVENT_OBJECT_LOCATIONCHANGE, EVENT_OBJECT_LOCATIONCHANGE},
        {EVENT_OBJECT_CLOAKED, EVENT_OBJECT_UNCLOAKED},
    };
    for (const Range &r : ranges) {
        if (HWINEVENTHOOK h = SetWinEventHook(r.lo, r.hi, nullptr, onWinEvent, 0, 0,
                                              WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS))
            m_hooks << h;
    }
}
