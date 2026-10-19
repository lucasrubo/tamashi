#pragma once

#include <QObject>
#include <QTimer>
#include <QVariant>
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
    Q_PROPERTY(bool airplaneOn READ airplaneOn WRITE setAirplaneOn NOTIFY radiosChanged)
    Q_PROPERTY(bool hotspotAvailable READ hotspotAvailable NOTIFY radiosChanged)
    Q_PROPERTY(bool hotspotOn READ hotspotOn WRITE setHotspotOn NOTIFY radiosChanged)
    // Economia de energia ligada (só leitura: liga pelas Configurações).
    Q_PROPERTY(bool energySaverOn READ energySaverOn NOTIFY radiosChanged)
    // Saídas de som ativas: [{ id, name, current }].
    Q_PROPERTY(QVariantList outputs READ outputs NOTIFY outputsChanged)
    // Redes: [{ id, name, detail, wifi, connected, secured, bars, busy }].
    Q_PROPERTY(QVariantList networks READ networks NOTIFY networksChanged)
    // Conexão com a internet agora ("" = sem internet).
    Q_PROPERTY(QString networkName READ networkName NOTIFY networksChanged)
    Q_PROPERTY(bool networkWifi READ networkWifi NOTIFY networksChanged)
    Q_PROPERTY(bool scanning READ scanning NOTIFY networksChanged)
    // Aparelhos Bluetooth pareados: [{ id, name, connected, audio, busy }].
    Q_PROPERTY(QVariantList bluetoothDevices READ bluetoothDevices NOTIFY bluetoothDevicesChanged)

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
    bool airplaneOn() const { return m_airplaneOn; }
    void setAirplaneOn(bool on);
    bool hotspotAvailable() const { return m_hotspotAvailable; }
    bool hotspotOn() const { return m_hotspotOn; }
    void setHotspotOn(bool on);
    bool energySaverOn() const { return m_energySaverOn; }

    // Abre um painel do Windows pelo atalho dele, como se a pessoa
    // apertasse: "cast" (Win+K), "project" (Win+P), "captions" (Win+Ctrl+L).
    Q_INVOKABLE void shortcut(const QString &which);

    QVariantList outputs() const { return m_outputs; }
    // Troca a saída padrão (som, multimídia e comunicação de uma vez).
    Q_INVOKABLE void setOutput(const QString &id);

    QVariantList networks() const;
    QString networkName() const { return m_networkName; }
    bool networkWifi() const { return m_networkWifi; }
    bool scanning() const { return m_scanning; }
    // scan = busca redes Wi-Fi de novo (ao abrir a lista).
    Q_INVOKABLE void refreshNetworks(bool scan);
    // Wi-Fi: conecta (ou desconecta, se já conectada). Ethernet abre as
    // Configurações. Rede protegida nova abre o painel de redes do Windows.
    Q_INVOKABLE void toggleNetwork(const QString &id);

    QVariantList bluetoothDevices() const;
    Q_INVOKABLE void refreshBluetooth();
    // Fone e caixa: conecta ou desconecta. Os outros abrem as Configurações.
    Q_INVOKABLE void setBluetoothConnected(const QString &id, bool connect);

    // Relê o que pode ter mudado por fora (ao abrir a aba).
    Q_INVOKABLE void refresh();

    // Chamado pelo callback do Core Audio quando entra ou sai uma saída.
    void readOutputs();

    // Chamados pelos callbacks do Core Audio (já na thread da interface).
    void onVolumeNotify(float volume, bool muted);
    void bindDefaultDevice();

signals:
    void volumeChanged();
    void deviceChanged();
    void brightnessChanged();
    void radiosChanged();
    void outputsChanged();
    void bluetoothDevicesChanged();
    void networksChanged();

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
    bool m_airplaneOn = false;
    bool m_hotspotAvailable = false;
    bool m_hotspotOn = false;
    bool m_energySaverOn = false;
    // Mudado agora pela aba: a leitura que já estava a caminho não desfaz.
    qint64 m_airplaneSetAt = 0;
    qint64 m_hotspotSetAt = 0;

    QVariantList m_outputs;
    struct BtEntry { QString id; QString name; bool connected; bool audio; };
    QList<BtEntry> m_btDevices;
    // Aparelho conectando ou desconectando agora ("" = nenhum).
    QString m_btBusy;

    struct NetEntry { QString id; QString name; QString detail; bool wifi; bool connected; bool secured; int bars; };
    QList<NetEntry> m_networks;
    QString m_networkName;
    bool m_networkWifi = false;
    bool m_scanning = false;
    QString m_netBusy;
};
