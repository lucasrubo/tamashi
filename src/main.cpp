#include "appiconprovider.h"
#include "autostart.h"
#include "config.h"
#include "shell.h"
#include "mediaservice.h"
#include "trayhost.h"
#include "soul/soul_swarm.h"
#include "watchdog.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QTimer>

#include <windows.h>

#include <algorithm>
#include <cstdio>
#include <fcntl.h>
#include <io.h>
#include <cstdlib>
#include <cstring>

// --soul-dump <full|lite|tiny> <n>: os 12 floats das n primeiras partículas.
// O exe é WIN32; sem janela, a saída vai para o console de quem chamou.
static int soulDump(int argc, char *argv[])
{
    if (argc < 4)
        return 1;
    soul::Quality quality = soul::Quality::Full;
    if (strcmp(argv[2], "lite") == 0) quality = soul::Quality::Lite;
    else if (strcmp(argv[2], "tiny") == 0) quality = soul::Quality::Tiny;
    else if (strcmp(argv[2], "full") != 0) return 1;
    // Com a saída redirecionada (arquivo ou pipe) ela já vale; só sem isso vai ao console.
    const HANDLE out = GetStdHandle(STD_OUTPUT_HANDLE);
    const bool redirected = out && out != INVALID_HANDLE_VALUE
        && GetFileType(out) != FILE_TYPE_CHAR && GetFileType(out) != FILE_TYPE_UNKNOWN;
    if (redirected) {
        const int fd = _open_osfhandle(intptr_t(out), 0);
        if (fd >= 0)
            _dup2(fd, 1);
    } else if (AttachConsole(ATTACH_PARENT_PROCESS)) {
        freopen("CONOUT$", "w", stdout);
    }
    const soul::Swarm swarm = soul::buildAvatarSwarm(quality);
    const int n = std::min(atoi(argv[3]), swarm.count);
    for (int i = 0; i < n; ++i) {
        const float *rand = &swarm.rand[i * 4], *meta = &swarm.meta[i * 4], *fly = &swarm.fly[i * 4];
        const float *groups[3] = {rand, meta, fly};
        for (int g = 0; g < 3; ++g)
            for (int k = 0; k < 4; ++k)
                printf("%s%.9g", g || k ? " " : "", groups[g][k]);
        printf("\n");
    }
    fflush(stdout);
    return 0;
}

int main(int argc, char *argv[])
{
    if (argc >= 2 && qstrcmp(argv[1], "--watchdog") == 0)
        return runWatchdog(argc, argv);

    if (argc >= 2 && qstrcmp(argv[1], "--soul-dump") == 0)
        return soulDump(argc, argv);

    // Comandos do instalador.
    // --quit: fecha a cópia aberta pelo mesmo caminho do atalho de pânico
    // (devolve barra e bordas), antes de atualizar ou desinstalar.
    if (argc >= 2 && qstrcmp(argv[1], "--quit") == 0) {
        const HWND hotkeys = FindWindowExW(HWND_MESSAGE, nullptr, L"TamashiHotkeys", nullptr);
        if (hotkeys) {
            DWORD pid = 0;
            GetWindowThreadProcessId(hotkeys, &pid);
            PostMessageW(hotkeys, WM_HOTKEY, 2, 0);
            if (HANDLE p = OpenProcess(SYNCHRONIZE, FALSE, pid)) {
                WaitForSingleObject(p, 5000);
                CloseHandle(p);
            }
        }
        return 0;
    }
    // --autostart on|off: liga ou desliga o Iniciar com o Windows.
    if (argc >= 3 && qstrcmp(argv[1], "--autostart") == 0) {
        QCoreApplication app(argc, argv);
        return autostart::setEnabled(qstrcmp(argv[2], "on") == 0) ? 0 : 1;
    }

    // --after <pid>: reinício pela Config. Espera a cópia antiga terminar de
    // devolver a barra e soltar o mutex, e segue a subida normal.
    if (argc >= 3 && qstrcmp(argv[1], "--after") == 0) {
        if (HANDLE old = OpenProcess(SYNCHRONIZE, FALSE, DWORD(strtoul(argv[2], nullptr, 10)))) {
            WaitForSingleObject(old, 15000);
            CloseHandle(old);
        }
    }

    // Duas instâncias brigariam pela barra e pelas AppBars.
    HANDLE single = CreateMutexW(nullptr, TRUE, L"Local\\TamashiShell");
    if (GetLastError() == ERROR_ALREADY_EXISTS)
        return 0;

    // Na subida (logon) disputa CPU com tudo que inicia junto; prioridade
    // acima do normal até a moldura estar de pé, depois volta ao normal.
    SetPriorityClass(GetCurrentProcess(), ABOVE_NORMAL_PRIORITY_CLASS);

    QQuickWindow::setDefaultAlphaBuffer(true);
    QGuiApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("Tamashi"));
    QCoreApplication::setApplicationName(QStringLiteral("Tamashi"));

    Config config(nullptr);
    Shell shell(nullptr);
    TrayHost tray(nullptr);
    MediaService media(nullptr);
    spawnWatchdog();

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("appicon"), new AppIconProvider);
    engine.addImageProvider(QStringLiteral("trayicon"), new TrayIconProvider);
    engine.addImageProvider(QStringLiteral("mediacover"), new MediaCoverProvider);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    QObject::connect(&app, &QCoreApplication::aboutToQuit, &shell, &Shell::restoreSystem);
    engine.loadFromModule("Tamashi", "Main");

    QTimer::singleShot(15000, [] { SetPriorityClass(GetCurrentProcess(), NORMAL_PRIORITY_CLASS); });

    const int code = app.exec();
    CloseHandle(single);
    return code;
}
