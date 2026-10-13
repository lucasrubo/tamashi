#include "watchdog.h"
#include "taskbar.h"

#include <cstdlib>
#include <vector>
#include <windows.h>

int runWatchdog(int argc, char *argv[])
{
    if (argc < 4)
        return 2;

    const DWORD pid = static_cast<DWORD>(std::strtoul(argv[2], nullptr, 10));
    const bool origAutoHide = std::atoi(argv[3]) != 0;
    std::vector<HWND> bars;
    for (int i = 4; i < argc; ++i)
        bars.push_back(reinterpret_cast<HWND>(static_cast<quintptr>(std::strtoull(argv[i], nullptr, 10))));

    HANDLE shell = OpenProcess(SYNCHRONIZE, FALSE, pid);
    if (!shell)
        return 3;
    WaitForSingleObject(shell, INFINITE);
    CloseHandle(shell);

    // Idempotente: numa saída normal o shell já restaurou e isto não muda nada.
    taskbar::removeAppBars(bars);
    taskbar::setAutoHide(origAutoHide);
    taskbar::setVisible(true);
    taskbar::forgetOriginalAutoHide();
    return 0;
}
