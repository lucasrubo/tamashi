#include "taskbar.h"

#include <QDebug>
#include <QSettings>
#include <QString>

#include <shellapi.h>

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

bool isAutoHide()
{
    APPBARDATA abd{sizeof(abd)};
    return (SHAppBarMessage(ABM_GETSTATE, &abd) & ABS_AUTOHIDE) != 0;
}

void setAutoHide(bool on)
{
    APPBARDATA abd{sizeof(abd)};
    abd.hWnd = FindWindowW(L"Shell_TrayWnd", nullptr);
    abd.lParam = on ? ABS_AUTOHIDE : ABS_ALWAYSONTOP;
    SHAppBarMessage(ABM_SETSTATE, &abd);
}

void setVisible(bool visible)
{
    const int cmd = visible ? SW_SHOWNOACTIVATE : SW_HIDE;
    auto apply = [&](HWND h) {
        if (h && (IsWindowVisible(h) != FALSE) != visible)
            ShowWindow(h, cmd);
    };
    apply(FindWindowW(L"Shell_TrayWnd", nullptr));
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
        SHAppBarMessage(ABM_REMOVE, &abd);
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
    connect(&m_reapply, &QTimer::timeout, this, [] { taskbar::setVisible(false); });
}

TaskbarController::~TaskbarController()
{
    restore();
}

void TaskbarController::takeOver(HWND monitorOf, int thickness)
{
    m_monitorSource = monitorOf;
    if (m_active) {
        setThickness(thickness);
        return;
    }
    m_thickness = thickness;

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

void TaskbarController::setThickness(int thickness)
{
    if (thickness == m_thickness)
        return;
    m_thickness = thickness;
    if (m_active)
        positionAppBars();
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
    for (int i = 0; i < 4; ++i) {
        HWND h = CreateWindowExW(WS_EX_TOOLWINDOW, kBarClass, L"", WS_POPUP,
                                 0, 0, 0, 0, nullptr, nullptr, GetModuleHandleW(nullptr), nullptr);
        SetWindowLongPtrW(h, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));
        APPBARDATA abd{sizeof(abd)};
        abd.hWnd = h;
        abd.uCallbackMessage = kAppBarCallback;
        if (!SHAppBarMessage(ABM_NEW, &abd))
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
}

void TaskbarController::reregister()
{
    if (!m_active)
        return;
    destroyAppBars();
    createAppBars();
    positionAppBars();
    taskbar::setVisible(false);
}

void TaskbarController::positionAppBars()
{
    if (m_bars.size() != 4)
        return;

    MONITORINFO mi{sizeof(mi)};
    GetMonitorInfoW(MonitorFromWindow(m_monitorSource, MONITOR_DEFAULTTOPRIMARY), &mi);
    const RECT m = mi.rcMonitor;
    const int t = m_thickness;

    for (int i = 0; i < 4; ++i) {
        APPBARDATA abd{sizeof(abd)};
        abd.hWnd = m_bars[i];
        abd.uEdge = kEdges[i];
        abd.rc = m;
        switch (kEdges[i]) {
        case ABE_LEFT:   abd.rc.right = m.left + t; break;
        case ABE_TOP:    abd.rc.bottom = m.top + t; break;
        case ABE_RIGHT:  abd.rc.left = m.right - t; break;
        case ABE_BOTTOM: abd.rc.top = m.bottom - t; break;
        }
        // QUERYPOS ajusta o retângulo para não colidir com outras AppBars;
        // depois reimpomos a espessura a partir da borda ajustada.
        SHAppBarMessage(ABM_QUERYPOS, &abd);
        switch (kEdges[i]) {
        case ABE_LEFT:   abd.rc.right = abd.rc.left + t; break;
        case ABE_TOP:    abd.rc.bottom = abd.rc.top + t; break;
        case ABE_RIGHT:  abd.rc.left = abd.rc.right - t; break;
        case ABE_BOTTOM: abd.rc.top = abd.rc.bottom - t; break;
        }
        SHAppBarMessage(ABM_SETPOS, &abd);
        MoveWindow(m_bars[i], abd.rc.left, abd.rc.top,
                   abd.rc.right - abd.rc.left, abd.rc.bottom - abd.rc.top, FALSE);
    }
}


