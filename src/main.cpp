#include "appiconprovider.h"
#include "autostart.h"
#include "config.h"
#include "shell.h"
#include "mediaservice.h"
#include "trayhost.h"
#include "watchdog.h"

#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QTimer>

#include <windows.h>

int main(int argc, char *argv[])
{
    if (argc >= 2 && qstrcmp(argv[1], "--watchdog") == 0)
        return runWatchdog(argc, argv);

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
