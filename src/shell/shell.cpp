#include "shell.h"
#include "shell/launch.h"
#include "autostart.h"
#include "pins.h"
#include "account/account.h"
#include "config/config.h"
#include "config/presets.h"
#include "windows/windowlist.h"
#include "windows/docks.h"
#include "windows/appwindows.h"

#include <QCoreApplication>
#include <QDebug>
#include <QGuiApplication>
#include <QJSEngine>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QRegion>
#include <QProcess>
#include <QScreen>
#include <qscreen_platform.h>
#include <QDir>
#include <QPointer>
#include <QTimer>
#include <QtMath>

#include <atomic>

#include <shellapi.h>
#include <objbase.h>
#include <wtsapi32.h>
#include <future>
#include <utility>

namespace {

enum HotkeyId { ToggleIsland = 1, Panic = 2 };

// Thread do hook do teclado e o pedido para ela esquecer as teclas seguradas
// (a tela bloqueou: o soltar do Win foi para a tela de bloqueio).
std::atomic<DWORD> g_hookThreadId{0};
constexpr UINT kResetKeys = WM_APP + 3;

constexpr wchar_t kHotkeyClass[] = L"TamashiHotkeys";
constexpr wchar_t kShellHookClass[] = L"TamashiShellHook";
// GUID_CONSOLE_DISPLAY_STATE (monitor ligado/desligado), aqui para não
// depender de INITGUID.
constexpr GUID kConsoleDisplayState = {0x6fe69556, 0x704a, 0x47a0, {0x8f, 0x24, 0xc2, 0x8d, 0x93, 0x6f, 0xda, 0x47}};

// Janela "Taskman" (user32, sem cabeçalho): o Windows pergunta só a ela
// (HSHELL_GETMINRECT) para onde a janela encolhe ao minimizar. É a barra do
// Explorer, mesmo escondida; com a barra tomada, passa a ser a da ilha.
using SetTaskmanWindowFn = BOOL(WINAPI *)(HWND);
using GetTaskmanWindowFn = HWND(WINAPI *)();
SetTaskmanWindowFn setTaskmanWindow()
{
    static const auto fn = reinterpret_cast<SetTaskmanWindowFn>(
        reinterpret_cast<void *>(GetProcAddress(GetModuleHandleW(L"user32.dll"), "SetTaskmanWindow")));
    return fn;
}
GetTaskmanWindowFn getTaskmanWindow()
{
    static const auto fn = reinterpret_cast<GetTaskmanWindowFn>(
        reinterpret_cast<void *>(GetProcAddress(GetModuleHandleW(L"user32.dll"), "GetTaskmanWindow")));
    return fn;
}

// O Windows pergunta aos ganchos do shell para onde a janela encolhe ao
// minimizar (e de onde volta). A barra do Explorer também responde, mas
// escondida: a resposta da ilha é a que vale para a animação.
LRESULT CALLBACK shellHookProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp)
{
    static const UINT shellHook = RegisterWindowMessageW(L"SHELLHOOK");
    // App pedindo atenção (o botão dele piscaria na barra): a ilha avisa.
    if (msg == shellHook && wp == HSHELL_FLASH) {
        if (WindowList *windows = WindowList::instance())
            windows->setFlashing(reinterpret_cast<HWND>(lp));
        return 0;
    }
    // Explorer reiniciou: ele volta a ser o Taskman; a ilha retoma depois
    // que ele terminar de subir.
    static const UINT taskbarCreated = RegisterWindowMessageW(L"TaskbarCreated");
    if (msg == taskbarCreated) {
        if (auto *self = reinterpret_cast<Shell *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA)))
            self->onTaskbarCreated();
        return 0;
    }
    if (msg == shellHook && (wp & 0x7fff) == HSHELL_GETMINRECT) {
        auto *self = reinterpret_cast<Shell *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA));
        auto *info = reinterpret_cast<SHELLHOOKINFO *>(lp);
        if (self && info && self->minimizeRect(info->hwnd, &info->rc))
            return TRUE;
        return FALSE;
    }
    // Volta do standby, monitor religado, tela desbloqueada ou monitores
    // trocados: as janelas da ilha podem ter ficado no tamanho e no lugar
    // do monitor provisório (ou com a imagem velha). Recompõe tudo.
    bool recover = msg == WM_DISPLAYCHANGE;
    if (msg == WM_POWERBROADCAST) {
        if (wp == PBT_APMRESUMEAUTOMATIC || wp == PBT_APMRESUMESUSPEND)
            recover = true;
        if (wp == PBT_POWERSETTINGCHANGE) {
            const auto *ps = reinterpret_cast<const POWERBROADCAST_SETTING *>(lp);
            // GUID_CONSOLE_DISPLAY_STATE: 0 desligado, 1 ligado, 2 escurecido.
            if (ps && IsEqualGUID(ps->PowerSetting, kConsoleDisplayState)
                && ps->DataLength >= sizeof(DWORD)) {
                const DWORD state = *reinterpret_cast<const DWORD *>(ps->Data);
                if (auto *self = reinterpret_cast<Shell *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA)))
                    self->setDisplayOff(state == 0);
                if (state == 1)
                    recover = true;
            }
        }
    }
    if (msg == WM_WTSSESSION_CHANGE && (wp == WTS_SESSION_LOCK || wp == WTS_SESSION_UNLOCK)) {
        if (const DWORD hookThread = g_hookThreadId.load())
            PostThreadMessageW(hookThread, kResetKeys, 0, 0);
        if (auto *self = reinterpret_cast<Shell *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA)))
            self->setLocked(wp == WTS_SESSION_LOCK);
    }
    // Acesso remoto conectando (ou voltando para o console): a resolução e
    // a escala costumam mudar junto.
    if (msg == WM_WTSSESSION_CHANGE && (wp == WTS_SESSION_UNLOCK || wp == WTS_CONSOLE_CONNECT
                                        || wp == WTS_REMOTE_CONNECT || wp == WTS_REMOTE_DISCONNECT))
        recover = true;
    if (recover) {
        if (auto *self = reinterpret_cast<Shell *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA)))
            self->scheduleRecover();
    }
    // Papel de parede (SPI_SETDESKWALLPAPER), tema ou cor de destaque: o
    // Explorer reordena as janelas sem trocar o foco, e a ilha ia para trás.
    if (msg == WM_SETTINGCHANGE || msg == WM_THEMECHANGED || msg == WM_DWMCOLORIZATIONCOLORCHANGED) {
        if (auto *self = reinterpret_cast<Shell *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA)))
            self->scheduleRaise();
    }
    if (msg == WM_POWERBROADCAST)
        return TRUE;
    return DefWindowProcW(hwnd, msg, wp, lp);
}

LRESULT CALLBACK hotkeyProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp)
{
    if (msg == WM_HOTKEY) {
        if (auto *self = reinterpret_cast<Shell *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA)))
            self->handleHotkey(static_cast<int>(wp));
        return 0;
    }
    // "Fixar no Tamashi" do Explorer: outro tamashi.exe --pin manda o caminho.
    if (msg == WM_COPYDATA) {
        const auto *data = reinterpret_cast<const COPYDATASTRUCT *>(lp);
        if (data && data->dwData == kPinMessage && data->lpData) {
            // O tamanho conta o \0 do fim: sem cortar, ele entrava no caminho
            // (ícone não achado, um quadradinho depois do nome).
            QString path = QString::fromWCharArray(static_cast<const wchar_t *>(data->lpData),
                                                   qsizetype(data->cbData / sizeof(wchar_t)));
            while (path.endsWith(QChar(0)))
                path.chop(1);
            // Fora do SendMessage: quem mandou não fica esperando a config gravar.
            QMetaObject::invokeMethod(qApp, [path] { Pins::received(path); }, Qt::QueuedConnection);
            return TRUE;
        }
        // Outro tamashi.exe --open-config: abre a Config (testes, atalhos).
        if (data && data->dwData == kConfigMessage) {
            QString section = data->lpData ? QString::fromWCharArray(static_cast<const wchar_t *>(data->lpData),
                                                                     qsizetype(data->cbData / sizeof(wchar_t)))
                                           : QString();
            while (section.endsWith(QChar(0)))
                section.chop(1);
            if (auto *self = reinterpret_cast<Shell *>(GetWindowLongPtrW(hwnd, GWLP_USERDATA)))
                QMetaObject::invokeMethod(self, [self, section] { emit self->configRequested(section); }, Qt::QueuedConnection);
            return TRUE;
        }
        // Outro tamashi.exe --preset: aplica um preset pelo id ou importa um arquivo.
        if (data && data->dwData == kPresetMessage && data->lpData) {
            QString arg = QString::fromWCharArray(static_cast<const wchar_t *>(data->lpData),
                                                  qsizetype(data->cbData / sizeof(wchar_t)));
            while (arg.endsWith(QChar(0)))
                arg.chop(1);
            QMetaObject::invokeMethod(qApp, [arg] {
                if (Presets *presets = Presets::instance()) {
                    if (arg.endsWith(QStringLiteral(".tamashi-preset"), Qt::CaseInsensitive))
                        presets->importFile(arg);
                    else
                        presets->apply(arg);
                }
            }, Qt::QueuedConnection);
            return TRUE;
        }
        // Login do site: outro tamashi.exe recebeu tamashi://entrar?codigo=...
        if (data && data->dwData == kLoginMessage && data->lpData) {
            QString url = QString::fromWCharArray(static_cast<const wchar_t *>(data->lpData),
                                                  qsizetype(data->cbData / sizeof(wchar_t)));
            while (url.endsWith(QChar(0)))
                url.chop(1);
            QMetaObject::invokeMethod(qApp, [url] {
                if (Account *account = Account::instance())
                    account->handleUrl(url);
            }, Qt::QueuedConnection);
            return TRUE;
        }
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

// Tecla Windows tocada sozinha abre o Tamashi em vez do menu Iniciar.
// Combinações (Win+E, Win+Shift+S...) passam intactas.
// O hook roda numa thread só dele (ver Shell::startKeyboardHook): na thread
// da interface, qualquer instante ocupado estourava o tempo do Windows, que
// então deixava a tecla passar (Win+K abria o Transmitir) ou até removia o
// hook. As variáveis abaixo são só da thread do hook, menos as atômicas.
HHOOK g_keyboardHook = nullptr;
bool g_winDown = false;
bool g_winCombo = false;
bool g_swallowSearchKey = false;
bool g_swallowTab = false;
// Engolimos uma tecla (K, Tab) com o Win segurado: para o Windows sobrou um
// Win apertado e solto sozinho, que abriria o Iniciar.
bool g_swallowedDuringWin = false;
// Win+Tab em andamento: cada Tab avança, soltar o Win abre a seleção.
bool g_taskViewActive = false;
std::atomic<bool> g_winTapOpensIsland{false};
std::atomic<bool> g_winTabOpensIsland{true};
// Alt+Tab no lugar do do Windows: como o Win+Tab, soltar o Alt abre a
// selecionada.
std::atomic<bool> g_altTabOpensIsland{false};
bool g_altTabActive = false;
bool g_swallowAltTab = false;
// App em tela cheia: as teclas vão para o app. Só o toque no Win continua
// abrindo a ilha (por cima do jogo); o resto do hook não mexe em nada.
std::atomic<bool> g_suspended{false};
// Ilha aberta pelo teclado, ainda sem foco: letras vão para a Pesquisa.
std::atomic<bool> g_typeToSearch{false};
// Teclas engolidas para a Pesquisa: engole também o soltar delas.
bool g_swallowedForSearch[256] = {};
std::atomic<Shell *> g_shell{nullptr};

// Avisa a interface sem esperar por ela.
void notify(void (Shell::*signal)())
{
    if (Shell *shell = g_shell.load())
        QMetaObject::invokeMethod(shell, signal, Qt::QueuedConnection);
}

void notifyTaskViewStep(int delta)
{
    if (Shell *shell = g_shell.load())
        QMetaObject::invokeMethod(shell, [shell, delta] {
            // Alt+Tab num jogo de tela cheia: a ilha abre por cima dele.
            shell->showOverGame();
            emit shell->taskViewStep(delta);
        }, Qt::QueuedConnection);
}
void notifyTaskViewArrow(int dx, int dy)
{
    if (Shell *shell = g_shell.load())
        QMetaObject::invokeMethod(shell, [shell, dx, dy] { emit shell->taskViewArrow(dx, dy); }, Qt::QueuedConnection);
}

// Alt segurado, como a interface o vê (sem contar o Alt de um Alt+Tab nosso,
// que abre a ilha em vez de fazê-la fugir). Atômicas: a interface solta um
// Alt preso (ver Shell::releaseStuckAlt).
std::atomic<bool> g_altDown{false};
std::atomic<bool> g_altHeldSent{false};
// Shift segurado, contado pelos eventos (Shift+Tab volta na seleção).
bool g_shiftDown = false;

void updateAltHeld()
{
    const bool held = g_altDown && !g_altTabActive;
    if (held == g_altHeldSent.exchange(held))
        return;
    if (Shell *shell = g_shell.load())
        QMetaObject::invokeMethod(shell, [shell, held] { emit shell->altHeldChanged(held); },
                                  Qt::QueuedConnection);
}

bool isAltKey(DWORD vk)
{
    return vk == VK_LMENU || vk == VK_RMENU || vk == VK_MENU;
}

bool altReallyDown()
{
    return (GetAsyncKeyState(VK_MENU) & 0x8000) != 0;
}

// Setas engolidas no Win+Tab (bit por seta), para engolir também o soltar.
unsigned g_swallowedArrows = 0;
// Esc engolido no Win+Tab/Alt+Tab (cancelou): engole também o soltar.
bool g_swallowEsc = false;

// O Win segurado vem só dos eventos que o hook vê, nunca do
// GetAsyncKeyState: com um app como administrador na frente ele volta zerado
// (UIPI) e, numa rajada de Win+Tab, atrasado; o Tab escapava e o Windows
// abria a visão de tarefas dele. O Win+L bloqueia a tela antes do Win↑
// chegar aqui: o bloqueio zera tudo (kResetKeys).
void resetHeldKeys()
{
    g_winDown = false;
    g_winCombo = false;
    g_swallowedDuringWin = false;
    g_taskViewActive = false;
    g_swallowTab = false;
    g_swallowSearchKey = false;
    g_swallowedArrows = 0;
    g_swallowEsc = false;
    g_shiftDown = false;
}

constexpr DWORD kSearchKey = 'K'; // Win+K abre a Pesquisa

// Cliente de área de trabalho remota (ou de máquina virtual) na frente: ele
// manda a tecla Win, o Alt+Tab e o Win+Tab para o outro PC, e a ilha abria
// aqui junto. Guardado por janela: o exe só é lido quando o foco muda.
bool remoteClientInFront()
{
    static HWND last = nullptr;
    static bool remote = false;
    const HWND fg = GetForegroundWindow();
    if (fg == last)
        return remote;
    last = fg;
    remote = false;
    if (!fg)
        return remote;
    wchar_t cls[64] = {};
    GetClassNameW(fg, cls, 64);
    // Conexão de Área de Trabalho Remota (mstsc) e o app Windows/Área de Trabalho Remota (msrdc).
    if (wcscmp(cls, L"TscShellContainerClass") == 0)
        return remote = true;
    static const QStringList clients = {
        QStringLiteral("mstsc.exe"), QStringLiteral("msrdc.exe"), QStringLiteral("rdcman.exe"),
        QStringLiteral("vmconnect.exe"), QStringLiteral("vmware.exe"), QStringLiteral("vmplayer.exe"),
        QStringLiteral("virtualboxvm.exe"), QStringLiteral("anydesk.exe"), QStringLiteral("teamviewer.exe"),
        QStringLiteral("parsecd.exe"), QStringLiteral("remotedesktopmanager.exe"),
    };
    const QString exe = appwin::exePath(fg);
    const qsizetype slash = exe.lastIndexOf(u'\\');
    return remote = clients.contains(exe.mid(slash + 1).toLower());
}

LRESULT CALLBACK keyboardProc(int code, WPARAM wp, LPARAM lp)
{
    if (code != HC_ACTION)
        return CallNextHookEx(g_keyboardHook, code, wp, lp);

    const auto *key = reinterpret_cast<const KBDLLHOOKSTRUCT *>(lp);
    const bool down = wp == WM_KEYDOWN || wp == WM_SYSKEYDOWN;

    // O Alt conta mesmo injetado: gestos do touchpad (três dedos) e
    // utilitários de notebook mandam Alt+Tab injetado, e ignorar o soltar
    // deixava o Alt "preso" e a ilha fugindo do mouse.
    if (key->vkCode == VK_SHIFT || key->vkCode == VK_LSHIFT || key->vkCode == VK_RSHIFT)
        g_shiftDown = down;
    if (isAltKey(key->vkCode) && down != g_altDown) {
        g_altDown = down;
        updateAltHeld();
    }
    // Alt↑ injetado no meio do nosso Alt+Tab: abre a selecionada e deixa passar.
    if (isAltKey(key->vkCode) && !down && g_altTabActive && (key->flags & LLKHF_INJECTED)) {
        g_altTabActive = false;
        g_swallowAltTab = false;
        updateAltHeld();
        notify(&Shell::taskViewCommit);
    }

    if (key->flags & LLKHF_INJECTED)
        return CallNextHookEx(g_keyboardHook, code, wp, lp);

    const bool isWin = key->vkCode == VK_LWIN || key->vkCode == VK_RWIN;

    // Área de trabalho remota na frente: as teclas são do outro PC. Só quando
    // nada nosso está no meio (um Win+Tab, Alt+Tab ou a Pesquisa recebendo
    // letras que começaram antes continuam até o fim).
    if (!g_winDown && !g_swallowTab && !g_taskViewActive && !g_altTabActive && !g_swallowAltTab
        && !g_typeToSearch && !g_swallowedArrows && !g_swallowEsc && remoteClientInFront())
        return CallNextHookEx(g_keyboardHook, code, wp, lp);

    // Fim do nosso Alt+Tab: abre a selecionada. Segura o Alt↑ real e
    // manda E8↓ E8↑ Alt↑ injetados; sem a tecla no meio, o app da frente
    // via um Alt tocado sozinho e abria o menu dele.
    if (isAltKey(key->vkCode) && !down && g_altTabActive) {
        g_altTabActive = false;
        g_swallowAltTab = false;
        updateAltHeld();
        notify(&Shell::taskViewCommit);
        INPUT in[3]{};
        for (INPUT &i : in)
            i.type = INPUT_KEYBOARD;
        in[0].ki.wVk = 0xE8;
        in[1].ki.wVk = 0xE8;
        in[1].ki.dwFlags = KEYEVENTF_KEYUP;
        in[2].ki.wVk = static_cast<WORD>(key->vkCode);
        in[2].ki.dwFlags = KEYEVENTF_KEYUP | (key->flags & LLKHF_EXTENDED ? KEYEVENTF_EXTENDEDKEY : 0);
        SendInput(3, in, sizeof(INPUT));
        return 1;
    }

    // Alt+Tab: no lugar do alternador do Windows, a ilha na aba Apps.
    // Vale também em jogo de tela cheia (a ilha abre por cima, como no Win).
    // O Alt vem do próprio evento do Tab (LLKHF_ALTDOWN): um Alt perdido
    // não vira todo Tab em Alt+Tab, e num Alt+Tab rápido o
    // GetAsyncKeyState ainda não via o Alt e o Tab ia para o Windows.
    if (key->vkCode == VK_TAB && g_altTabOpensIsland && !g_winDown
        && (g_swallowAltTab || (down && (key->flags & LLKHF_ALTDOWN)))) {
        if (down) {
            if (!g_altTabActive) {
                g_altTabActive = true;
                updateAltHeld();
            }
            notifyTaskViewStep(g_shiftDown ? -1 : 1);
            g_swallowAltTab = true;
        } else {
            g_swallowAltTab = false;
        }
        return 1;
    }

    // Esc no meio do nosso Alt+Tab ou Win+Tab: cancela a seleção. O Alt/Win
    // continua contando como nosso: soltar ainda segura a tecla (sem menu do
    // app nem Iniciar), e o commit que vem depois não acha nada para abrir.
    if (key->vkCode == VK_ESCAPE && (g_swallowEsc || (down && (g_altTabActive || (g_taskViewActive && g_winDown))))) {
        if (down) {
            g_swallowEsc = true;
            notify(&Shell::taskViewCancel);
        } else {
            g_swallowEsc = false;
        }
        return 1;
    }

    // Win+Tab (e as setas dele) valem também em tela cheia, como o Alt+Tab:
    // a ilha abre por cima do jogo em vez da visão de tarefas do Windows.
    const bool taskViewKey = !isWin
        && ((key->vkCode == VK_TAB && g_winTabOpensIsland && (g_winDown || g_swallowTab))
            || ((key->vkCode == VK_LEFT || key->vkCode == VK_RIGHT || key->vkCode == VK_UP || key->vkCode == VK_DOWN)
                && ((g_taskViewActive && g_winDown) || g_swallowedArrows)));
    if (g_suspended && !isWin && !taskViewKey) {
        // Win+G, Win+Shift+S... no jogo: continua sendo combinação, e o
        // soltar do Win não abre a ilha.
        if (down && g_winDown)
            g_winCombo = true;
        return CallNextHookEx(g_keyboardHook, code, wp, lp);
    }

    if (!isWin) {
        // Win solto, ilha aberta e começou a digitar: a letra vai para a
        // Pesquisa (que abre e pega o foco); o app de trás não recebe nada.
        if (key->vkCode < 256 && !down && g_swallowedForSearch[key->vkCode]) {
            g_swallowedForSearch[key->vkCode] = false;
            return 1;
        }
        if (down && g_typeToSearch && !g_winDown && key->vkCode < 256
            && GetAsyncKeyState(VK_CONTROL) >= 0 && GetAsyncKeyState(VK_MENU) >= 0) {
            BYTE state[256] = {};
            if (GetAsyncKeyState(VK_SHIFT) < 0)
                state[VK_SHIFT] = 0x80;
            if (GetKeyState(VK_CAPITAL) & 1)
                state[VK_CAPITAL] = 0x01;
            const HKL layout = GetKeyboardLayout(GetWindowThreadProcessId(GetForegroundWindow(), nullptr));
            wchar_t buf[4] = {};
            // 0x4: não mexe no estado do teclado (acentos pendentes do app).
            const int n = ToUnicodeEx(key->vkCode, key->scanCode, state, buf, 4, 0x4, layout);
            if (n == 1 && buf[0] >= 0x20 && buf[0] != 0x7f) {
                g_swallowedForSearch[key->vkCode] = true;
                const QString text = QString(QChar(buf[0]));
                if (Shell *shell = g_shell.load())
                    QMetaObject::invokeMethod(shell, [shell, text] { emit shell->typedToSearch(text); },
                                              Qt::QueuedConnection);
                return 1;
            }
        }

        // Setas no Win+Tab: andam pela seleção (fileira para cima e para baixo).
        const int arrow = key->vkCode == VK_LEFT ? 0 : key->vkCode == VK_RIGHT ? 1
                        : key->vkCode == VK_UP ? 2 : key->vkCode == VK_DOWN ? 3 : -1;
        if (arrow >= 0 && ((g_taskViewActive && g_winDown) || (g_swallowedArrows & (1u << arrow)))) {
            if (down) {
                g_swallowedArrows |= 1u << arrow;
                notifyTaskViewArrow(arrow == 0 ? -1 : arrow == 1 ? 1 : 0, arrow == 2 ? -1 : arrow == 3 ? 1 : 0);
            } else {
                g_swallowedArrows &= ~(1u << arrow);
            }
            return 1;
        }

        // Win+Tab: no lugar da visão de tarefas, a ilha na aba Apps.
        if (key->vkCode == VK_TAB && g_winTabOpensIsland && (g_winDown || g_swallowTab)) {
            if (down) {
                g_winCombo = true;
                g_swallowedDuringWin = true;
                g_taskViewActive = true;
                // Cada Tab conta (inclusive a repetição de tecla segurada);
                // Shift+Tab volta.
                notifyTaskViewStep(g_shiftDown ? -1 : 1);
                g_swallowTab = true;
            } else {
                g_swallowTab = false;
            }
            return 1;
        }
        if (key->vkCode == kSearchKey && (g_winDown || g_swallowSearchKey)) {
            // Win+K é do Windows (Transmitir); engolimos as duas pontas da tecla.
            if (down) {
                g_winCombo = true;
                g_swallowedDuringWin = true;
                g_swallowSearchKey = true;
                notify(&Shell::searchRequested);
            } else {
                g_swallowSearchKey = false;
            }
            return 1;
        }
        if (down && g_winDown)
            g_winCombo = true;
        return CallNextHookEx(g_keyboardHook, code, wp, lp);
    }
    if (down) {
        // Repetição da tecla segurada mantém o estado; um Win↓ "novo" depois
        // de um Win↑ perdido (tela bloqueada) recomeça do zero.
        if (!g_winDown) {
            g_winDown = true;
            g_winCombo = false;
            g_swallowedDuringWin = false;
        }
        return CallNextHookEx(g_keyboardHook, code, wp, lp);
    }

    g_winDown = false;
    if (g_taskViewActive) {
        g_taskViewActive = false;
        notify(&Shell::taskViewCommit);
    }
    const bool tap = !g_winCombo && g_winTapOpensIsland;
    if (!tap && !g_swallowedDuringWin)
        return CallNextHookEx(g_keyboardHook, code, wp, lp);

    // Toque sozinho, ou combinação cuja tecla engolimos: segura o Win↑ real
    // e manda E8↓ E8↑ Win↑ injetados. A tecla 0xE8 não tem uso; com ela no
    // meio o Windows não abre o Iniciar.
    g_swallowedDuringWin = false;
    INPUT in[3]{};
    for (INPUT &i : in)
        i.type = INPUT_KEYBOARD;
    in[0].ki.wVk = 0xE8;
    in[1].ki.wVk = 0xE8;
    in[1].ki.dwFlags = KEYEVENTF_KEYUP;
    in[2].ki.wVk = static_cast<WORD>(key->vkCode);
    in[2].ki.dwFlags = KEYEVENTF_KEYUP | KEYEVENTF_EXTENDEDKEY;
    SendInput(3, in, sizeof(INPUT));

    if (tap)
        notify(&Shell::requestToggleIsland);
    return 1;
}

// Clique fora de uma janela (o menu do clique direito): o hook do mouse só
// existe enquanto alguém vigia, na mesma thread do hook do teclado.
constexpr UINT kWatchPresses = WM_APP + 1;
constexpr UINT kUnwatchPresses = WM_APP + 2;
HHOOK g_mouseHook = nullptr;
std::atomic<HWND> g_pressWatched{nullptr};

LRESULT CALLBACK mouseProc(int code, WPARAM wp, LPARAM lp)
{
    const bool press = wp == WM_LBUTTONDOWN || wp == WM_RBUTTONDOWN || wp == WM_MBUTTONDOWN
                       || wp == WM_XBUTTONDOWN;
    const HWND watched = g_pressWatched.load();
    if (code == HC_ACTION && press && watched) {
        const POINT pt = reinterpret_cast<const MSLLHOOKSTRUCT *>(lp)->pt;
        if (GetAncestor(WindowFromPoint(pt), GA_ROOT) != watched)
            notify(&Shell::pressedOutside);
    }
    return CallNextHookEx(g_mouseHook, code, wp, lp);
}

} // namespace

Shell *Shell::s_instance = nullptr;

Shell::Shell(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    connect(qGuiApp, &QGuiApplication::primaryScreenChanged, this, &Shell::primaryScreenChanged);
    m_trim.setSingleShot(true);
    m_trim.callOnTimeout(this, &Shell::trimMemory);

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
    // --quit, --pin e o login do site chegam de processos comuns.
    launch::allowMessages(m_hotkeyWindow, {WM_HOTKEY, WM_COPYDATA});

    // O gancho do shell não aceita janela só de mensagens: uma janela de
    // verdade, nunca mostrada.
    WNDCLASSW hookClass{};
    hookClass.lpfnWndProc = shellHookProc;
    hookClass.hInstance = wc.hInstance;
    hookClass.lpszClassName = kShellHookClass;
    RegisterClassW(&hookClass);
    m_shellHookWindow = CreateWindowExW(WS_EX_TOOLWINDOW, kShellHookClass, L"", WS_POPUP, 0, 0, 0, 0,
                                        nullptr, nullptr, wc.hInstance, nullptr);
    SetWindowLongPtrW(m_shellHookWindow, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));
    RegisterShellHookWindow(m_shellHookWindow);
    launch::allowMessages(m_shellHookWindow, {RegisterWindowMessageW(L"SHELLHOOK"),
                                              RegisterWindowMessageW(L"TaskbarCreated"), WM_COPYDATA});
    // Avisos de monitor ligado/desligado e de tela desbloqueada.
    m_displayNotify = RegisterPowerSettingNotification(m_shellHookWindow, &kConsoleDisplayState,
                                                       DEVICE_NOTIFY_WINDOW_HANDLE);
    WTSRegisterSessionNotification(m_shellHookWindow, NOTIFY_FOR_THIS_SESSION);

    // Espera o Windows terminar de religar os monitores (chegam vários
    // avisos seguidos); cada aviso novo empurra a recomposição.
    m_recoverTimer.setSingleShot(true);
    m_recoverTimer.setInterval(1500);
    connect(&m_recoverTimer, &QTimer::timeout, this, &Shell::recoverWindows);
    connect(qGuiApp, &QGuiApplication::screenAdded, this, &Shell::scheduleRecover);
    connect(qGuiApp, &QGuiApplication::screenRemoved, this, &Shell::scheduleRecover);

    m_raiseTimer.setSingleShot(true);
    connect(&m_raiseTimer, &QTimer::timeout, this, [this] {
        raiseIslands();
        // A transição do papel de parede leva um tempo (e com vários
        // monitores ele refaz um por um): confere de novo mais tarde.
        if (m_raiseRetries-- > 0)
            m_raiseTimer.start(1000);
    });

    m_hotkeyRetry.setInterval(30000);
    connect(&m_hotkeyRetry, &QTimer::timeout, this, &Shell::registerHotkeys);
    connect(Config::instance(), &Config::changed, this, &Shell::applyConfig);
    registerHotkeys();
    applyBorders();
    startKeyboardHook();
}

void Shell::startKeyboardHook()
{
    g_shell = this;
    std::promise<DWORD> started;
    auto threadId = started.get_future();
    m_hookThread = std::thread([&started] {
        // O Windows dá poucos ms para o hook responder; se ele não roda a
        // tempo (jogo pesado carregando, CPU no talo), a tecla vai direto
        // para o Windows (o Alt+Tab dele aparece). Prioridade máxima.
        SetThreadPriority(GetCurrentThread(), THREAD_PRIORITY_TIME_CRITICAL);
        g_keyboardHook = SetWindowsHookExW(WH_KEYBOARD_LL, keyboardProc, GetModuleHandleW(nullptr), 0);
        if (!g_keyboardHook)
            qWarning() << "shell: hook do teclado falhou" << GetLastError();
        MSG msg;
        PeekMessageW(&msg, nullptr, 0, 0, PM_NOREMOVE); // cria a fila antes de avisar
        g_hookThreadId = GetCurrentThreadId();
        started.set_value(GetCurrentThreadId());
        // Depois de estourar o tempo algumas vezes o Windows tira o hook sem
        // avisar, e os atalhos paravam até reiniciar o Tamashi. De tempos em
        // tempos instala um novo (antes de tirar o velho: sem buraco).
        const UINT_PTR rehook = SetTimer(nullptr, 0, 10000, nullptr);
        while (GetMessageW(&msg, nullptr, 0, 0) > 0) {
            if (msg.message == kResetKeys) {
                resetHeldKeys();
            } else if (msg.message == WM_TIMER && msg.wParam == rehook) {
                if (HHOOK fresh = SetWindowsHookExW(WH_KEYBOARD_LL, keyboardProc, GetModuleHandleW(nullptr), 0)) {
                    const HHOOK old = std::exchange(g_keyboardHook, fresh);
                    if (old)
                        UnhookWindowsHookEx(old);
                }
            } else if (msg.message == kWatchPresses && !g_mouseHook) {
                g_mouseHook = SetWindowsHookExW(WH_MOUSE_LL, mouseProc, GetModuleHandleW(nullptr), 0);
                if (!g_mouseHook)
                    qWarning() << "shell: hook do mouse falhou" << GetLastError();
            } else if (msg.message == kUnwatchPresses && g_mouseHook) {
                UnhookWindowsHookEx(g_mouseHook);
                g_mouseHook = nullptr;
            }
        }
        KillTimer(nullptr, rehook);
        if (g_mouseHook)
            UnhookWindowsHookEx(g_mouseHook);
        if (g_keyboardHook)
            UnhookWindowsHookEx(g_keyboardHook);
    });
    m_hookThreadId = threadId.get();
}

Shell::~Shell()
{
    g_shell = nullptr;
    if (m_topmostHook)
        UnhookWinEvent(static_cast<HWINEVENTHOOK>(m_topmostHook));
    if (m_hookThread.joinable()) {
        PostThreadMessageW(m_hookThreadId, WM_QUIT, 0, 0);
        m_hookThread.join();
    }
    restoreSystem();
    if (m_hotkeyWindow)
        DestroyWindow(m_hotkeyWindow);
    if (m_displayNotify)
        UnregisterPowerSettingNotification(static_cast<HPOWERNOTIFY>(m_displayNotify));
    if (m_shellHookWindow) {
        setTaskman(false);
        WTSUnRegisterSessionNotification(m_shellHookWindow);
        DeregisterShellHookWindow(m_shellHookWindow);
        DestroyWindow(m_shellHookWindow);
    }
    if (s_instance == this)
        s_instance = nullptr;
}

Shell *Shell::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

namespace {
HWND hwndOf(QQuickWindow *window)
{
    return reinterpret_cast<HWND>(window->winId());
}
} // namespace

// Uma janela (moldura + ilha) por monitor; cada uma se registra aqui.
void Shell::attach(QQuickWindow *window)
{
    if (!window || m_windows.contains(window))
        return;
    m_windows.append(window);
    fitToScreen(window);
    window->show();
    applyTaskbar();
    if (!m_docksHooked) {
        if (Docks *docks = Docks::instance()) {
            m_docksHooked = true;
            connect(docks, &Docks::reservesChanged, this, [this] {
                if (m_reservePending)
                    return;
                m_reservePending = true;
                QTimer::singleShot(0, this, [this] {
                    m_reservePending = false;
                    applyTaskbar();
                });
            });
        }
    }
    // Monitor desligado: a janela some (Instantiator) e a reserva dele sai.
    connect(window, &QObject::destroyed, this, [this, window] {
        m_typeToSearch.remove(window);
        g_typeToSearch = !m_typeToSearch.isEmpty();
        QTimer::singleShot(0, this, [this] {
            m_windows.removeAll(nullptr);
            applyTaskbar();
        });
    });

    if (m_topmostHook)
        return;
    // A ilha já nasceu topmost (WindowStaysOnTopHint), mas houve vez de ela
    // aparecer atrás das janelas depois de abrir muitos Exploradores. A cada
    // troca de foco, devolve o topmost se ele tiver sumido.
    m_topmostHook = SetWinEventHook(EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND, nullptr,
        [](HWINEVENTHOOK, DWORD, HWND, LONG, LONG, DWORD, DWORD) {
            if (s_instance) {
                s_instance->checkFullscreen();
                s_instance->ensureTopmost();
            }
        }, 0, 0, WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS);

    m_fullscreenPoll.setInterval(500);
    connect(&m_fullscreenPoll, &QTimer::timeout, this, [this] {
        checkFullscreen();
        // Nem toda perda do topmost vem com troca de foco.
        ensureTopmost();
        ensureFitted();
    });
    m_fullscreenPoll.start();
}

// Monitor com um app em tela cheia na frente (nullptr = nenhum).
static HMONITOR fullscreenMonitor()
{
    const HWND fg = GetForegroundWindow();
    if (!fg || !IsWindowVisible(fg) || IsIconic(fg))
        return nullptr;
    DWORD pid = 0;
    GetWindowThreadProcessId(fg, &pid);
    if (pid == GetCurrentProcessId())
        return nullptr;

    // Jogo em tela cheia exclusiva ou apresentação: o próprio Windows diz.
    QUERY_USER_NOTIFICATION_STATE state{};
    if (SUCCEEDED(SHQueryUserNotificationState(&state))
        && (state == QUNS_RUNNING_D3D_FULL_SCREEN || state == QUNS_PRESENTATION_MODE))
        return MonitorFromWindow(fg, MONITOR_DEFAULTTOPRIMARY);

    // Janela sem borda do tamanho do monitor (acesso remoto, jogo em janela
    // cheia, vídeo no navegador). Área de trabalho e barras não contam.
    wchar_t cls[64] = {};
    GetClassNameW(fg, cls, 64);
    if (!wcscmp(cls, L"Progman") || !wcscmp(cls, L"WorkerW")
        || !wcscmp(cls, L"Shell_TrayWnd") || !wcscmp(cls, L"Shell_SecondaryTrayWnd"))
        return nullptr;
    // Maximizada nunca é tela cheia (vídeo, jogo e acesso remoto em tela
    // cheia não ficam maximizados). Sem a reserva da moldura (lado sem
    // moldura, acesso remoto), um app maximizado fica do tamanho do monitor;
    // os de barra própria (Chrome, Dia, Electron) não têm WS_CAPTION, e a
    // ilha sumia: escondida, não abria nem batendo o mouse na borda.
    if (IsZoomed(fg))
        return nullptr;
    const HMONITOR mon = MonitorFromWindow(fg, MONITOR_DEFAULTTONULL);
    MONITORINFO mi{sizeof(mi)};
    RECT r{};
    if (!mon || !GetMonitorInfoW(mon, &mi) || !GetWindowRect(fg, &r))
        return nullptr;
    const bool covers = r.left <= mi.rcMonitor.left && r.top <= mi.rcMonitor.top
                        && r.right >= mi.rcMonitor.right && r.bottom >= mi.rcMonitor.bottom;
    return covers ? mon : nullptr;
}

void Shell::checkFullscreen()
{
    const HMONITOR full = fullscreenMonitor();
    // Teclas: o app em tela cheia está na frente, então os atalhos da ilha
    // ficam suspensos não importa o monitor.
    const bool any = full != nullptr;
    // Ilha aberta por cima do jogo: as teclas dela (digitar na Pesquisa)
    // voltam a valer até ela recolher (islandCollapsed).
    g_suspended = any && !m_overGame;
    // A tela do app (as docks dela somem); "" se o monitor não casa com nenhuma.
    const QString screen = any ? appwin::screenName(full) : QString();
    if (any != m_fullscreenApp || screen != m_fullscreenScreen) {
        m_fullscreenApp = any;
        m_fullscreenScreen = screen;
        emit fullscreenAppChanged();
    }
    // Só a janela do monitor do app sai de cena; as outras telas seguem.
    // Escondida de verdade (e não só transparente): nada desenhado por cima
    // do jogo, nada para pegar clique ou hover.
    bool raised = false;
    for (QQuickWindow *w : std::as_const(m_windows)) {
        if (!w)
            continue;
        const bool hide = full && !m_overGame && MonitorFromWindow(hwndOf(w), MONITOR_DEFAULTTONEAREST) == full;
        if (hide && w->isVisible()) {
            w->hide();
        } else if (!hide && !w->isVisible()) {
            w->show();
            SetWindowPos(hwndOf(w), HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
            raised = true;
        }
    }
    // A moldura da ilha cobre a faixa da dock escondida: as docks voltam para cima.
    if (raised)
        raiseDocks();
}

void Shell::raiseDocks()
{
    if (Docks *docks = Docks::instance())
        docks->raiseWindows();
}

void Shell::requestToggleIsland()
{
    // O Win tocado no jogo abre a ilha, nunca o Iniciar.
    showOverGame();
    emit toggleIslandRequested();
}

void Shell::showOverGame()
{
    // Em tela cheia a ilha daquele monitor está escondida: volta à cena só
    // enquanto estiver aberta (islandCollapsed esconde de novo).
    if (m_fullscreenApp && !m_overGame) {
        m_overGame = true;
        checkFullscreen();
        emit overGameChanged();
    }
}

void Shell::islandCollapsed()
{
    // Uns segundos depois de recolher (recolher de novo adia).
    m_trim.start(8000);
    if (!m_overGame)
        return;
    m_overGame = false;
    checkFullscreen();
    emit overGameChanged();
}

void Shell::trimMemory()
{
    QQmlEngine *engine = nullptr;
    for (QQuickWindow *w : std::as_const(m_windows)) {
        if (!w)
            continue;
        // Texturas e caches de glifos de itens que não aparecem mais.
        w->releaseResources();
        if (!engine)
            engine = qmlEngine(w);
    }
    if (engine)
        engine->collectGarbage();
}

void Shell::ensureTopmost()
{
    bool raised = false;
    for (QQuickWindow *w : std::as_const(m_windows)) {
        if (!w || !w->isVisible())
            continue;
        const HWND self = hwndOf(w);
        if (GetWindowLongW(self, GWL_EXSTYLE) & WS_EX_TOPMOST)
            continue;
        qWarning() << "shell: a ilha perdeu o topmost; restaurando";
        SetWindowPos(self, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
        raised = true;
    }
    if (raised)
        raiseDocks();
}

void Shell::scheduleRaise()
{
    // Vêm vários avisos seguidos; cada um empurra a primeira subida.
    m_raiseRetries = 3;
    m_raiseTimer.start(200);
}

void Shell::raiseIslands()
{
    // Mesmo com WS_EX_TOPMOST ainda marcado a ilha podia ficar atrás:
    // sobe sempre, sem conferir o estilo.
    for (QQuickWindow *w : std::as_const(m_windows)) {
        if (w && w->isVisible())
            SetWindowPos(hwndOf(w), HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    }
    raiseDocks();
}

void Shell::applyTaskbar()
{
    const bool takeOver = Config::instance()->shell()
                              .value(QStringLiteral("taskbar")).toMap()
                              .value(QStringLiteral("takeOver"), true).toBool();
    std::vector<TaskbarController::Target> targets;
    for (QQuickWindow *w : std::as_const(m_windows)) {
        if (!w)
            continue;
        // Lados com moldura (Config > Moldura); sem moldura, não reserva.
        const QVariantMap sides = Config::instance()->shell().value(QStringLiteral("frame")).toMap()
                                      .value(QStringLiteral("sides")).toMap();
        const int th = thicknessPx(w);
        // Dock "sempre aberta" colada nesta borda desta tela: a faixa dela entra na reserva
        // (com ou sem moldura no lado), em px físicos.
        const Docks *docks = Docks::instance();
        const QString screenName = w->screen() ? w->screen()->name() : QString();
        const qreal dpr = w->devicePixelRatio();
        auto on = [&](const char *side) {
            const QString edge = QString::fromLatin1(side);
            const int dock = docks ? qRound(docks->reserveFor(screenName, edge) * dpr) : 0;
            return (sides.value(edge, true).toBool() ? th : 0) + dock;
        };
        targets.push_back({hwndOf(w), {on("left"), on("top"), on("right"), on("bottom")}});
    }
    if (takeOver && !targets.empty())
        m_taskbar.takeOver(targets);
    else
        m_taskbar.restore();
    // Trocou entre tomar e manter a barra: as janelas mudam de tamanho
    // (monitor inteiro ou só a área de trabalho).
    if (m_tookOver >= 0 && m_tookOver != int(takeOver))
        scheduleRecover();
    m_tookOver = int(takeOver);
    setTaskman(takeOver && !targets.empty());
}

void Shell::onTaskbarCreated()
{
    QTimer::singleShot(2000, this, [this] { applyTaskbar(); });
}

// Com a barra tomada, minimizar (e restaurar) anima para a ilha: a janela
// do gancho do shell vira o Taskman. Sem a barra tomada, devolve.
void Shell::setTaskman(bool claim)
{
    const auto set = setTaskmanWindow();
    const auto get = getTaskmanWindow();
    if (!set || !get || !m_shellHookWindow)
        return;
    const HWND current = get();
    if (claim) {
        if (current == m_shellHookWindow)
            return;
        m_prevTaskman = current;
        set(m_shellHookWindow);
    } else if (current == m_shellHookWindow) {
        set(m_prevTaskman && IsWindow(m_prevTaskman) ? m_prevTaskman : nullptr);
        m_prevTaskman = nullptr;
    }
}

// Monitor de cada janela (targetScreen no IslandWindow.qml), se ainda existir.
static QScreen *targetScreenOf(QQuickWindow *window)
{
    // Do Qt.application.screens vem um Screen do QML (QQuickScreenInfo), não
    // um QScreen: o cast dava nulo e a recomposição (standby, monitor
    // religado) pulava todas as janelas. Acha o QScreen pelo nome.
    const QVariant value = window->property("targetScreen");
    if (auto *target = value.value<QScreen *>())
        return QGuiApplication::screens().contains(target) ? target : nullptr;
    const QObject *info = value.value<QObject *>();
    const QString name = info ? info->property("name").toString() : QString();
    if (name.isEmpty())
        return nullptr;
    for (QScreen *s : QGuiApplication::screens()) {
        if (s->name() == name)
            return s;
    }
    return nullptr;
}

// Com a barra do Windows tomada, a janela cobre o monitor inteiro; com ela
// mantida, só a área de trabalho: cobrindo a faixa da barra, a borda da
// moldura (com o degradê de dentro) aparecia por cima dela sempre que a
// ilha subia para o topo, e sumia ao clicar na barra.
static bool takingOverTaskbar()
{
    return Config::instance()->shell().value(QStringLiteral("taskbar")).toMap()
        .value(QStringLiteral("takeOver"), true).toBool();
}

static QRect frameGeometry(QScreen *screen)
{
    return takingOverTaskbar() ? screen->geometry() : screen->availableGeometry();
}

static RECT frameRect(const MONITORINFO &info)
{
    return takingOverTaskbar() ? info.rcMonitor : info.rcWork;
}

void Shell::fitToScreen(QQuickWindow *window)
{
    QScreen *screen = targetScreenOf(window);
    if (!screen)
        screen = window->screen() ? window->screen() : QGuiApplication::primaryScreen();
    if (window->screen() != screen)
        window->setScreen(screen);
    window->setGeometry(frameGeometry(screen));
    // Resolução ou escala mudou: a janela acompanha e a reserva se refaz.
    // (Chamado uma vez por janela, no attach; a conexão morre com a janela.)
    connect(screen, &QScreen::geometryChanged, window, [this, window, screen] {
        window->setGeometry(frameGeometry(screen));
        applyTaskbar();
    });
    // Com a barra mantida: ela mudou de tamanho, de lado ou se escondeu.
    // (Tomada, quem muda a área são as nossas AppBars: não mexe.)
    connect(screen, &QScreen::availableGeometryChanged, window, [window, screen] {
        if (!takingOverTaskbar())
            window->setGeometry(screen->availableGeometry());
    });
    // No standby o monitor some e o Qt joga a janela num monitor provisório;
    // quando o de verdade volta, ela ficava lá (fora do lugar, no tamanho
    // errado). Recompõe assim que der.
    connect(window, &QWindow::screenChanged, this, [this, screen](QScreen *now) {
        if (now != screen)
            scheduleRecover();
    });
}

// Rede de segurança da troca de resolução (acesso remoto, escala): o Qt
// reposiciona a janela no WM_DPICHANGED depois do geometryChanged, e ela
// ficava do tamanho velho, cortada para fora da tela. Confere pelo Windows
// (retângulo do monitor contra o da janela) e reencaixa se não bater.
void Shell::ensureFitted()
{
    if (idle() || m_fitAttempts >= 3)
        return;
    bool refitted = false;
    for (QQuickWindow *w : std::as_const(m_windows)) {
        if (!w || !w->isVisible())
            continue;
        QScreen *screen = targetScreenOf(w);
        auto *native = screen ? screen->nativeInterface<QNativeInterface::QWindowsScreen>() : nullptr;
        if (!native)
            continue;
        MONITORINFO info{sizeof(info)};
        RECT rect{};
        const HWND hwnd = hwndOf(w);
        if (!GetMonitorInfoW(native->handle(), &info) || !GetWindowRect(hwnd, &rect))
            continue;
        const RECT want = frameRect(info);
        if (EqualRect(&rect, &want))
            continue;
        if (w->screen() != screen)
            w->setScreen(screen);
        w->setGeometry(frameGeometry(screen));
        // O Qt ainda com a geometria velha do monitor: vai direto pelo Windows.
        if (GetWindowRect(hwnd, &rect) && !EqualRect(&rect, &want)) {
            const RECT &m = want;
            SetWindowPos(hwnd, nullptr, m.left, m.top, m.right - m.left, m.bottom - m.top,
                         SWP_NOZORDER | SWP_NOACTIVATE);
        }
        refitted = true;
    }
    if (!refitted) {
        m_fitAttempts = 0;
        return;
    }
    // A janela não para no tamanho do monitor (o Windows e o Qt discordando
    // dele): sem limite, reencaixava e refazia a reserva a cada meio segundo.
    if (++m_fitAttempts >= 3)
        qWarning() << "shell: a janela não encaixa no monitor; parando de reencaixar até o próximo aviso";
    applyTaskbar();
}

void Shell::setLocked(bool locked)
{
    if (m_locked == locked)
        return;
    m_locked = locked;
    qInfo() << "shell: tela" << (locked ? "bloqueada" : "desbloqueada");
    if (!locked && !m_hotkeyFailed.isEmpty())
        registerHotkeys();
    m_taskbar.setPaused(idle());
    if (!idle())
        scheduleRecover();
}

void Shell::setDisplayOff(bool off)
{
    if (m_displayOff == off)
        return;
    m_displayOff = off;
    m_taskbar.setPaused(idle());
    if (!idle())
        scheduleRecover();
}

void Shell::scheduleRecover()
{
    m_fitAttempts = 0;
    m_recoverTimer.start();
}

void Shell::recoverWindows()
{
    // Ainda bloqueada ou com o monitor desligado: recompõe só na volta
    // (setLocked/setDisplayOff chamam de novo).
    if (idle())
        return;
    for (QQuickWindow *w : std::as_const(m_windows)) {
        if (!w)
            continue;
        QScreen *screen = targetScreenOf(w);
        if (!screen)
            continue; // monitor que saiu: o Instantiator do Main.qml remove
        // Esconde e mostra de novo: a imagem é refeita do zero (depois do
        // standby a placa de vídeo pode ter perdido o que estava desenhado).
        w->hide();
        w->releaseResources();
        if (w->screen() != screen)
            w->setScreen(screen);
        w->setGeometry(frameGeometry(screen));
    }
    // Mostra de volta (menos onde houver app em tela cheia), já no topo.
    checkFullscreen();
    applyTaskbar();
    ensureTopmost();
}

void Shell::watchPressOutside(QWindow *window, bool on)
{
    if (!window)
        return;
    const HWND hwnd = reinterpret_cast<HWND>(window->winId());
    if (on) {
        g_pressWatched = hwnd;
        PostThreadMessageW(m_hookThreadId, kWatchPresses, 0, 0);
    } else {
        // Só para de vigiar se ainda for esta janela (outra pode ter assumido).
        HWND expected = hwnd;
        if (g_pressWatched.compare_exchange_strong(expected, nullptr))
            PostThreadMessageW(m_hookThreadId, kUnwatchPresses, 0, 0);
    }
}

QRect Shell::availableGeometry(QWindow *window) const
{
    QScreen *screen = window ? window->screen() : QGuiApplication::primaryScreen();
    return screen ? screen->availableGeometry() : QRect();
}

bool Shell::taskbarReservesSpace() const
{
    return m_taskbar.isActive() && !taskbar::isAutoHide();
}

void Shell::setMinimizeTarget(QQuickWindow *window, const QRectF &rect)
{
    if (window)
        m_minimizeTargets.insert(window, rect);
}

bool Shell::minimizeRect(HWND target, RECT *rc) const
{
    const HMONITOR mon = MonitorFromWindow(target, MONITOR_DEFAULTTONEAREST);
    for (const QPointer<QQuickWindow> &w : m_windows) {
        if (!w || !w->isVisible() || MonitorFromWindow(hwndOf(w), MONITOR_DEFAULTTONEAREST) != mon)
            continue;
        const auto it = m_minimizeTargets.constFind(w.data());
        if (it == m_minimizeTargets.constEnd() || it->isEmpty())
            return false;
        // A janela da ilha cobre o monitor: origem física dela + rect lógico
        // na escala daquele monitor.
        RECT win{};
        GetWindowRect(hwndOf(w), &win);
        const qreal dpr = w->devicePixelRatio();
        rc->left = win.left + qRound(it->left() * dpr);
        rc->top = win.top + qRound(it->top() * dpr);
        rc->right = win.left + qRound(it->right() * dpr);
        rc->bottom = win.top + qRound(it->bottom() * dpr);
        return true;
    }
    return false;
}

void Shell::openTaskbarSettings()
{
    launch::shellExecute(QStringLiteral("ms-settings:taskbar"));
}

QPoint Shell::cursorPos() const
{
    POINT p{};
    GetCursorPos(&p);
    return QPoint(p.x, p.y);
}

QPointF Shell::cursorIn(QQuickWindow *window) const
{
    if (!window)
        return {};
    POINT p{};
    GetCursorPos(&p);
    ScreenToClient(hwndOf(window), &p);
    const qreal dpr = window->devicePixelRatio();
    return QPointF(p.x / dpr, p.y / dpr);
}

bool Shell::releaseStuckAlt()
{
    if (!g_altDown || altReallyDown())
        return false;
    g_altDown = false;
    if (g_altHeldSent.exchange(false))
        emit altHeldChanged(false);
    return true;
}

QString Shell::primaryScreen() const
{
    QScreen *s = QGuiApplication::primaryScreen();
    return s ? s->name() : QString();
}

// Janela com ilha (sem a propriedade, conta como com): "Ilha em: só na
// principal" deixa as outras telas só com a moldura e os widgets.
static bool hasIsland(QQuickWindow *w)
{
    const QVariant v = w->property("hasIsland");
    return !v.isValid() || v.toBool();
}

bool Shell::isTargetWindow(QQuickWindow *window) const
{
    // A ilha do monitor onde está o mouse; sem ilha nesse monitor, a do
    // principal (ou a primeira).
    if (!window || !hasIsland(window))
        return false;
    POINT p{};
    GetCursorPos(&p);
    const HMONITOR mon = MonitorFromPoint(p, MONITOR_DEFAULTTOPRIMARY);
    const HMONITOR primary = MonitorFromPoint(POINT{0, 0}, MONITOR_DEFAULTTOPRIMARY);
    QQuickWindow *here = nullptr, *onPrimary = nullptr, *first = nullptr;
    for (QQuickWindow *w : std::as_const(m_windows)) {
        if (!w || !hasIsland(w))
            continue;
        const HMONITOR m = MonitorFromWindow(hwndOf(w), MONITOR_DEFAULTTONEAREST);
        if (!first)
            first = w;
        if (!here && m == mon)
            here = w;
        if (!onPrimary && m == primary)
            onPrimary = w;
    }
    return window == (here ? here : onPrimary ? onPrimary : first);
}

void Shell::requestSearch()
{
    QMetaObject::invokeMethod(this, &Shell::searchRequested, Qt::QueuedConnection);
}

void Shell::setInputRegion(QQuickWindow *window, const QRectF &insets, qreal radius, const QRectF &island,
                           const QVariantList &bubbles)
{
    if (!window)
        return;

    const QRect outer(QPoint(0, 0), window->size());
    const int l = qCeil(insets.x()), t = qCeil(insets.y()), rr = qCeil(insets.width()), b = qCeil(insets.height());
    const int r = qCeil(radius);
    const QRect inner = outer.adjusted(l, t, -rr, -b);
    // O buraco evita os quadrados dos cantos internos, que o shader preenche
    // com a curva da moldura (só onde os dois lados do canto têm moldura).
    QRegion hole(inner);
    const auto cut = [&](bool on, int x, int y) {
        if (on && r > 0)
            hole -= QRegion(x, y, r, r);
    };
    cut(l > 0 && t > 0, inner.left(), inner.top());
    cut(rr > 0 && t > 0, inner.right() - r + 1, inner.top());
    cut(l > 0 && b > 0, inner.left(), inner.bottom() - r + 1);
    cut(rr > 0 && b > 0, inner.right() - r + 1, inner.bottom() - r + 1);
    QRegion mask = QRegion(outer) - hole + QRegion(island.toAlignedRect());
    for (const QVariant &b : bubbles)
        mask += QRegion(b.toRectF().toAlignedRect());
    window->setMask(mask);
}

void Shell::setInteractive(QQuickWindow *window, bool on)
{
    if (!window)
        return;
    const HWND self = hwndOf(window);
    if (on) {
        const HWND fg = GetForegroundWindow();
        if (fg != self)
            m_previousForeground = fg;
        window->setFlag(Qt::WindowDoesNotAcceptFocus, false);
        SetWindowLongW(self, GWL_EXSTYLE, GetWindowLongW(self, GWL_EXSTYLE) & ~WS_EX_NOACTIVATE);

        // Mesmo truque da lista de apps: anexar à thread em foco libera a troca.
        const DWORD me = GetCurrentThreadId();
        const DWORD fgThread = GetWindowThreadProcessId(fg, nullptr);
        AttachThreadInput(me, fgThread, TRUE);
        SetForegroundWindow(self);
        SetFocus(self);
        AttachThreadInput(me, fgThread, FALSE);
        window->requestActivate();
        // Ativar sobe a ilha no topo e a moldura dela cobria o traço da dock
        // escondida (só voltava com o hover): as docks voltam para cima.
        raiseDocks();
    } else {
        window->setFlag(Qt::WindowDoesNotAcceptFocus, true);
        SetWindowLongW(self, GWL_EXSTYLE, GetWindowLongW(self, GWL_EXSTYLE) | WS_EX_NOACTIVATE);
        if (GetForegroundWindow() == self && m_previousForeground && IsWindow(m_previousForeground))
            SetForegroundWindow(m_previousForeground);
        m_previousForeground = nullptr;
    }
}

void Shell::handOffForeground()
{
    m_previousForeground = nullptr;
    // Apps do shell:AppsFolder abrem por outro processo (explorer, broker):
    // sem isso a janela nova pode nascer atrás, só piscando na barra.
    AllowSetForegroundWindow(ASFW_ANY);
}

bool Shell::autostart()
{
    if (m_autostart < 0)
        m_autostart = autostart::isEnabled() ? 1 : 0;
    return m_autostart == 1;
}

void Shell::setAutostart(bool on)
{
    if (on == autostart())
        return;
    if (autostart::setEnabled(on))
        m_autostart = on ? 1 : 0;
    emit autostartChanged();
}

bool Shell::elevated() const
{
    return launch::isElevated();
}

bool Shell::adminMode()
{
    if (m_adminMode < 0)
        m_adminMode = autostart::query().admin ? 1 : 0;
    return m_adminMode == 1;
}

void Shell::setAdminMode(bool on)
{
    if (on == adminMode() && on == elevated()) {
        emit adminModeChanged();
        return;
    }
    const QString exe = QDir::toNativeSeparators(QCoreApplication::applicationFilePath());
    const QString logon = autostart() ? QStringLiteral("1") : QStringLiteral("0");
    const QString pid = QString::number(GetCurrentProcessId());
    if (!on && elevated()) {
        // Já elevado: volta a tarefa ao normal aqui mesmo e reabre comum
        // (pelo Explorer), esperando esta cópia sair.
        if (autostart() ? autostart::write(true, false) : autostart::remove()) {
            m_adminMode = 0;
            if (launch::shellExecute(exe, QStringLiteral("--after ") + pid)) {
                quit();
                return;
            }
        }
        emit adminModeChanged();
        return;
    }
    // Ligar (ou desligar sem estar elevado): a tarefa elevada só se cria
    // como administrador. Uma cópia elevada (o Windows pergunta uma vez)
    // grava a tarefa, fecha esta e sobe pela tarefa.
    // O pedido do Windows (UAC) numa thread própria: o ShellExecuteEx roda
    // um laço de mensagens enquanto espera, a ilha recolhia no meio do
    // clique e o Qt derrubava o app (o botão sumia dentro do próprio clique).
    const std::wstring file = exe.toStdWString();
    const std::wstring args = (QStringLiteral("--admin-mode ") + (on ? QStringLiteral("on ") : QStringLiteral("off "))
                               + logon + u' ' + pid).toStdWString();
    QPointer<Shell> self(this);
    std::thread([self, file, args, on] {
        CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
        SHELLEXECUTEINFOW info{sizeof(info)};
        info.fMask = SEE_MASK_NOCLOSEPROCESS | SEE_MASK_NOASYNC;
        info.lpVerb = L"runas";
        info.lpFile = file.c_str();
        info.lpParameters = args.c_str();
        info.nShow = SW_HIDE;
        const bool started = ShellExecuteExW(&info) && info.hProcess;
        if (!started)
            qInfo() << "modo administrador: pedido recusado ou cancelado" << GetLastError();
        // Ligando, a cópia elevada fecha esta; desligando de fora, só troca
        // a tarefa e sai.
        if (started && !on)
            WaitForSingleObject(info.hProcess, 15000);
        if (info.hProcess)
            CloseHandle(info.hProcess);
        CoUninitialize();
        QMetaObject::invokeMethod(QCoreApplication::instance(), [self] {
            if (!self)
                return;
            self->m_adminMode = -1;
            emit self->adminModeChanged();
        }, Qt::QueuedConnection);
    }).detach();
}

void Shell::restoreSystem()
{
    m_taskbar.restore();
    m_borders.restore();
}

void Shell::quit()
{
    restoreSystem();
    // exit e não quit: o quit pede para fechar as janelas e a Config (o
    // WindowFrame) recusa para animar a saída; o Qt cancelava o quit e o
    // Tamashi ficava aberto sem barra nem bordas (o instalador desistia).
    QCoreApplication::exit(0);
}

void Shell::setTypeToSearch(QQuickWindow *window, bool on)
{
    if (on)
        m_typeToSearch.insert(window);
    else
        m_typeToSearch.remove(window);
    g_typeToSearch = !m_typeToSearch.isEmpty();
}

void Shell::restart()
{
    const QStringList args{QStringLiteral("--after"), QString::number(GetCurrentProcessId())};
    if (!QProcess::startDetached(QCoreApplication::applicationFilePath(), args))
        return;
    quit();
}

void Shell::handleHotkey(int id)
{
    if (id == ToggleIsland)
        requestToggleIsland();
    else if (id == Panic)
        quit();
}

void Shell::applyBorders()
{
    m_borders.setMode(Config::instance()->shell()
                          .value(QStringLiteral("windowBorders"), QStringLiteral("default")).toString());
}

void Shell::applyConfig()
{
    registerHotkeys();
    applyBorders();
    applyTaskbar();
}

void Shell::registerHotkeys()
{
    const bool winOpensIsland = Config::instance()->shell().value(QStringLiteral("hotkeys")).toMap()
                                    .value(QStringLiteral("winKey")).toString() == u"island";
    g_winTapOpensIsland = winOpensIsland;
    g_winTabOpensIsland = Config::instance()->shell().value(QStringLiteral("hotkeys")).toMap()
                              .value(QStringLiteral("winTab"), QStringLiteral("island")).toString() == u"island";
    g_altTabOpensIsland = Config::instance()->shell().value(QStringLiteral("hotkeys")).toMap()
                              .value(QStringLiteral("altTab"), QStringLiteral("island")).toString() == u"island";

    const QVariantMap keys = Config::instance()->shell().value(QStringLiteral("hotkeys")).toMap();
    const std::pair<int, QString> wanted[] = {
        {ToggleIsland, keys.value(QStringLiteral("toggleIsland"), QStringLiteral("Ctrl+Alt+Space")).toString()},
        {Panic, keys.value(QStringLiteral("panic"), QStringLiteral("Ctrl+Alt+Shift+T")).toString()},
    };
    bool missing = false;
    for (const auto &[id, text] : wanted) {
        if (m_hotkeys.value(id) == text)
            continue;
        if (m_hotkeys.remove(id))
            UnregisterHotKey(m_hotkeyWindow, id);
        UINT mods = 0, vk = 0;
        if (!parseHotkey(text, mods, vk)) {
            qWarning() << "shell: atalho inválido" << text;
        } else if (RegisterHotKey(m_hotkeyWindow, id, mods, vk)) {
            m_hotkeys.insert(id, text);
            if (m_hotkeyFailed.remove(id))
                qInfo() << "shell: atalho" << text << "registrado";
        } else {
            missing = true;
            const DWORD err = GetLastError();
            if (m_hotkeyFailed.value(id) != text)
                qWarning() << "shell: RegisterHotKey falhou" << text << "erro" << err
                           << "mods" << Qt::hex << mods << "vk" << vk;
            m_hotkeyFailed.insert(id, text);
        }
    }
    if (missing)
        m_hotkeyRetry.start();
    else
        m_hotkeyRetry.stop();
}

int Shell::thicknessPx(QQuickWindow *window) const
{
    // Px físicos: cada monitor com a sua escala.
    const qreal dpr = window ? window->devicePixelRatio() : 1.0;
    return qRound(Config::instance()->token(QStringLiteral("frame.thickness")).toReal() * dpr);
}
