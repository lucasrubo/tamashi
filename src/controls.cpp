#include "controls.h"
#include "hardware.h"

#include <QCoreApplication>
#include <QPointer>

#include <thread>

#include <windows.h>
#include <endpointvolume.h>
#include <mmdeviceapi.h>
#include <propsys.h>

namespace {

// PKEY_Device_FriendlyName, sem depender de INITGUID/devpkey.h
const PROPERTYKEY kDeviceFriendlyName = {{0xa45c254e, 0xdf1c, 0x4efd, {0x80, 0x20, 0x67, 0xd1, 0x46, 0xa8, 0x50, 0xe0}}, 14};

// Roda fn numa thread própria e entrega o resultado na thread da interface.
// Threads próprias (e não o pool do Qt): o WinRT precisa do apartamento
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
    // Trocou a saída padrão (fone, caixa, HDMI): religa no novo dispositivo.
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
    HRESULT STDMETHODCALLTYPE OnDeviceStateChanged(LPCWSTR, DWORD) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE OnDeviceAdded(LPCWSTR) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE OnDeviceRemoved(LPCWSTR) override { return S_OK; }
    HRESULT STDMETHODCALLTYPE OnPropertyValueChanged(LPCWSTR, const PROPERTYKEY) override { return S_OK; }

private:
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

    // O slider manda dezenas de valores por segundo; o DDC/CI é lento.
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

    m_outputName.clear();
    IPropertyStore *props = nullptr;
    if (SUCCEEDED(device->OpenPropertyStore(STGM_READ, &props))) {
        PROPVARIANT name;
        PropVariantInit(&name);
        if (SUCCEEDED(props->GetValue(kDeviceFriendlyName, &name)) && name.vt == VT_LPWSTR)
            m_outputName = QString::fromWCharArray(name.pwszVal);
        PropVariantClear(&name);
        props->Release();
    }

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
}

void Controls::readBrightness()
{
    offThread(this, [] {
        int percent = 0;
        const bool ok = hardware::readBrightness(&percent);
        return std::pair<bool, int>(ok, percent);
    }, [this](std::pair<bool, int> r) {
        // Enquanto o usuário arrasta, não sobrescreve com a leitura velha.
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

void Controls::readRadios()
{
    offThread(this, [] { return hardware::readRadios(); }, [this](hardware::Radios r) {
        m_wifiAvailable = r.wifiAvailable;
        m_wifiOn = r.wifiOn;
        m_bluetoothAvailable = r.bluetoothAvailable;
        m_bluetoothOn = r.bluetoothOn;
        emit radiosChanged();
    });
}

void Controls::setRadio(int kind, bool on)
{
    // Mostra a mudança na hora; a leitura de volta confirma (ou desfaz).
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
