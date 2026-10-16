#include "borders.h"

#include <QColor>
#include <QDebug>
#include <QSettings>

#include <dwmapi.h>

#ifndef DWMWA_COLOR_DEFAULT
#define DWMWA_COLOR_DEFAULT 0xFFFFFFFF
#define DWMWA_COLOR_NONE 0xFFFFFFFE
#endif

namespace {

constexpr DWORD kBorderColor = 34; // DWMWA_BORDER_COLOR (Windows 11 22000+)

QSettings settings()
{
    return QSettings(QSettings::NativeFormat, QSettings::UserScope,
                     QStringLiteral("Tamashi"), QStringLiteral("Tamashi"));
}

void setBorder(HWND hwnd, DWORD color)
{
    DwmSetWindowAttribute(hwnd, kBorderColor, &color, sizeof(color));
}

bool isTopLevelAppWindow(HWND hwnd)
{
    if (!IsWindow(hwnd) || GetAncestor(hwnd, GA_ROOT) != hwnd)
        return false;
    DWORD pid = 0;
    GetWindowThreadProcessId(hwnd, &pid);
    return pid != GetCurrentProcessId();
}

BOOL CALLBACK resetEach(HWND hwnd, LPARAM)
{
    if (isTopLevelAppWindow(hwnd))
        setBorder(hwnd, DWMWA_COLOR_DEFAULT);
    return TRUE;
}

} // namespace

WindowBorders *WindowBorders::s_self = nullptr;

WindowBorders::WindowBorders(QObject *parent)
    : QObject(parent)
    , m_color(DWMWA_COLOR_DEFAULT)
{
    s_self = this;
}

WindowBorders::~WindowBorders()
{
    restore();
    if (s_self == this)
        s_self = nullptr;
}

void WindowBorders::setMode(const QString &mode)
{
    DWORD color = DWMWA_COLOR_DEFAULT;
    if (mode == u"none") {
        color = DWMWA_COLOR_NONE;
    } else if (mode.startsWith(u'#')) {
        const QColor c = QColor::fromString(mode);
        if (c.isValid())
            color = RGB(c.red(), c.green(), c.blue());
        else
            qWarning() << "borders: cor inválida" << mode;
    } else if (mode != u"default") {
        qWarning() << "borders: modo desconhecido" << mode;
    }

    if (color == m_color)
        return;
    if (color == DWMWA_COLOR_DEFAULT) {
        restore();
        return;
    }

    m_color = color;
    // Marca antes de mexer: se cair no meio, o watchdog sabe que precisa desfazer.
    settings().setValue(QStringLiteral("borders/touched"), true);
    applyAll();
    if (!m_hook) {
        // Fora de contexto: o callback chega pelo loop de mensagens desta thread.
        m_hook = SetWinEventHook(EVENT_OBJECT_SHOW, EVENT_OBJECT_SHOW, nullptr, onWinEvent, 0, 0,
                                 WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS);
    }
}

void WindowBorders::restore()
{
    unhook();
    for (HWND hwnd : m_touched) {
        if (IsWindow(hwnd))
            setBorder(hwnd, DWMWA_COLOR_DEFAULT);
    }
    m_touched.clear();
    if (m_color != DWMWA_COLOR_DEFAULT)
        settings().remove(QStringLiteral("borders/touched"));
    m_color = DWMWA_COLOR_DEFAULT;
}

void WindowBorders::restoreFromSettings()
{
    if (!settings().value(QStringLiteral("borders/touched")).toBool())
        return;
    // Sem a lista do processo que caiu, volta o padrão em todas as janelas.
    EnumWindows(resetEach, 0);
    settings().remove(QStringLiteral("borders/touched"));
}

void WindowBorders::apply(HWND hwnd)
{
    if (!isTopLevelAppWindow(hwnd))
        return;
    // Janelas de administrador recusam (UIPI); a borda delas fica como está.
    setBorder(hwnd, m_color);
    m_touched.insert(hwnd);
}

void WindowBorders::applyAll()
{
    EnumWindows([](HWND hwnd, LPARAM self) -> BOOL {
        reinterpret_cast<WindowBorders *>(self)->apply(hwnd);
        return TRUE;
    }, reinterpret_cast<LPARAM>(this));
}

void WindowBorders::unhook()
{
    if (m_hook) {
        UnhookWinEvent(m_hook);
        m_hook = nullptr;
    }
}

void CALLBACK WindowBorders::onWinEvent(HWINEVENTHOOK, DWORD, HWND hwnd, LONG idObject,
                                        LONG idChild, DWORD, DWORD)
{
    if (s_self && hwnd && idObject == OBJID_WINDOW && idChild == CHILDID_SELF)
        s_self->apply(hwnd);
}
