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
#include <dwmapi.h>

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
    for (const Backdrop &b : std::as_const(m_backdrops))
        DestroyWindow(HWND(b.hwnd));
    m_backdrops.clear();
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
    // Por último: os popovers sobem no windowsRaised.
    restackBackdrops();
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

// Janela do fundo de vidro: popup sem moldura, topmost, que não pega foco nem mouse (a janela
// da dock fica por cima dela, no mesmo lugar). O preto do GDI vira transparente sob o acento.
LRESULT CALLBACK backdropProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp)
{
    switch (msg) {
    case WM_NCHITTEST:
        return HTTRANSPARENT;
    case WM_MOUSEACTIVATE:
        return MA_NOACTIVATE;
    default:
        return DefWindowProcW(hwnd, msg, wp, lp);
    }
}

HWND createBackdrop()
{
    static const wchar_t *kClass = L"TamashiDockGlass";
    static bool registered = false;
    const HINSTANCE inst = GetModuleHandleW(nullptr);
    if (!registered) {
        WNDCLASSW wc{};
        wc.lpfnWndProc = backdropProc;
        wc.hInstance = inst;
        wc.lpszClassName = kClass;
        wc.hbrBackground = HBRUSH(GetStockObject(BLACK_BRUSH));
        wc.hCursor = LoadCursorW(nullptr, IDC_ARROW);
        registered = RegisterClassW(&wc) != 0;
    }
    const HWND hwnd = CreateWindowExW(WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE | WS_EX_TOPMOST | WS_EX_TRANSPARENT,
                                      kClass, L"Tamashi Dock Glass", WS_POPUP, 0, 0, 1, 1, nullptr, nullptr,
                                      inst, nullptr);
    if (!hwnd)
        return nullptr;
    // Sem o canto arredondado do Windows 11 (a região manda) e sem animação de mostrar/esconder.
    const DWORD noRound = 1; // DWMWCP_DONOTROUND
    DwmSetWindowAttribute(hwnd, 33 /* DWMWA_WINDOW_CORNER_PREFERENCE */, &noRound, sizeof(noRound));
    const BOOL noTransitions = TRUE;
    DwmSetWindowAttribute(hwnd, DWMWA_TRANSITIONS_FORCEDISABLED, &noTransitions, sizeof(noTransitions));
    return hwnd;
}

bool setAccent(HWND hwnd, bool on)
{
    static const auto fn = reinterpret_cast<SetCompositionFn>(
        reinterpret_cast<void *>(GetProcAddress(GetModuleHandleW(L"user32.dll"), "SetWindowCompositionAttribute")));
    if (!fn)
        return false;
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

// Região (px físicos, origem no fundo) do retângulo w×h com os cantos marcados redondos.
HRGN roundedRegion(int w, int h, int r, int corners)
{
    r = qMax(0, qMin(r, qMin(w, h) / 2));
    if (r <= 0)
        return CreateRectRgn(0, 0, w, h);
    // RoundRectRgn deixa de fora a última coluna/linha: +1.
    HRGN rgn = CreateRoundRectRgn(0, 0, w + 1, h + 1, 2 * r, 2 * r);
    const auto square = [&](int bit, int x, int y) {
        if (corners & bit)
            return;
        HRGN sq = CreateRectRgn(x, y, x + r, y + r);
        CombineRgn(rgn, rgn, sq, RGN_OR);
        DeleteObject(sq);
    };
    square(1, 0, 0);
    square(2, w - r, 0);
    square(4, 0, h - r);
    square(8, w - r, h - r);
    return rgn;
}

} // namespace

bool Docks::setGlass(QQuickWindow *window, bool on, const QRectF &rect, qreal radius, int corners)
{
    if (!window)
        return false;
    auto it = m_backdrops.find(window);
    if (!on) {
        if (it != m_backdrops.end() && it->on) {
            ShowWindow(HWND(it->hwnd), SW_HIDE);
            it->on = false;
        }
        return false;
    }
    if (it == m_backdrops.end()) {
        const HWND hwnd = createBackdrop();
        if (!hwnd)
            return false;
        it = m_backdrops.insert(window, Backdrop{hwnd, false});
        // Janela fechada ou destruída: o fundo vai junto.
        connect(window, &QWindow::visibleChanged, this, [this, window](bool visible) {
            if (!visible)
                setGlass(window, false);
        });
        connect(window, &QObject::destroyed, this, [this, window] {
            const Backdrop b = m_backdrops.take(window);
            if (b.hwnd)
                DestroyWindow(HWND(b.hwnd));
        });
    }
    const HWND self = reinterpret_cast<HWND>(window->winId());
    const HWND hwnd = HWND(it->hwnd);
    RECT wr;
    if (!window->isVisible() || rect.isEmpty() || !GetWindowRect(self, &wr)) {
        setGlass(window, false);
        return false;
    }
    if (!setAccent(hwnd, true)) {
        setGlass(window, false);
        return false;
    }
    // Px físicos a partir do canto da janela de verdade (vale com telas de escalas diferentes).
    const qreal dpr = window->devicePixelRatio();
    const int x = wr.left + qRound(rect.x() * dpr), y = wr.top + qRound(rect.y() * dpr);
    const int w = qMax(1, qRound(rect.width() * dpr)), h = qMax(1, qRound(rect.height() * dpr));
    SetWindowPos(hwnd, self, x, y, w, h, SWP_NOACTIVATE | SWP_SHOWWINDOW);
    // SetWindowRgn fica com a região.
    if (!SetWindowRgn(hwnd, roundedRegion(w, h, qRound(radius * dpr), corners), TRUE))
        return false;
    it->on = true;
    return true;
}

void Docks::restackBackdrops()
{
    for (auto it = m_backdrops.cbegin(); it != m_backdrops.cend(); ++it) {
        if (!it->on)
            continue;
        SetWindowPos(HWND(it->hwnd), reinterpret_cast<HWND>(it.key()->winId()), 0, 0, 0, 0,
                     SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    }
}
