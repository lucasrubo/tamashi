#include "hardware.h"

#include <windows.h>
#include <highlevelmonitorconfigurationapi.h>
#include <physicalmonitorenumerationapi.h>

#include <winrt/Windows.Devices.Radios.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>

#include <vector>

namespace wr = winrt::Windows::Devices::Radios;

namespace {

// Monitores físicos do monitor principal (um HMONITOR pode ter vários).
struct PhysicalMonitors {
    std::vector<PHYSICAL_MONITOR> list;
    PhysicalMonitors()
    {
        const HMONITOR mon = MonitorFromPoint({0, 0}, MONITOR_DEFAULTTOPRIMARY);
        DWORD count = 0;
        if (!GetNumberOfPhysicalMonitorsFromHMONITOR(mon, &count) || count == 0)
            return;
        list.resize(count);
        if (!GetPhysicalMonitorsFromHMONITOR(mon, count, list.data()))
            list.clear();
    }
    ~PhysicalMonitors()
    {
        if (!list.empty())
            DestroyPhysicalMonitors(DWORD(list.size()), list.data());
    }
};

// Cada thread de trabalho entra no apartamento multi-thread do WinRT.
void ensureApartment()
{
    thread_local bool ready = false;
    if (!ready) {
        try {
            winrt::init_apartment(winrt::apartment_type::multi_threaded);
        } catch (...) {
            // Já inicializado com outro modelo: segue assim mesmo.
        }
        ready = true;
    }
}

} // namespace

namespace hardware {

bool readBrightness(int *percent)
{
    PhysicalMonitors monitors;
    for (const PHYSICAL_MONITOR &m : monitors.list) {
        DWORD min = 0, cur = 0, max = 0;
        if (GetMonitorBrightness(m.hPhysicalMonitor, &min, &cur, &max) && max > min) {
            *percent = int((cur - min) * 100 / (max - min));
            return true;
        }
    }
    return false;
}

bool writeBrightness(int percent)
{
    PhysicalMonitors monitors;
    bool ok = false;
    for (const PHYSICAL_MONITOR &m : monitors.list) {
        DWORD min = 0, cur = 0, max = 0;
        if (!GetMonitorBrightness(m.hPhysicalMonitor, &min, &cur, &max) || max <= min)
            continue;
        ok = SetMonitorBrightness(m.hPhysicalMonitor, min + (max - min) * DWORD(percent) / 100) || ok;
    }
    return ok;
}

Radios readRadios()
{
    ensureApartment();
    Radios out;
    try {
        if (wr::Radio::RequestAccessAsync().get() != wr::RadioAccessStatus::Allowed)
            return out;
        for (const wr::Radio &radio : wr::Radio::GetRadiosAsync().get()) {
            const bool on = radio.State() == wr::RadioState::On;
            if (radio.Kind() == wr::RadioKind::WiFi) {
                out.wifiAvailable = true;
                out.wifiOn = out.wifiOn || on;
            } else if (radio.Kind() == wr::RadioKind::Bluetooth) {
                out.bluetoothAvailable = true;
                out.bluetoothOn = out.bluetoothOn || on;
            }
        }
    } catch (...) {
    }
    return out;
}

bool setRadio(hardware::RadioKind kind, bool on)
{
    ensureApartment();
    const wr::RadioKind wanted = kind == hardware::WiFi ? wr::RadioKind::WiFi : wr::RadioKind::Bluetooth;
    bool ok = false;
    try {
        for (const wr::Radio &radio : wr::Radio::GetRadiosAsync().get()) {
            if (radio.Kind() == wanted)
                ok = radio.SetStateAsync(on ? wr::RadioState::On : wr::RadioState::Off).get()
                         == wr::RadioAccessStatus::Allowed
                     || ok;
        }
    } catch (...) {
    }
    return ok;
}

} // namespace hardware
