#include "watchdog.h"
#include "borders.h"
#include "diag/diag.h"
#include "taskbar.h"

#include <QCoreApplication>
#include <QString>
#include <QTimer>

#include <cstdlib>
#include <windows.h>

int runWatchdog(int argc, char *argv[])
{
    if (argc < 3)
        return 2;

    const DWORD pid = static_cast<DWORD>(std::strtoul(argv[2], nullptr, 10));
    HANDLE shell = OpenProcess(SYNCHRONIZE | PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
    if (!shell)
        return 3;
    WaitForSingleObject(shell, INFINITE);
    DWORD exitCode = 0;
    GetExitCodeProcess(shell, &exitCode);
    FILETIME created{}, exited{}, kernel{}, user{};
    GetProcessTimes(shell, &created, &exited, &kernel, &user);
    CloseHandle(shell);

    // Numa saída normal o shell já limpou o QSettings e nada disto age.
    // --no-restore: vigiando o --crash-test, que não mexeu em nada (e o
    // QSettings é do Tamashi de verdade, que segue aberto).
    if (!(argc >= 4 && qstrcmp(argv[3], "--no-restore") == 0)) {
        taskbar::restoreFromSettings();
        WindowBorders::restoreFromSettings();
    }

    // Caiu: o relatório vai para a pasta de saída e tenta subir já (sem
    // internet, o Tamashi manda na próxima vez que abrir).
    const auto ms = [](const FILETIME &t) {
        const qint64 ticks = (qint64(t.dwHighDateTime) << 32) | t.dwLowDateTime;
        return ticks / 10000 - 11644473600000LL;
    };
    if (!diag::collectCrash(exitCode, ms(created), ms(exited)))
        return 0;
    QCoreApplication app(argc, argv);
    diag::Uploader uploader;
    uploader.runOnce(false, [] { QCoreApplication::quit(); });
    QTimer::singleShot(30000, &app, [] { QCoreApplication::quit(); });
    return app.exec();
}

void spawnWatchdog(bool restore)
{
    wchar_t exe[MAX_PATH];
    GetModuleFileNameW(nullptr, exe, MAX_PATH);
    std::wstring line = QStringLiteral("\"%1\" --watchdog %2%3")
                            .arg(QString::fromWCharArray(exe))
                            .arg(GetCurrentProcessId())
                            .arg(restore ? QString() : QStringLiteral(" --no-restore"))
                            .toStdWString();

    STARTUPINFOW si{sizeof(si)};
    PROCESS_INFORMATION pi{};
    if (CreateProcessW(nullptr, line.data(), nullptr, nullptr, FALSE,
                       CREATE_NO_WINDOW | DETACHED_PROCESS, nullptr, nullptr, &si, &pi)) {
        CloseHandle(pi.hThread);
        CloseHandle(pi.hProcess);
    }
}
