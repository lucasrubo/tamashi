#include "taskbar.h"

#include <QDebug>
#include <QSettings>
#include <QString>

#include <shellapi.h>

#include <functional>
#include <utility>

namespace {

constexpr UINT kAppBarCallback = WM_APP + 1;
constexpr wchar_t kBarClass[] = L"TamashiAppBar";
constexpr UINT kEdges[4] = {ABE_LEFT, ABE_TOP, ABE_RIGHT, ABE_BOTTOM};

QSettings settings()
{
    return QSettings(QSettings::NativeFormat, QSettings::UserScope,
                     QStringLiteral("Tamashi"), QStringLiteral("Tamashi"));
}

LRESULT CALLBACK barProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp)
{
    auto *self = reinterpret_cast<TaskbarController *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA));
    // Explorer reiniciou: as AppBars somem com ele e precisam ser registradas de novo.
    if (self && msg == self->taskbarCreatedMessage()) {
        QMetaObject::invokeMethod(self, &TaskbarController::reregister, Qt::QueuedConnection);
        return 0;
    }
    return DefWindowProcW(hwnd, msg, wp, lp);
}

void registerBarClass()
{
    static bool done = false;
    if (done)
        return;
    WNDCLASSW wc{};
    wc.lpfnWndProc = barProc;
    wc.hInstance = GetModuleHandleW(nullptr);
    wc.lpszClassName = kBarClass;
    RegisterClassW(&wc);
    done = true;
}

} // namespace

namespace taskbar {

namespace {
std::function<void(bool)> g_trayYield;
}

void setTrayYield(std::function<void(bool)> yield)
{
    g_trayYield = std::move(yield);
}

UINT_PTR appBar(DWORD message, APPBARDATA *data)
{
    // O host de bandeja tem a sua Shell_TrayWnd na frente, e AppBar
    // repassada por ele não vale para o Explorer: abre caminho durante a
    // chamada para o Windows entregar direto na barra do Explorer.
    if (g_trayYield)
        g_trayYield(true);
    const UINT_PTR result = SHAppBarMessage(message, data);
    if (g_trayYield)
        g_trayYield(false);
    return result;
}

HWND explorerTray()
{
    HWND h = nullptr;
    while ((h = FindWindowExW(nullptr, h, L"Shell_TrayWnd", nullptr))) {
        DWORD pid = 0;
        GetWindowThreadProcessId(h, &pid);
        if (pid != GetCurrentProcessId())
            return h;
    }
    return nullptr;
}

bool isAutoHide()
{
    APPBARDATA abd{sizeof(abd)};
    return (taskbar::appBar(ABM_GETSTATE, &abd) & ABS_AUTOHIDE) != 0;
}

void setAutoHide(bool on)
{
    APPBARDATA abd{sizeof(abd)};
    abd.hWnd = explorerTray();
    abd.lParam = on ? ABS_AUTOHIDE : ABS_ALWAYSONTOP;
    taskbar::appBar(ABM_SETSTATE, &abd);
}

void setVisible(bool visible)
{
    const int cmd = visible ? SW_SHOWNOACTIVATE : SW_HIDE;
    auto apply = [&](HWND h) {
        if (h && (IsWindowVisible(h) != FALSE) != visible)
            ShowWindow(h, cmd);
    };
    apply(explorerTray());
    HWND secondary = nullptr;
    while ((secondary = FindWindowExW(nullptr, secondary, L"Shell_SecondaryTrayWnd", nullptr)))
        apply(secondary);
}

void removeAppBars(const std::vector<HWND> &bars)
{
    // ABM_REMOVE só compara o valor do HWND, então funciona mesmo depois que
    // a janela morreu junto com o processo.
    for (HWND h : bars) {
        APPBARDATA abd{sizeof(abd)};
        abd.hWnd = h;
        taskbar::appBar(ABM_REMOVE, &abd);
    }
}

void rememberOriginalAutoHide(bool on)
{
    settings().setValue(QStringLiteral("taskbar/originalAutoHide"), on);
}

bool savedOriginalAutoHide(bool *found)
{
    const QVariant v = settings().value(QStringLiteral("taskbar/originalAutoHide"));
    *found = v.isValid();
    return v.toBool();
}

void forgetOriginalAutoHide()
{
    settings().remove(QStringLiteral("taskbar/originalAutoHide"));
    settings().remove(QStringLiteral("taskbar/appBars"));
}

void restoreFromSettings()
{
    bool found = false;
    const bool orig = savedOriginalAutoHide(&found);
    if (!found)
        return;
    std::vector<HWND> bars;
    for (const QVariant &v : settings().value(QStringLiteral("taskbar/appBars")).toList())
        bars.push_back(reinterpret_cast<HWND>(v.value<quintptr>()));
    // ABM_REMOVE só compara o valor do HWND: funciona com a janela já morta.
    removeAppBars(bars);
    setAutoHide(orig);
    setVisible(true);
    forgetOriginalAutoHide();
}

} // namespace taskbar

TaskbarController::TaskbarController(QObject *parent)
    : QObject(parent)
    , m_taskbarCreatedMsg(RegisterWindowMessageW(L"TaskbarCreated"))
{
    // O Explorer às vezes mostra a barra de novo (hover, atualização, Win+T).
    // Nos primeiros 20 s (logon, Explorer ainda subindo) verifica bem mais
    // vezes, para a barra sumir antes de chegar a piscar.
    m_reapply.setInterval(500);
    QTimer::singleShot(20000, this, [this] { m_reapply.setInterval(3000); });
    connect(&m_reapply, &QTimer::timeout, this, [this] {
        if (m_paused)
            return;
        taskbar::setVisible(false);
        ensureWorkArea();
    });
}

TaskbarController::~TaskbarController()
{
    restore();
}

void TaskbarController::takeOver(const std::vector<Target> &targets)
{
    m_excessRebuilt = false;
    if (m_active) {
        // Monitor entrou ou saiu: refaz as AppBars; só espessura: reposiciona.
        bool sameMonitors = targets.size() == m_targets.size();
        for (size_t i = 0; sameMonitors && i < targets.size(); ++i)
            sameMonitors = MonitorFromWindow(targets[i].monitorOf, MONITOR_DEFAULTTONEAREST)
                           == MonitorFromWindow(m_targets[i].monitorOf, MONITOR_DEFAULTTONEAREST);
        m_targets = targets;
        if (m_paused) {
            // Monitores indo e vindo com a tela bloqueada: só na volta.
            m_pendingRebuild = m_pendingRebuild || !sameMonitors;
            return;
        }
        if (!sameMonitors) {
            destroyAppBars();
            createAppBars();
        }
        positionAppBars();
        return;
    }
    m_targets = targets;

    // Se a execução anterior caiu sem restaurar, o "atual" já é o nosso
    // autohide; o original verdadeiro está salvo.
    bool found = false;
    const bool saved = taskbar::savedOriginalAutoHide(&found);
    m_origAutoHide = found ? saved : taskbar::isAutoHide();
    taskbar::rememberOriginalAutoHide(m_origAutoHide);

    taskbar::setAutoHide(true);
    taskbar::setVisible(false);
    createAppBars();
    positionAppBars();

    m_reapply.start();
    m_active = true;
}

void TaskbarController::setPaused(bool paused)
{
    if (m_paused == paused)
        return;
    m_paused = paused;
    if (!paused && m_active) {
        if (std::exchange(m_pendingRebuild, false)) {
            destroyAppBars();
            createAppBars();
        }
        // Bloqueada, o Windows refaz os monitores e recalcula a área de
        // trabalho por conta própria, às vezes com as nossas AppBars num
        // monitor provisório: o que o Explorer guardou delas não é mais o
        // último SETPOS. Reposiciona todas, mesmo sem nada mudar do nosso lado.
        m_placed.clear();
        m_excessRebuilt = false;
        positionAppBars();
        ensureWorkArea();
    }
}

void TaskbarController::restore()
{
    if (!m_active)
        return;
    m_reapply.stop();
    destroyAppBars();
    taskbar::setAutoHide(m_origAutoHide);
    taskbar::setVisible(true);
    taskbar::forgetOriginalAutoHide();
    m_active = false;
}

void TaskbarController::createAppBars()
{
    registerBarClass();
    m_explorerTray = taskbar::explorerTray();
    // Quatro AppBars (uma por borda) para cada monitor com moldura.
    for (size_t i = 0; i < 4 * m_targets.size(); ++i) {
        HWND h = CreateWindowExW(WS_EX_TOOLWINDOW, kBarClass, L"", WS_POPUP,
                                 0, 0, 0, 0, nullptr, nullptr, GetModuleHandleW(nullptr), nullptr);
        SetWindowLongPtrW(h, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));
        APPBARDATA abd{sizeof(abd)};
        abd.hWnd = h;
        abd.uCallbackMessage = kAppBarCallback;
        if (!taskbar::appBar(ABM_NEW, &abd))
            qWarning() << "taskbar: ABM_NEW falhou na borda" << i;
        m_bars.push_back(h);
    }
    QVariantList ids;
    for (HWND h : m_bars)
        ids << QVariant::fromValue(reinterpret_cast<quintptr>(h));
    settings().setValue(QStringLiteral("taskbar/appBars"), ids);
}

void TaskbarController::destroyAppBars()
{
    taskbar::removeAppBars(m_bars);
    for (HWND h : m_bars)
        DestroyWindow(h);
    m_bars.clear();
    m_placed.clear();
}

void TaskbarController::reregister()
{
    if (!m_active)
        return;
    // O host de bandeja também dispara TaskbarCreated (para os apps
    // reenviarem os ícones). Só refaz as AppBars se o Explorer de fato
    // reiniciou, isto é, se a barra dele é outra janela.
    const HWND tray = taskbar::explorerTray();
    if (tray && tray == m_explorerTray)
        return;
    destroyAppBars();
    createAppBars();
    positionAppBars();
    taskbar::setVisible(false);
}

// O Explorer, ao reiniciar, às vezes recalcula a área de trabalho depois
// de as AppBars já terem sido registradas de novo (ou antes de estar pronto
// para elas): a reserva da moldura sumia e janelas maximizadas ficavam por
// baixo dela. Sem reserva nenhuma no monitor, registra tudo outra vez.
// O contrário também: depois de bloquear e desbloquear a tela sobrava uma
// faixa vazia (~180 px) embaixo das janelas maximizadas; reserva a mais
// numa borda também refaz.
void TaskbarController::ensureWorkArea()
{
    if (!m_active || m_paused)
        return;
    // A barra do Explorer, escondida mas ainda reservando a faixa dela (o
    // autohide às vezes é ignorado): a nossa AppBar fica do lado de dentro.
    APPBARDATA tray{sizeof(tray)};
    const bool hasTray = taskbar::appBar(ABM_GETTASKBARPOS, &tray) != 0;
    bool lost = false, excess = false;
    for (const Target &t : m_targets) {
        if (t.edges[0] + t.edges[1] + t.edges[2] + t.edges[3] <= 0)
            continue;
        const HMONITOR mon = MonitorFromWindow(t.monitorOf, MONITOR_DEFAULTTONEAREST);
        MONITORINFO mi{sizeof(mi)};
        GetMonitorInfoW(mon, &mi);
        // As AppBars reservam a espessura de cada borda com moldura: uma borda
        // mais perto que isso do monitor perdeu a reserva (o Explorer
        // recalcula a área só com a barra dele, e aí ela nem é igual ao monitor).
        const RECT &w = mi.rcWork, &m = mi.rcMonitor;
        lost = lost || w.left < m.left + t.edges[0] || w.top < m.top + t.edges[1]
                    || w.right > m.right - t.edges[2] || w.bottom > m.bottom - t.edges[3];
        // Máximo esperado em cada borda: a moldura, mais a barra do Explorer
        // se ela está naquela borda deste monitor.
        int most[4] = {t.edges[0], t.edges[1], t.edges[2], t.edges[3]};
        if (hasTray && MonitorFromRect(&tray.rc, MONITOR_DEFAULTTONULL) == mon) {
            for (int i = 0; i < 4; ++i) {
                if (kEdges[i] == tray.uEdge)
                    most[i] += (i % 2 ? tray.rc.bottom - tray.rc.top : tray.rc.right - tray.rc.left);
            }
        }
        const bool over = w.left > m.left + most[0] || w.top > m.top + most[1]
                          || w.right < m.right - most[2] || w.bottom < m.bottom - most[3];
        if (over && !m_excessRebuilt)
            qWarning() << "taskbar: reserva a mais na área de trabalho: monitor"
                       << m.left << m.top << m.right << m.bottom << "área" << w.left << w.top << w.right << w.bottom;
        excess = excess || over;
    }
    // Reserva a mais que não sai refazendo as AppBars é de outro app (uma
    // AppBar dele): tenta uma vez só, senão as janelas maximizadas dançavam
    // a cada conferida. Volta a tentar quando o Shell reaplica a reserva
    // (desbloqueio, monitor mudou).
    if (excess && m_excessRebuilt)
        excess = false;
    if (!lost && !excess)
        return;
    if (excess)
        m_excessRebuilt = true;
    else
        qWarning() << "taskbar: a área de trabalho perdeu a reserva da moldura; refazendo as AppBars";
    m_explorerTray = nullptr;
    destroyAppBars();
    createAppBars();
    positionAppBars();
}

void TaskbarController::positionAppBars()
{
    if (m_bars.size() != 4 * m_targets.size())
        return;
    m_placed.resize(m_bars.size(), Placed{{0, 0, 0, 0}, -1});

    // m_bars: quatro por monitor, na ordem de kEdges.
    for (size_t k = 0; k < m_bars.size(); ++k) {
        const Target &target = m_targets[k / 4];
        const UINT edge = kEdges[k % 4];
        MONITORINFO mi{sizeof(mi)};
        GetMonitorInfoW(MonitorFromWindow(target.monitorOf, MONITOR_DEFAULTTONEAREST), &mi);
        const RECT m = mi.rcMonitor;
        // Borda sem moldura: a AppBar fica com espessura 0 (não reserva nada).
        const int t = target.edges[k % 4];
        // Nada mudou desde o último SETPOS: não mexe (o Explorer
        // recalcularia a área e as janelas maximizadas dançavam).
        if (m_placed[k].thickness == t && EqualRect(&m_placed[k].monitor, &m))
            continue;
        m_placed[k] = {m, t};

        APPBARDATA abd{sizeof(abd)};
        abd.hWnd = m_bars[k];
        abd.uEdge = edge;
        abd.rc = m;
        switch (edge) {
        case ABE_LEFT:   abd.rc.right = m.left + t; break;
        case ABE_TOP:    abd.rc.bottom = m.top + t; break;
        case ABE_RIGHT:  abd.rc.left = m.right - t; break;
        case ABE_BOTTOM: abd.rc.top = m.bottom - t; break;
        }
        // QUERYPOS ajusta o retângulo para não colidir com outras AppBars;
        // depois reimpomos a espessura a partir da borda ajustada.
        taskbar::appBar(ABM_QUERYPOS, &abd);
        switch (edge) {
        case ABE_LEFT:   abd.rc.right = abd.rc.left + t; break;
        case ABE_TOP:    abd.rc.bottom = abd.rc.top + t; break;
        case ABE_RIGHT:  abd.rc.left = abd.rc.right - t; break;
        case ABE_BOTTOM: abd.rc.top = abd.rc.bottom - t; break;
        }
        taskbar::appBar(ABM_SETPOS, &abd);
        MoveWindow(m_bars[k], abd.rc.left, abd.rc.top,
                   abd.rc.right - abd.rc.left, abd.rc.bottom - abd.rc.top, FALSE);
    }
}


