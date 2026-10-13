#include "power.h"

#include <QDebug>

#include <windows.h>
#include <powrprof.h>

namespace {

// Desligar e reiniciar exigem o privilégio de desligamento ligado no token.
bool enableShutdownPrivilege()
{
    HANDLE token = nullptr;
    if (!OpenProcessToken(GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, &token))
        return false;
    TOKEN_PRIVILEGES tp{};
    tp.PrivilegeCount = 1;
    tp.Privileges[0].Attributes = SE_PRIVILEGE_ENABLED;
    const bool ok = LookupPrivilegeValueW(nullptr, SE_SHUTDOWN_NAME, &tp.Privileges[0].Luid)
                    && AdjustTokenPrivileges(token, FALSE, &tp, 0, nullptr, nullptr)
                    && GetLastError() == ERROR_SUCCESS;
    CloseHandle(token);
    return ok;
}

void exitWindows(UINT flags)
{
    if (!enableShutdownPrivilege())
        qWarning() << "power: sem privilégio de desligamento";
    if (!ExitWindowsEx(flags, SHTDN_REASON_MAJOR_OTHER | SHTDN_REASON_FLAG_PLANNED))
        qWarning() << "power: ExitWindowsEx falhou" << GetLastError();
}

} // namespace

Power::Power(QObject *parent)
    : QObject(parent)
{
}

void Power::lock()
{
    LockWorkStation();
}

void Power::sleep()
{
    SetSuspendState(FALSE, FALSE, FALSE);
}

void Power::signOut()
{
    exitWindows(EWX_LOGOFF);
}

void Power::restart()
{
    exitWindows(EWX_REBOOT);
}

void Power::shutdown()
{
    // Igual ao menu Iniciar: desligamento híbrido (respeita a inicialização rápida).
    exitWindows(EWX_SHUTDOWN | EWX_POWEROFF | EWX_HYBRID_SHUTDOWN);
}
