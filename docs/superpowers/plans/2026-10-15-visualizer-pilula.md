# Visualizer de áudio na pílula — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Bolha que reage ao som ao lado da hora na pílula recolhida, enquanto há mídia tocando.

**Architecture:** `AudioLevel` (singleton QML em C++) lê o pico da saída padrão via
`IAudioMeterInformation` só quando ativo. `AudioOrb.qml` é um `ShaderEffect` com `orb.frag`
(triângulos SDF unidos por smooth-min, disco, aro e halo na cor de destaque) que liga o
`AudioLevel` enquanto visível. `IslandWindow` alarga a pílula e `Island` põe a bolha ao lado da hora.

**Tech Stack:** Qt 6.8 Quick (RHI, `qt_add_shaders`), C++20, Core Audio (mmdeviceapi/endpointvolume).

**Spec:** `docs/superpowers/specs/2026-10-15-visualizer-pilula-design.md`

## Global Constraints

- Só na pílula recolhida (modo hora); ilha aberta não muda.
- Aparece só com `Media.playing`.
- Cor: cor de destaque do tema (`tokens.text.accent`).
- Medidor lido só enquanto a bolha está visível; parado sem custo.
- Comentários e commits em português, no estilo do repo; sem linha Co-Authored-By.

## Review Focus

- Sem dispositivo de saída / COM falha: `level` 0, sem crash nem log repetido (Task 1, verificação com `active` ligado sem som).
- Troca da saída padrão tocando (fone plugado): volta a reagir em ≤ 2 s (Task 1: recheck do ID; Task 3: teste manual).
- Pausar a música: bolha some e o timer para (Task 3: `AudioLevel.active` amarrado a `visible`).
- Pílula vertical (ilha na lateral) e modo com segundos: bolha cabe e fica centralizada (Task 3).
- Volume do sistema baixo: a curva raiz ainda mexe a bolha (Task 1, `qSqrt`).

O projeto não tem suíte de testes automatizada (UI + GPU + áudio do sistema); cada task
verifica com build e checagem no app rodando.

---

### Task 1: `AudioLevel` — pico da saída padrão

**Files:**
- Create: `src/audiolevel.h`, `src/audiolevel.cpp`
- Modify: `CMakeLists.txt` (SOURCES do `qt_add_qml_module`)

**Interfaces:**
- Produces: singleton QML `AudioLevel` com `active: bool` (RW) e `level: real` (0–1, RO).

- [ ] **Step 1: `src/audiolevel.h`**

```cpp
#pragma once

#include <QObject>
#include <QString>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

struct IMMDeviceEnumerator;
struct IAudioMeterInformation;

// Volume do que sai na saída de áudio padrão (o pico, como o medidor do
// mixer do Windows), para a bolha da pílula reagir ao som. Só lê enquanto
// active: parada, não custa nada.
class AudioLevel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(qreal level READ level NOTIFY levelChanged)

public:
    explicit AudioLevel(QObject *parent = nullptr);
    ~AudioLevel() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    qreal level() const { return m_level; }

signals:
    void activeChanged();
    void levelChanged();

private:
    void open();
    void close();
    void sample();
    QString defaultId() const;

    QTimer m_timer;
    bool m_active = false;
    qreal m_level = 0;
    int m_ticks = 0;
    QString m_deviceId;
    IMMDeviceEnumerator *m_enumerator = nullptr;
    IAudioMeterInformation *m_meter = nullptr;
};
```

- [ ] **Step 2: `src/audiolevel.cpp`**

```cpp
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
```

- [ ] **Step 3: CMake** — em `SOURCES`, depois de `src/mediaservice.cpp src/mediaservice.h`:

```cmake
        src/audiolevel.cpp src/audiolevel.h
```

- [ ] **Step 4: Build** — `scripts\build.cmd` (feche o Tamashi antes: o exe fica travado).
Expected: `OK: ...\build\tamashi.exe`.

- [ ] **Step 5: Commit**

```bash
git add src/audiolevel.h src/audiolevel.cpp CMakeLists.txt
git commit -m "feat(audio): AudioLevel lê o pico da saída padrão"
```

### Task 2: Shader e componente da bolha

**Files:**
- Create: `shaders/orb.frag`, `qml/AudioOrb.qml`
- Modify: `CMakeLists.txt` (`QML_FILES` e `qt_add_shaders`)

**Interfaces:**
- Consumes: `AudioLevel.level`, `AudioLevel.active` (Task 1).
- Produces: `AudioOrb { accent: color }`, implicit 22×22; liga `AudioLevel.active` enquanto visível.

- [ ] **Step 1: `shaders/orb.frag`**

```glsl
#version 440

// Bolha da pílula: três triângulos girando dentro de um disco, colados por
// smooth-min (o "blur + contraste" do loader original), com aro e halo na
// cor de destaque. level (volume) acelera, deforma e acende.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;     // segundos
    float level;    // 0..1
    vec4 accent;
};

// Triângulo equilátero (SDF) centrado na origem.
float sdTri(vec2 p, float r)
{
    const float k = sqrt(3.0);
    p.x = abs(p.x) - r;
    p.y = p.y + r / k;
    if (p.x + k * p.y > 0.0)
        p = vec2(p.x - k * p.y, -k * p.x - p.y) / 2.0;
    p.x -= clamp(p.x, -2.0 * r, 0.0);
    return -length(p) * sign(p.y);
}

mat2 rot(float a)
{
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

float smin(float a, float b, float k)
{
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

void main()
{
    // Disco de raio 1 ocupa 72% do item; o resto é do halo.
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0 / 0.72;
    float r = length(p);
    float aa = 2.0 / 0.72 / 22.0 * 1.5; // ~1.5 px

    float spin = time * (0.9 + 2.6 * level);
    float wob = 0.10 + 0.38 * level;
    float d = sdTri(rot(spin) * (p - vec2(0.0, 0.06)), 0.44);
    d = smin(d, sdTri(rot(-spin * 1.3 + 2.1) * (p + wob * vec2(sin(time * 1.7), cos(time * 1.3))), 0.36), 0.35);
    d = smin(d, sdTri(rot(spin * 0.8 + 4.2) * (p - wob * vec2(cos(time * 1.1), sin(time * 1.9))), 0.30), 0.35);

    vec3 light = mix(accent.rgb, vec3(1.0), 0.45);
    vec3 dark = accent.rgb * 0.5;
    float vy = smoothstep(-0.7, 0.7, p.y);
    vec3 grad = mix(light, dark, vy);

    float inside = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
    float blob = (1.0 - smoothstep(-aa, aa, d)) * inside;
    float ring = (1.0 - smoothstep(0.0, aa * 1.5, abs(r - 0.98))) * 0.85;
    float halo = (1.0 - inside) * exp(-max(r - 1.0, 0.0) * (7.0 - 3.5 * level)) * (0.18 + 0.55 * level);

    // Pré-multiplicado, de trás para frente: halo, disco, formas, aro.
    vec4 c = vec4(accent.rgb * halo, halo);
    vec4 disc = vec4(grad, 1.0) * (inside * 0.22);
    c = disc + c * (1.0 - disc.a);
    vec4 shape = vec4(grad, 1.0) * blob;
    c = shape + c * (1.0 - shape.a);
    vec4 rim = vec4(mix(light, dark, vy), 1.0) * ring;
    c = rim + c * (1.0 - rim.a);
    fragColor = c * qt_Opacity;
}
```

- [ ] **Step 2: `qml/AudioOrb.qml`**

```qml
import QtQuick
import Tamashi

// Bolha da pílula que reage ao som (AudioLevel): formas girando dentro de
// um disco na cor de destaque, mais rápidas e acesas quanto mais alto.
// Enquanto aparece, mantém o medidor ligado.
ShaderEffect {
    id: orb

    required property color accent
    property real time: 0
    readonly property real level: AudioLevel.level

    implicitWidth: 22
    implicitHeight: 22
    scale: 0.92 + 0.16 * level
    fragmentShader: "qrc:/shaders/orb.frag.qsb"

    FrameAnimation {
        running: orb.visible
        onTriggered: orb.time += frameTime
    }
    Binding {
        target: AudioLevel
        property: "active"
        value: orb.visible
    }
}
```

- [ ] **Step 3: CMake** — `qml/AudioOrb.qml` em `QML_FILES` (depois de `qml/IconTip.qml`) e
`shaders/orb.frag` em `qt_add_shaders(... FILES ...)`.

- [ ] **Step 4: Build** — `scripts\build.cmd`. Expected: OK (o `qsb` compila o shader).

- [ ] **Step 5: Commit**

```bash
git add shaders/orb.frag qml/AudioOrb.qml CMakeLists.txt
git commit -m "feat(ilha): bolha AudioOrb que reage ao som"
```

### Task 3: Bolha na pílula

**Files:**
- Modify: `qml/IslandWindow.qml:35-39` (tamanho da pílula) e `:375-377` (props da ilha)
- Modify: `qml/Island.qml:24-29` (prop) e `:302-326` (pílula)

**Interfaces:**
- Consumes: `AudioOrb` (Task 2), `Media.playing`.
- Produces: `Island.showOrb: bool`.

- [ ] **Step 1: `IslandWindow.qml`** — antes de `pillLong`:

```qml
    // Música tocando com a pílula da hora: a bolha que reage ao som vem ao
    // lado e a pílula alarga para ela.
    readonly property bool orbShown: clockPill && Media.playing
    readonly property real orbRoom: orbShown ? 26 : 0
```

`pillLong: (clockSeconds ? 124 : 104) + orbRoom` e `pillTall: (clockSeconds ? 80 : 62) + orbRoom`;
no `Island { }`: `showOrb: root.orbShown`.

- [ ] **Step 2: `Island.qml`** — prop junto de `clockPill`: `property bool showOrb: false`.
Trocar o `Text { id: pillClock ... }` por um `Grid` com a hora e a bolha (horizontal: bolha à
esquerda via `layoutDirection: Qt.RightToLeft`; vertical: bolha embaixo):

```qml
    // Recolhida no modo hora: só o relógio, no meio da parte da pílula fora
    // da moldura. Nas laterais, em pé: uma parte da hora por linha. Com
    // música, a bolha que reage ao som vem ao lado (embaixo, nas laterais).
    Grid {
        id: pillClock
        x: island.insetLeft + (island.width - island.insetLeft - island.insetRight - width) / 2
        y: island.insetTop + (island.height - island.insetTop - island.insetBottom - height) / 2
        flow: island.vertical ? Grid.TopToBottom : Grid.LeftToRight
        columns: island.vertical ? 1 : 2
        layoutDirection: island.vertical ? Qt.LeftToRight : Qt.RightToLeft
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        spacing: 4
        opacity: 1 - Math.min(1, island.contentT / (60 * island.anim.durationScale))
        visible: island.clockPill && opacity > 0

        Text {
            horizontalAlignment: Text.AlignHCenter
            lineHeight: 0.92
            color: island.text.primary
            font.pixelSize: 13
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
            text: island.vertical ? island.clockFormat.split(":").map(f => Qt.formatTime(clockTick.now, f)).join("\n")
                                  : Qt.formatTime(clockTick.now, island.clockFormat)
        }
        AudioOrb {
            accent: island.text.accent
            opacity: island.showOrb ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        }

        QtObject { id: clockTick; property date now: new Date() }
        Timer {
            interval: 1000
            running: pillClock.visible
            repeat: true
            triggeredOnStart: true
            onTriggered: clockTick.now = new Date()
        }
    }
```

(`QtObject`/`Timer` não são `Item`, o `Grid` não os posiciona.)

- [ ] **Step 3: Build e rodar** — `scripts\build.cmd`, iniciar `build\tamashi.exe`.

- [ ] **Step 4: Verificar** (Config > Ilha > recolhida "Hora"):
  - Tocar música (Spotify/YouTube): pílula alarga, bolha à esquerda da hora, pulsando.
  - Pausar: bolha some em fade; pílula volta a 104 px.
  - Segundos ligados e ilha na lateral: bolha cabe, centralizada embaixo da hora.
  - Expandir a ilha: bolha some com a hora.
  - Captura da região da pílula como prova.

- [ ] **Step 5: Commit**

```bash
git add qml/IslandWindow.qml qml/Island.qml
git commit -m "feat(ilha): bolha do som ao lado da hora com música tocando"
```
