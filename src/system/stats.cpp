#include "stats.h"

#include <windows.h>

namespace {

quint64 ticks(const FILETIME &t)
{
    return (quint64(t.dwHighDateTime) << 32) | t.dwLowDateTime;
}

} // namespace

SystemStats::SystemStats(QObject *parent)
    : QObject(parent)
{
    m_timer.setInterval(2000);
    m_timer.callOnTimeout(this, &SystemStats::sample);
}

void SystemStats::setActive(bool active)
{
    if (active == m_active)
        return;
    m_active = active;
    emit activeChanged();
    updateRunning();
}

void SystemStats::hold(QObject *who, bool on)
{
    if (!who || m_holders.contains(who) == on)
        return;
    if (on) {
        m_holders.insert(who);
        // Leitor apagado sem soltar: sai sozinho.
        connect(who, &QObject::destroyed, this, [this, who] {
            m_holders.remove(who);
            updateRunning();
        });
    } else {
        m_holders.remove(who);
        disconnect(who, &QObject::destroyed, this, nullptr);
    }
    updateRunning();
}

void SystemStats::updateRunning()
{
    const bool run = m_active || !m_holders.isEmpty();
    if (run == m_timer.isActive())
        return;
    if (run) {
        // A primeira leitura de CPU só guarda a base; a segunda já mede.
        m_total = 0;
        sample();
        m_timer.start();
    } else {
        m_timer.stop();
    }
}

void SystemStats::sample()
{
    FILETIME idle, kernel, user;
    if (GetSystemTimes(&idle, &kernel, &user)) {
        // kernel já inclui o tempo ocioso.
        const quint64 i = ticks(idle), total = ticks(kernel) + ticks(user);
        if (m_total != 0 && total > m_total)
            m_cpu = qBound(0.0, 1.0 - qreal(i - m_idle) / qreal(total - m_total), 1.0);
        m_idle = i;
        m_total = total;
    }

    MEMORYSTATUSEX mem{};
    mem.dwLength = sizeof(mem);
    if (GlobalMemoryStatusEx(&mem))
        m_ram = mem.dwMemoryLoad / 100.0;

    SYSTEM_POWER_STATUS power{};
    if (GetSystemPowerStatus(&power)) {
        const bool none = (power.BatteryFlag & 128) || power.BatteryLifePercent == 255;
        m_battery = none ? -1 : int(power.BatteryLifePercent);
        m_charging = power.ACLineStatus == 1;
    }
    emit changed();
}
