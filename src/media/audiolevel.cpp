#include "audiolevel.h"

#include <QtMath>

#include <endpointvolume.h>
#include <mmdeviceapi.h>

namespace {

constexpr int kTickMs = 33;
// A cada ~2 s confere se a saída padrão mudou (fone plugado, outra placa).
constexpr int kRecheckTicks = 60;

} // namespace

AudioLevel::AudioLevel(QObject *parent)
    : QObject(parent)
{
    m_timer.setInterval(kTickMs);
    connect(&m_timer, &QTimer::timeout, this, &AudioLevel::sample);
}

AudioLevel::~AudioLevel()
{
    close();
}

void AudioLevel::setActive(bool active)
{
    if (active == m_active)
        return;
    m_active = active;
    if (active) {
        open();
        m_timer.start();
    } else {
        m_timer.stop();
        close();
        if (m_level != 0) {
            m_level = 0;
            emit levelChanged();
        }
    }
    emit activeChanged();
}

QString AudioLevel::defaultId() const
{
    QString result;
    IMMDevice *device = nullptr;
    if (m_enumerator && SUCCEEDED(m_enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device))) {
        LPWSTR id = nullptr;
        if (SUCCEEDED(device->GetId(&id))) {
            result = QString::fromWCharArray(id);
            CoTaskMemFree(id);
        }
        device->Release();
    }
    return result;
}

void AudioLevel::open()
{
    if (m_meter) {
        m_meter->Release();
        m_meter = nullptr;
    }
    m_deviceId.clear();
    m_ticks = 0;
    if (!m_enumerator
        && FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, IID_PPV_ARGS(&m_enumerator)))) {
        m_enumerator = nullptr;
        return;
    }
    IMMDevice *device = nullptr;
    if (FAILED(m_enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device)))
        return;
    LPWSTR id = nullptr;
    if (SUCCEEDED(device->GetId(&id))) {
        m_deviceId = QString::fromWCharArray(id);
        CoTaskMemFree(id);
    }
    if (FAILED(device->Activate(__uuidof(IAudioMeterInformation), CLSCTX_ALL, nullptr,
                                reinterpret_cast<void **>(&m_meter))))
        m_meter = nullptr;
    device->Release();
}

void AudioLevel::close()
{
    if (m_meter) {
        m_meter->Release();
        m_meter = nullptr;
    }
    if (m_enumerator) {
        m_enumerator->Release();
        m_enumerator = nullptr;
    }
    m_deviceId.clear();
}

void AudioLevel::sample()
{
    if (++m_ticks >= kRecheckTicks) {
        m_ticks = 0;
        if (!m_meter || defaultId() != m_deviceId)
            open();
    }
    float peak = 0;
    // Dispositivo sumiu: fica em 0 até o próximo recheck reabrir.
    if (m_meter && FAILED(m_meter->GetPeakValue(&peak))) {
        m_meter->Release();
        m_meter = nullptr;
        peak = 0;
    }
    // Raiz: volume baixo ainda mexe a bolha. Sobe rápido, desce devagar.
    const qreal target = qSqrt(qBound(0.0f, peak, 1.0f));
    const qreal next = m_level + (target - m_level) * (target > m_level ? 0.6 : 0.12);
    if (qAbs(next - m_level) > 0.002 || (next == 0 && m_level != 0)) {
        m_level = next < 0.002 ? 0 : next;
        emit levelChanged();
    }
}
