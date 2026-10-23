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
#include <QRegion>
#include <QScreen>

#include <windows.h>

Docks *Docks::s_instance = nullptr;

namespace {

// Campos que o QML pode trocar com set().
const QStringList kSettable{"edge", "offset", "attach", "behavior", "style", "shape",
                            "iconSize", "group", "name", "screen", "pinned"};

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
    // Instalação nova (sem shell.json do usuário): grava docks.enabled=true já, senão o
    // shell.json criado depois por outra config (fixar, bandeja...) sem `docks` faria a
    // próxima execução tratar como usuário antigo e desligar as docks.
    if (Config *cfg = Config::instance()) {
        const bool exists = cfg->userShellExists();
        const QVariantMap m = dockcore::migrate(cfg->userShell(), exists);
        if (!m.isEmpty())
            cfg->setValue(QStringLiteral("shell"), QStringLiteral("docks"), m);
        else if (!exists)
            cfg->setValue(QStringLiteral("shell"), QStringLiteral("docks.enabled"), true);
    }
    // Debounce: o Windows solta rajadas de eventos ao mover/abrir janelas.
    m_maxTimer.setSingleShot(true);
    m_maxTimer.setInterval(120);
    connect(&m_maxTimer, &QTimer::timeout, this, &Docks::refreshMaximized);
    // Os hooks das maximizadas só existem com docks ligadas e alguma "maximized".
    connect(this, &Docks::changed, this, &Docks::updateHooks);

    reload();
    if (Config *cfg = Config::instance())
        connect(cfg, &Config::changed, this, &Docks::reload);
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
    writeList(list);
    if (wasWindows)
        Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.windowsDock"), next);
    emit removed(id);
}

void Docks::set(const QString &id, const QString &key, const QVariant &value)
{
    if (!kSettable.contains(key))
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
    if (idsOf(m_list).contains(id) && id != m_windowsDock)
        Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.windowsDock"), id);
}

void Docks::setEnabled(bool on)
{
    if (on != m_enabled)
        Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks.enabled"), on);
}

void Docks::placeWidget(const QString &panel, const QString &dockId, int index)
{
    QVariantMap shell = Config::instance()->shell();
    shell.insert("docks", docksMap());
    const QVariantMap r = dockcore::placeWidget(shell, panel, dockId, index);
    if (r.isEmpty())
        return;
    Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("docks"), r.value("docks"));
    Config::instance()->setValue(QStringLiteral("shell"), QStringLiteral("widgets.corners"), r.value("corners"));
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

namespace {

// API não documentada do user32 (a mesma que a barra do Windows usa para o acrílico).
struct AccentPolicy
{
    int state;
    int flags;
    DWORD gradient; // AABBGGRR
    int animation;
};
struct CompositionData
{
    int attribute; // WCA_ACCENT_POLICY = 19
    void *data;
    SIZE_T size;
};
using SetCompositionFn = BOOL(WINAPI *)(HWND, CompositionData *);

} // namespace

bool Docks::setGlass(QQuickWindow *window, bool on)
{
    if (!window)
        return false;
    static const auto fn = reinterpret_cast<SetCompositionFn>(
        reinterpret_cast<void *>(GetProcAddress(GetModuleHandleW(L"user32.dll"), "SetWindowCompositionAttribute")));
    if (!fn)
        return false;
    const HWND hwnd = reinterpret_cast<HWND>(window->winId());
    // 4 = ACCENT_ENABLE_ACRYLICBLURBEHIND; 0 = desligado.
    AccentPolicy accent{on ? 4 : 0, 0, on ? DWORD(0x99202020) : 0, 0};
    CompositionData data{19, &accent, sizeof(accent)};
    const bool ok = fn(hwnd, &data) != FALSE;
    if (on && !ok) {
        AccentPolicy off{0, 0, 0, 0};
        CompositionData reset{19, &off, sizeof(off)};
        fn(hwnd, &reset);
    }
    return on && ok;
}

void Docks::setGlassRegion(QQuickWindow *window, const QRectF &rect, qreal radius, int corners)
{
    if (!window)
        return;
    const QRect r = rect.toAlignedRect();
    const int d = qMax(0, qMin(int(radius * 2), qMin(r.width(), r.height())));
    if (d <= 1) {
        window->setMask(QRegion(r));
        return;
    }
    const int k = d / 2;
    // Cruz do meio e, em cada canto, um quarto de elipse (redondo) ou o quadrado (reto).
    QRegion region = QRegion(r.adjusted(k, 0, -k, 0)) + QRegion(r.adjusted(0, k, 0, -k));
    const auto corner = [&](int bit, int x, int y) {
        region += (corners & bit) ? QRegion(x, y, d, d, QRegion::Ellipse)
                                  : QRegion(x + (x == r.left() ? 0 : k), y + (y == r.top() ? 0 : k), k, k);
    };
    corner(1, r.left(), r.top());
    corner(2, r.right() + 1 - d, r.top());
    corner(4, r.left(), r.bottom() + 1 - d);
    corner(8, r.right() + 1 - d, r.bottom() + 1 - d);
    window->setMask(region);
}
