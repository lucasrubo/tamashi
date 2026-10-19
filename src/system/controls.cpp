#include "controls.h"
#include "hardware.h"

#include <QCoreApplication>
#include <QDesktopServices>
#include <QPointer>
#include <QUrl>

#include <algorithm>
#include <thread>

#include <windows.h>
#include <endpointvolume.h>
#include <mmdeviceapi.h>
#include <propsys.h>

namespace {

// PKEY_Device_FriendlyName, sem depender de INITGUID/devpkey.h
const PROPERTYKEY kDeviceFriendlyName = {{0xa45c254e, 0xdf1c, 0x4efd, {0x80, 0x20, 0x67, 0xd1, 0x46, 0xa8, 0x50, 0xe0}}, 14};

// Trocar a saÃ­da padrÃ£o nÃ£o tem API pÃºblica: o Windows usa esta interface
// interna (a mesma do EarTrumpet e do SoundSwitch). SÃ³ SetDefaultEndpoint Ã©
// chamado; os outros mÃ©todos estÃ£o aqui para a ordem da vtable.
struct __declspec(uuid("f8679f50-850a-41cf-9c72-430f290290c8")) IPolicyConfig : IUnknown
{
    virtual HRESULT STDMETHODCALLTYPE GetMixFormat(PCWSTR, void **) = 0;
    virtual HRESULT STDMETHODCALLTYPE GetDeviceFormat(PCWSTR, INT, void **) = 0;
    virtual HRESULT STDMETHODCALLTYPE ResetDeviceFormat(PCWSTR) = 0;
    virtual HRESULT STDMETHODCALLTYPE SetDeviceFormat(PCWSTR, void *, void *) = 0;
    virtual HRESULT STDMETHODCALLTYPE GetProcessingPeriod(PCWSTR, INT, PINT64, PINT64) = 0;
    virtual HRESULT STDMETHODCALLTYPE SetProcessingPeriod(PCWSTR, PINT64) = 0;
    virtual HRESULT STDMETHODCALLTYPE GetShareMode(PCWSTR, void *) = 0;
    virtual HRESULT STDMETHODCALLTYPE SetShareMode(PCWSTR, void *) = 0;
    virtual HRESULT STDMETHODCALLTYPE GetPropertyValue(PCWSTR, const PROPERTYKEY &, PROPVARIANT *) = 0;
    virtual HRESULT STDMETHODCALLTYPE SetPropertyValue(PCWSTR, const PROPERTYKEY &, PROPVARIANT *) = 0;
    virtual HRESULT STDMETHODCALLTYPE SetDefaultEndpoint(PCWSTR deviceId, ERole role) = 0;
    virtual HRESULT STDMETHODCALLTYPE SetEndpointVisibility(PCWSTR, INT) = 0;
};
const CLSID kPolicyConfigClient = {0x870af99c, 0x171d, 0x4f9e, {0xaf, 0x0d, 0xe6, 0x3d, 0xf4, 0x0c, 0x2b, 0xc9}};

QString friendlyName(IMMDevice *device)
{
    QString out;
    IPropertyStore *props = nullptr;
    if (SUCCEEDED(device->OpenPropertyStore(STGM_READ, &props))) {
        PROPVARIANT name;
        PropVariantInit(&name);
        if (SUCCEEDED(props->GetValue(kDeviceFriendlyName, &name)) && name.vt == VT_LPWSTR)
            out = QString::fromWCharArray(name.pwszVal);
        PropVariantClear(&name);
        props->Release();
    }
    return out;
}

QString deviceId(IMMDevice *device)
{
    LPWSTR id = nullptr;
    if (FAILED(device->GetId(&id)))
        return {};
    const QString out = QString::fromWCharArray(id);
    CoTaskMemFree(id);
    return out;
}

// Roda fn numa thread prÃ³pria e entrega o resultado na thread da interface.
// Threads prÃ³prias (e nÃ£o o pool do Qt): o WinRT precisa do apartamento
// intacto, e outras tarefas do pool fazem CoUninitialize.
template <typename Work, typename Done>
void offThread(Controls *self, Work work, Done done)
{
    QPointer<Controls> guard(self);
    std::thread([guard, work, done] {
        auto result = work();
        QMetaObject::invokeMethod(QCoreApplication::instance(), [guard, result, done] {
            if (guard)
                done(result);
        }, Qt::QueuedConnection);
    }).detach();
}

} // namespace

// Avisos do Core Audio chegam em threads do sistema; repassamos para a
// thread da interface.
class VolumeCallback : public IAudioEndpointVolumeCallback
{
public:
    explicit VolumeCallback(Controls *owner) : m_owner(owner) {}

    ULONG STDMETHODCALLTYPE AddRef() override { return InterlockedIncrement(&m_refs); }
    ULONG STDMETHODCALLTYPE Release() override
    {
        const ULONG refs = InterlockedDecrement(&m_refs);
        if (refs == 0)
            delete this;
        return refs;
    }
    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID riid, void **out) override
    {
        if (riid == __uuidof(IUnknown) || riid == __uuidof(IAudioEndpointVolumeCallback)) {
            *out = static_cast<IAudioEndpointVolumeCallback *>(this);
            AddRef();
            return S_OK;
        }
        *out = nullptr;
        return E_NOINTERFACE;
    }
    HRESULT STDMETHODCALLTYPE OnNotify(PAUDIO_VOLUME_NOTIFICATION_DATA data) override
    {
        const float volume = data->fMasterVolume;
        const bool muted = data->bMuted;
        QPointer<Controls> owner = m_owner;
        QMetaObject::invokeMethod(QCoreApplication::instance(), [owner, volume, muted] {
            if (owner)
                owner->onVolumeNotify(volume, muted);
        }, Qt::QueuedConnection);
        return S_OK;
    }

private:
    QPointer<Controls> m_owner;
    ULONG m_refs = 1;
};

class DeviceCallback : public IMMNotificationClient
{
public:
    explicit DeviceCallback(Controls *owner) : m_owner(owner) {}

    ULONG STDMETHODCALLTYPE AddRef() override { return InterlockedIncrement(&m_refs); }
    ULONG STDMETHODCALLTYPE Release() override
    {
        const ULONG refs = InterlockedDecrement(&m_refs);
        if (refs == 0)
            delete this;
        return refs;
    }
    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID riid, void **out) override
    {
        if (riid == __uuidof(IUnknown) || riid == __uuidof(IMMNotificationClient)) {
            *out = static_cast<IMMNotificationClient *>(this);
            AddRef();
            return S_OK;
        }
        *out = nullptr;
        return E_NOINTERFACE;
    }
    // Trocou a saÃ­da padrÃ£o (fone, caixa, HDMI): religa no novo dispositivo.
    HRESULT STDMETHODCALLTYPE OnDefaultDeviceChanged(EDataFlow flow, ERole role, LPCWSTR) override
    {
        if (flow == eRender && role == eConsole) {
            QPointer<Controls> owner = m_owner;
            QMetaObject::invokeMethod(QCoreApplication::instance(), [owner] {
                if (owner)
                    owner->bindDefaultDevice();
            }, Qt::QueuedConnection);
        }
        return S_OK;
    }
    // Fone plugado, Bluetooth conectado...: a lista de saÃ­das muda.
    HRESULT STDMETHODCALLTYPE OnDeviceStateChanged(LPCWSTR, DWORD) override { outputsChanged(); return S_OK; }
    HRESULT STDMETHODCALLTYPE OnDeviceAdded(LPCWSTR) override { outputsChanged(); return S_OK; }
    HRESULT STDMETHODCALLTYPE OnDeviceRemoved(LPCWSTR) override { outputsChanged(); return S_OK; }
    HRESULT STDMETHODCALLTYPE OnPropertyValueChanged(LPCWSTR, const PROPERTYKEY) override { return S_OK; }

private:
    void outputsChanged()
    {
        QPointer<Controls> owner = m_owner;
        QMetaObject::invokeMethod(QCoreApplication::instance(), [owner] {
            if (owner)
                owner->readOutputs();
        }, Qt::QueuedConnection);
    }

    QPointer<Controls> m_owner;
    ULONG m_refs = 1;
};

Controls::Controls(QObject *parent)
    : QObject(parent)
{
    if (SUCCEEDED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
                                   __uuidof(IMMDeviceEnumerator), reinterpret_cast<void **>(&m_enumerator)))) {
        m_deviceCallback = new DeviceCallback(this);
        m_enumerator->RegisterEndpointNotificationCallback(m_deviceCallback);
    }
    bindDefaultDevice();

    // O slider manda dezenas de valores por segundo; o DDC/CI Ã© lento.
    m_brightnessDebounce.setSingleShot(true);
    m_brightnessDebounce.setInterval(60);
    connect(&m_brightnessDebounce, &QTimer::timeout, this, &Controls::applyBrightness);

    refresh();
}

Controls::~Controls()
{
    if (m_endpoint) {
        m_endpoint->UnregisterControlChangeNotify(m_volumeCallback);
        m_endpoint->Release();
    }
    if (m_volumeCallback)
        m_volumeCallback->Release();
    if (m_enumerator) {
        m_enumerator->UnregisterEndpointNotificationCallback(m_deviceCallback);
        m_enumerator->Release();
    }
    if (m_deviceCallback)
        m_deviceCallback->Release();
}

void Controls::bindDefaultDevice()
{
    if (m_endpoint) {
        m_endpoint->UnregisterControlChangeNotify(m_volumeCallback);
        m_endpoint->Release();
        m_endpoint = nullptr;
    }
    if (!m_enumerator)
        return;

    IMMDevice *device = nullptr;
    if (FAILED(m_enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device)))
        return;

    m_outputName = friendlyName(device);

    if (SUCCEEDED(device->Activate(__uuidof(IAudioEndpointVolume), CLSCTX_ALL, nullptr,
                                   reinterpret_cast<void **>(&m_endpoint)))) {
        if (!m_volumeCallback)
            m_volumeCallback = new VolumeCallback(this);
        m_endpoint->RegisterControlChangeNotify(m_volumeCallback);
        float level = 0;
        BOOL mute = FALSE;
        m_endpoint->GetMasterVolumeLevelScalar(&level);
        m_endpoint->GetMute(&mute);
        onVolumeNotify(level, mute);
    }
    device->Release();
    emit deviceChanged();
    readOutputs();
}

void Controls::readOutputs()
{
    QVariantList list;
    if (m_enumerator) {
        QString current;
        IMMDevice *def = nullptr;
        if (SUCCEEDED(m_enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &def))) {
            current = deviceId(def);
            def->Release();
        }
        IMMDeviceCollection *all = nullptr;
        if (SUCCEEDED(m_enumerator->EnumAudioEndpoints(eRender, DEVICE_STATE_ACTIVE, &all))) {
            UINT count = 0;
            all->GetCount(&count);
            for (UINT i = 0; i < count; ++i) {
                IMMDevice *device = nullptr;
                if (FAILED(all->Item(i, &device)))
                    continue;
                const QString id = deviceId(device);
                list.append(QVariantMap{{QStringLiteral("id"), id},
                                        {QStringLiteral("name"), friendlyName(device)},
                                        {QStringLiteral("current"), id == current}});
                device->Release();
            }
            all->Release();
        }
    }
    if (list == m_outputs)
        return;
    m_outputs = list;
    emit outputsChanged();
}

void Controls::setOutput(const QString &id)
{
    IPolicyConfig *policy = nullptr;
    if (FAILED(CoCreateInstance(kPolicyConfigClient, nullptr, CLSCTX_ALL, __uuidof(IPolicyConfig),
                                reinterpret_cast<void **>(&policy))))
        return;
    const std::wstring wid = id.toStdWString();
    for (ERole role : {eConsole, eMultimedia, eCommunications})
        policy->SetDefaultEndpoint(wid.c_str(), role);
    policy->Release();
    // O OnDefaultDeviceChanged religa o volume e relÃª a lista.
}

QVariantList Controls::networks() const
{
    QVariantList list;
    for (const NetEntry &n : m_networks)
        list.append(QVariantMap{{QStringLiteral("id"), n.id},
                                {QStringLiteral("name"), n.name},
                                {QStringLiteral("detail"), n.detail},
                                {QStringLiteral("wifi"), n.wifi},
                                {QStringLiteral("connected"), n.connected},
                                {QStringLiteral("secured"), n.secured},
                                {QStringLiteral("bars"), n.bars},
                                {QStringLiteral("busy"), n.id == m_netBusy}});
    return list;
}

void Controls::refreshNetworks(bool scan)
{
    if (scan) {
        m_scanning = true;
        emit networksChanged();
    }
    struct Result { std::vector<hardware::Network> list; std::wstring internet; bool wifi = false; };
    offThread(this, [scan] {
        Result r;
        r.list = hardware::listNetworks(scan);
        r.internet = hardware::internetName(&r.wifi);
        return r;
    }, [this, scan](Result r) {
        m_networks.clear();
        for (const hardware::Network &n : r.list)
            m_networks.append({QString::fromStdWString(n.id), QString::fromStdWString(n.name),
                               QString::fromStdWString(n.detail), n.wifi, n.connected, n.secured, n.bars});
        m_networkName = QString::fromStdWString(r.internet);
        m_networkWifi = r.wifi;
        if (scan)
            m_scanning = false;
        emit networksChanged();
    });
}

void Controls::toggleNetwork(const QString &id)
{
    if (id.startsWith(QLatin1String("eth:"))) {
        QDesktopServices::openUrl(QUrl(QStringLiteral("ms-settings:network-ethernet")));
        return;
    }
    if (!m_netBusy.isEmpty())
        return;
    bool connected = false;
    for (const NetEntry &n : m_networks)
        if (n.id == id)
            connected = n.connected;
    m_netBusy = id;
    emit networksChanged();
    const std::wstring ssid = id.mid(5).toStdWString();
    offThread(this, [ssid, connected] {
        if (connected) {
            hardware::disconnectWifi();
            return hardware::WifiResult::Connected;
        }
        return hardware::connectWifi(ssid);
    }, [this](hardware::WifiResult r) {
        m_netBusy.clear();
        if (r == hardware::WifiResult::NeedsPassword)
            QDesktopServices::openUrl(QUrl(QStringLiteral("ms-availablenetworks:")));
        refreshNetworks(false);
    });
}

QVariantList Controls::bluetoothDevices() const
{
    QVariantList list;
    for (const BtEntry &d : m_btDevices)
        list.append(QVariantMap{{QStringLiteral("id"), d.id},
                                {QStringLiteral("name"), d.name},
                                {QStringLiteral("connected"), d.connected},
                                {QStringLiteral("audio"), d.audio},
                                {QStringLiteral("busy"), d.id == m_btBusy}});
    return list;
}

void Controls::refreshBluetooth()
{
    offThread(this, [] { return hardware::listBluetooth(); }, [this](std::vector<hardware::BtDevice> found) {
        m_btDevices.clear();
        for (const hardware::BtDevice &d : found)
            m_btDevices.append({QString::fromStdWString(d.id), QString::fromStdWString(d.name), d.connected, d.audio});
        // Conectados primeiro, depois por nome.
        std::sort(m_btDevices.begin(), m_btDevices.end(), [](const BtEntry &a, const BtEntry &b) {
            if (a.connected != b.connected)
                return a.connected;
            return a.name.compare(b.name, Qt::CaseInsensitive) < 0;
        });
        emit bluetoothDevicesChanged();
    });
}

void Controls::setBluetoothConnected(const QString &id, bool connect)
{
    if (!m_btBusy.isEmpty())
        return;
    m_btBusy = id;
    emit bluetoothDevicesChanged();
    offThread(this, [id, connect] { return hardware::setBluetoothConnected(id.toStdWString(), connect); },
              [this](bool) {
        // O fone leva uns segundos para subir os perfis: relÃª duas vezes.
        QTimer::singleShot(2500, this, [this] {
            m_btBusy.clear();
            refreshBluetooth();
        });
        QTimer::singleShot(7000, this, &Controls::refreshBluetooth);
    });
}

void Controls::onVolumeNotify(float volume, bool muted)
{
    if (qFuzzyCompare(1.0 + m_volume, 1.0 + volume) && m_muted == muted)
        return;
    m_volume = volume;
    m_muted = muted;
    emit volumeChanged();
}

void Controls::setVolume(qreal v)
{
    v = qBound(0.0, v, 1.0);
    if (!m_endpoint)
        return;
    m_endpoint->SetMasterVolumeLevelScalar(float(v), nullptr);
    // Mexer no volume tira do mudo, como na barra do Windows.
    if (m_muted && v > 0)
        m_endpoint->SetMute(FALSE, nullptr);
    onVolumeNotify(float(v), m_muted && v <= 0);
}

void Controls::setMuted(bool m)
{
    if (m_endpoint)
        m_endpoint->SetMute(m, nullptr);
    onVolumeNotify(float(m_volume), m);
}

void Controls::refresh()
{
    readBrightness();
    readRadios();
    readOutputs();
    refreshBluetooth();
    refreshNetworks(false);
}

void Controls::readBrightness()
{
    offThread(this, [] {
        int percent = 0;
        const bool ok = hardware::readBrightness(&percent);
        return std::pair<bool, int>(ok, percent);
    }, [this](std::pair<bool, int> r) {
        // Enquanto o usuÃ¡rio arrasta, nÃ£o sobrescreve com a leitura velha.
        if (m_brightnessDebounce.isActive() || m_brightnessBusy)
            return;
        m_brightnessAvailable = r.first;
        if (r.first)
            m_brightness = r.second;
        emit brightnessChanged();
    });
}

void Controls::setBrightness(int percent)
{
    percent = qBound(0, percent, 100);
    if (percent == m_brightness)
        return;
    m_brightness = percent;
    m_pendingBrightness = percent;
    emit brightnessChanged();
    m_brightnessDebounce.start();
}

void Controls::applyBrightness()
{
    if (m_pendingBrightness < 0)
        return;
    // Um comando por vez: o monitor descarta o que chega em cima.
    if (m_brightnessBusy) {
        m_brightnessDebounce.start();
        return;
    }
    const int value = m_pendingBrightness;
    m_pendingBrightness = -1;
    m_brightnessBusy = true;
    offThread(this, [value] { return hardware::writeBrightness(value); }, [this](bool) {
        m_brightnessBusy = false;
        if (m_pendingBrightness >= 0)
            m_brightnessDebounce.start();
    });
}

namespace {
struct RadioRead {
    hardware::Radios radios;
    bool airplane = false;
    hardware::Hotspot hotspot;
};
qint64 nowMs()
{
    return qint64(GetTickCount64());
}
} // namespace

void Controls::readRadios()
{
    offThread(this, [] {
        RadioRead r;
        r.radios = hardware::readRadios();
        hardware::readAirplaneMode(&r.airplane);
        r.hotspot = hardware::readHotspot();
        return r;
    }, [this](RadioRead r) {
        m_wifiAvailable = r.radios.wifiAvailable;
        m_wifiOn = r.radios.wifiOn;
        m_bluetoothAvailable = r.radios.bluetoothAvailable;
        m_bluetoothOn = r.radios.bluetoothOn;
        // O Windows demora um pouco para refletir: logo depois de mudar
        // pela aba, a leitura velha não volta o bloco.
        if (nowMs() - m_airplaneSetAt > 2500)
            m_airplaneOn = r.airplane;
        m_hotspotAvailable = r.hotspot.available;
        if (nowMs() - m_hotspotSetAt > 8000)
            m_hotspotOn = r.hotspot.on;
        SYSTEM_POWER_STATUS power{};
        m_energySaverOn = GetSystemPowerStatus(&power) && power.SystemStatusFlag == 1;
        emit radiosChanged();
    });
}

void Controls::setAirplaneOn(bool on)
{
    m_airplaneOn = on;
    m_airplaneSetAt = nowMs();
    emit radiosChanged();
    offThread(this, [on] { return hardware::setAirplaneMode(on); }, [this](bool) {
        m_airplaneSetAt = 0;
        readRadios();
    });
}

void Controls::setHotspotOn(bool on)
{
    m_hotspotOn = on;
    m_hotspotSetAt = nowMs();
    emit radiosChanged();
    offThread(this, [on] { return hardware::setHotspot(on); }, [this](bool) {
        m_hotspotSetAt = 0;
        readRadios();
    });
}

void Controls::shortcut(const QString &which)
{
    std::vector<WORD> keys;
    if (which == u"cast")
        keys = {VK_LWIN, 'K'};
    else if (which == u"project")
        keys = {VK_LWIN, 'P'};
    else if (which == u"captions")
        keys = {VK_LWIN, VK_CONTROL, 'L'};
    if (keys.empty())
        return;
    // Depois que a ilha recolhe: o painel do Windows abre por cima do app.
    QTimer::singleShot(180, this, [keys] {
        std::vector<INPUT> in;
        for (WORD k : keys) {
            INPUT i{};
            i.type = INPUT_KEYBOARD;
            i.ki.wVk = k;
            in.push_back(i);
        }
        for (auto it = keys.rbegin(); it != keys.rend(); ++it) {
            INPUT i{};
            i.type = INPUT_KEYBOARD;
            i.ki.wVk = *it;
            i.ki.dwFlags = KEYEVENTF_KEYUP;
            in.push_back(i);
        }
        SendInput(UINT(in.size()), in.data(), sizeof(INPUT));
    });
}

void Controls::setRadio(int kind, bool on)
{
    // Mostra a mudanÃ§a na hora; a leitura de volta confirma (ou desfaz).
    if (kind == hardware::WiFi)
        m_wifiOn = on;
    else
        m_bluetoothOn = on;
    emit radiosChanged();
    offThread(this, [kind, on] { return hardware::setRadio(hardware::RadioKind(kind), on); },
              [this](bool) { readRadios(); });
}

void Controls::setWifiOn(bool on)
{
    setRadio(hardware::WiFi, on);
}

void Controls::setBluetoothOn(bool on)
{
    setRadio(hardware::Bluetooth, on);
}
