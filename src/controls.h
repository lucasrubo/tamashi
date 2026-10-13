#pragma once

#include <QObject>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

#include <atomic>

struct IAudioEndpointVolume;
struct IMMDeviceEnumerator;
class VolumeCallback;
class DeviceCallback;

// Aba Controles: volume e mudo (Core Audio), brilho do monitor (DDC/CI) e os
// rádios Wi-Fi e Bluetooth (Windows.Devices.Radios). O que é lento (DDC/CI,
// rádios) roda fora da thread da interface.
class Controls : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(qreal volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY volumeChanged)
    Q_PROPERTY(QString outputName READ outputName NOTIFY deviceChanged)
    Q_PROPERTY(bool brightnessAvailable READ brightnessAvailable NOTIFY brightnessChanged)
    Q_PROPERTY(int brightness READ brightness WRITE setBrightness NOTIFY brightnessChanged)
    Q_PROPERTY(bool wifiAvailable READ wifiAvailable NOTIFY radiosChanged)
    Q_PROPERTY(bool wifiOn READ wifiOn WRITE setWifiOn NOTIFY radiosChanged)
    Q_PROPERTY(bool bluetoothAvailable READ bluetoothAvailable NOTIFY radiosChanged)
    Q_PROPERTY(bool bluetoothOn READ bluetoothOn WRITE setBluetoothOn NOTIFY radiosChanged)

public:
    explicit Controls(QObject *parent = nullptr);
    ~Controls() override;

    qreal volume() const { return m_volume; }
    bool muted() const { return m_muted; }
    QString outputName() const { return m_outputName; }
    void setVolume(qreal v);
    void setMuted(bool m);

    bool brightnessAvailable() const { return m_brightnessAvailable; }
    int brightness() const { return m_brightness; }
    void setBrightness(int percent);

    bool wifiAvailable() const { return m_wifiAvailable; }
    bool wifiOn() const { return m_wifiOn; }
    bool bluetoothAvailable() const { return m_bluetoothAvailable; }
    bool bluetoothOn() const { return m_bluetoothOn; }
    void setWifiOn(bool on);
    void setBluetoothOn(bool on);

    // Relê o que pode ter mudado por fora (ao abrir a aba).
    Q_INVOKABLE void refresh();

    // Chamados pelos callbacks do Core Audio (já na thread da interface).
    void onVolumeNotify(float volume, bool muted);
    void bindDefaultDevice();

signals:
    void volumeChanged();
    void deviceChanged();
    void brightnessChanged();
    void radiosChanged();

private:
    void readBrightness();
    void applyBrightness();
    void readRadios();
    void setRadio(int kind, bool on);

    IMMDeviceEnumerator *m_enumerator = nullptr;
    IAudioEndpointVolume *m_endpoint = nullptr;
    VolumeCallback *m_volumeCallback = nullptr;
    DeviceCallback *m_deviceCallback = nullptr;
    qreal m_volume = 0;
    bool m_muted = false;
    QString m_outputName;

    bool m_brightnessAvailable = false;
    int m_brightness = 0;
    int m_pendingBrightness = -1;
    QTimer m_brightnessDebounce;
    std::atomic<bool> m_brightnessBusy{false};

    bool m_wifiAvailable = false;
    bool m_wifiOn = false;
    bool m_bluetoothAvailable = false;
    bool m_bluetoothOn = false;
};
