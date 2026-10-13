#include "watchdog.h"
#include "borders.h"
#include "taskbar.h"

#include <QString>

#include <cstdlib>
#include <windows.h>

int runWatchdog(int argc, char *argv[])
{
    if (argc < 3)
        return 2;

    const DWORD pid = static_cast<DWORD>(std::strtoul(argv[2], nullptr, 10));
    HANDLE shell = OpenProcess(SYNCHRONIZE, FALSE, pid);
    if (!shell)
        return 3;
    WaitForSingleObject(shell, INFINITE);
    CloseHandle(shell);

    // Numa saída normal o shell já limpou o QSettings e nada disto age.
    taskbar::restoreFromSettings();
    WindowBorders::restoreFromSettings();
    return 0;
}

void spawnWatchdog()
{
    wchar_t exe[MAX_PATH];
    GetModuleFileNameW(nullptr, exe, MAX_PATH);
    std::wstring line = QStringLiteral("\"%1\" --watchdog %2")
                            .arg(QString::fromWCharArray(exe))
                            .arg(GetCurrentProcessId())
                            .toStdWString();

    STARTUPINFOW si{sizeof(si)};
    PROCESS_INFORMATION pi{};
    if (CreateProcessW(nullptr, line.data(), nullptr, nullptr, FALSE,
                       CREATE_NO_WINDOW | DETACHED_PROCESS, nullptr, nullptr, &si, &pi)) {
        CloseHandle(pi.hThread);
        CloseHandle(pi.hProcess);
    }
}
