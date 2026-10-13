#pragma once

// Acesso a hardware sem Qt: este header é incluído por quem usa Qt, e a
// implementação (hardware.cpp) usa C++/WinRT, cujos headers brigam com os
// macros do Qt. Tudo aqui bloqueia: chame fora da thread da interface.
namespace hardware {

// Brilho do monitor principal por DDC/CI, em 0..100. false = sem suporte.
bool readBrightness(int *percent);
bool writeBrightness(int percent);

struct Radios {
    bool wifiAvailable = false;
    bool wifiOn = false;
    bool bluetoothAvailable = false;
    bool bluetoothOn = false;
};

enum RadioKind { WiFi = 1, Bluetooth = 2 };

Radios readRadios();
bool setRadio(RadioKind kind, bool on);

} // namespace hardware
