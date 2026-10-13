#include "shell.h"
#include "config.h"

#include <QCoreApplication>
#include <QDebug>
#include <QGuiApplication>
#include <QJSEngine>
#include <QQuickWindow>
#include <QRegion>
#include <QScreen>
#include <QtMath>

namespace {

enum HotkeyId { ToggleIsland = 1, Panic = 2 };

constexpr wchar_t kHotkeyClass[] = L"TamashiHotkeys";

LRESULT CALLBACK hotkeyProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp)
{
    if (msg == WM_HOTKEY) {
        if (auto *self = reinterpret_cast<Shell *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA)))
            self->handleHotkey(static_cast<int>(wp));
        return 0;
    }
    return DefWindowProcW(hwnd, msg, wp, lp);
}

// "Ctrl+Alt+Shift+T" -> MOD_* e virtual key
bool parseHotkey(const QString &text, UINT &mods, UINT &vk)
{
    mods = MOD_NOREPEAT;
    vk = 0;
    for (QString part : text.split(u'+', Qt::SkipEmptyParts)) {
        part = part.trimmed().toLower();
        if (part == u"ctrl" || part == u"control") mods |= MOD_CONTROL;
        else if (part == u"alt") mods |= MOD_ALT;
        else if (part == u"shift") mods |= MOD_SHIFT;
        else if (part == u"win" || part == u"meta") mods |= MOD_WIN;
        else if (part == u"space") vk = VK_SPACE;
        else if (part.size() == 1 && part[0].isLetterOrNumber()) vk = part[0].toUpper().unicode();
        else if (part.size() > 1 && part[0] == u'f') {
            bool ok = false;
            const int n = part.mid(1).toInt(&ok);
            if (!ok || n < 1 || n > 24)
                return false;
            vk = VK_F1 + n - 1;
        } else {
            return false;
        }
    }
    return vk != 0;
}

} // namespace

Shell *Shell::s_instance = nullptr;

Shell::Shell(QObject *parent)
    : QObject(parent)
{
    s_instance = this;

    // Janela só de mensagens: WM_HOTKEY chega aqui mesmo durante loops
    // modais do Qt, o que não acontece com mensagens de thread.
    WNDCLASSW wc{};
    wc.lpfnWndProc = hotkeyProc;
    wc.hInstance = GetModuleHandleW(nullptr);
    wc.lpszClassName = kHotkeyClass;
    RegisterClassW(&wc);
    m_hotkeyWindow = CreateWindowExW(0, kHotkeyClass, L"", 0, 0, 0, 0, 0,
                                     HWND_MESSAGE, nullptr, wc.hInstance, nullptr);
    SetWindowLongPtrW(m_hotkeyWindow, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));

    connect(Config::instance(), &Config::changed, this, &Shell::applyConfig);
    registerHotkeys();
}

Shell::~Shell()
{
    restoreTaskbar();
    if (m_hotkeyWindow)
        DestroyWindow(m_hotkeyWindow);
    if (s_instance == this)
        s_instance = nullptr;
}

Shell *Shell::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

void Shell::attach(QQuickWindow *window)
{
    m_window = window;
    fitToScreen();
    window->show();

    const bool takeOver = Config::instance()->shell()
                              .value(QStringLiteral("taskbar")).toMap()
                              .value(QStringLiteral("takeOver"), true).toBool();
    if (takeOver)
        m_taskbar.takeOver(reinterpret_cast<HWND>(window->winId()), thicknessPx());
}

void Shell::fitToScreen()
{
    if (!m_window)
        return;
    QScreen *screen = QGuiApplication::primaryScreen();
    m_window->setScreen(screen);
    m_window->setGeometry(screen->geometry());

    disconnect(m_screenConn);
    m_screenConn = connect(screen, &QScreen::geometryChanged, this, [this] {
        fitToScreen();
        m_taskbar.setThickness(thicknessPx());
        m_taskbar.positionAppBars();
    });
}

void Shell::setInputRegion(qreal thickness, qreal radius, const QRectF &island)
{
    if (!m_window)
        return;

    const QRect outer(QPoint(0, 0), m_window->size());
    const int t = qCeil(thickness);
    const int r = qCeil(radius);
    const QRect inner = outer.adjusted(t, t, -t, -t);
    // O buraco evita os quadrados dos cantos internos, que o shader preenche
    // com a curva da moldura.
    const QRegion hole = QRegion(inner.adjusted(r, 0, -r, 0)) + QRegion(inner.adjusted(0, r, 0, -r));
    m_window->setMask(QRegion(outer) - hole + QRegion(island.toAlignedRect()));
}

void Shell::restoreTaskbar()
{
    m_taskbar.restore();
}

void Shell::quit()
{
    restoreTaskbar();
    QCoreApplication::quit();
}

void Shell::handleHotkey(int id)
{
    if (id == ToggleIsland)
        emit toggleIslandRequested();
    else if (id == Panic)
        quit();
}

void Shell::applyConfig()
{
    registerHotkeys();
    if (m_window)
        m_taskbar.setThickness(thicknessPx());
}

void Shell::registerHotkeys()
{
    UnregisterHotKey(m_hotkeyWindow, ToggleIsland);
    UnregisterHotKey(m_hotkeyWindow, Panic);

    const QVariantMap keys = Config::instance()->shell().value(QStringLiteral("hotkeys")).toMap();
    const std::pair<int, QString> wanted[] = {
        {ToggleIsland, keys.value(QStringLiteral("toggleIsland"), QStringLiteral("Ctrl+Alt+Space")).toString()},
        {Panic, keys.value(QStringLiteral("panic"), QStringLiteral("Ctrl+Alt+Shift+T")).toString()},
    };
    for (const auto &[id, text] : wanted) {
        UINT mods = 0, vk = 0;
        if (!parseHotkey(text, mods, vk))
            qWarning() << "shell: atalho inválido" << text;
        else if (!RegisterHotKey(m_hotkeyWindow, id, mods, vk)) {
            const DWORD err = GetLastError();
            qWarning() << "shell: RegisterHotKey falhou" << text << "erro" << err
                       << "mods" << Qt::hex << mods << "vk" << vk;
        }
    }
}

int Shell::thicknessPx() const
{
    const qreal dpr = m_window ? m_window->devicePixelRatio() : 1.0;
    return qRound(Config::instance()->token(QStringLiteral("frame.thickness")).toReal() * dpr);
}
