# Visualizer de áudio na pílula — design

Data: 2026-10-15 · Status: aprovado em conversa, aguardando revisão da spec

## Objetivo

Com a ilha recolhida no modo hora, enquanto toca música ou vídeo, mostrar ao lado do HH:mm uma
**bolha** que reage ao som, inspirada no loader "orb" colado pelo usuário (triângulos borrados
girando dentro de um círculo, unidos por blur + contraste, com brilho embaixo).

Fora de escopo: ilha aberta, análise de frequências (FFT), configuração própria em Config.

## Decisões

| Tema | Decisão |
|---|---|
| Onde | Só na **pílula recolhida** (modo hora). Ilha aberta não muda. |
| Quando | Só com **`Media.playing`** (painel de mídia do Windows: Spotify, navegador…). |
| Reação | **Pico da saída padrão** (`IAudioMeterInformation`), não captura loopback + FFT. |
| Cor | **Cor de destaque do tema**: degradê claro em cima → escuro embaixo, brilho na mesma cor. |
| Custo | Medidor só lido enquanto a bolha aparece; shader só desenha visível. |

## 1. Nível de áudio — `AudioLevel` (C++)

`src/audiolevel.{h,cpp}`, singleton QML `AudioLevel` (como `Media`):

- `Q_PROPERTY(bool active ...)` — escrita pelo QML; `true` abre o medidor e liga um timer de
  ~33 ms; `false` para o timer e solta o COM.
- `Q_PROPERTY(qreal level ...)` — 0–1, suavizado: ataque rápido (≈0.6 do caminho por tique),
  queda lenta (≈0.12 por tique). Curva perceptual (raiz) sobre o pico para que volume baixo
  ainda mexa a bolha.
- Abre `IMMDeviceEnumerator::GetDefaultAudioEndpoint(eRender, eConsole)` →
  `IAudioMeterInformation`. Registra `IMMNotificationClient` e, em `OnDefaultDeviceChanged`
  (render/console), reabre o medidor na thread da GUI.
- Sem dispositivo ou falha de COM: `level` fica 0, sem log repetido.

## 2. Bolha — `shaders/orb.frag` + QML

- `ShaderEffect` com `orb.frag` (entra em `qt_add_shaders` junto de `soul.frag`). Uniforms:
  `time`, `level`, `accent` (vec4), `qt_Opacity`.
- Forma: dentro do disco, três triângulos (SDF) girando em velocidades/sentidos diferentes,
  somados como campo suave e cortados por `smoothstep` — o "gooey" do blur+contrast do CSS.
  `level` aumenta a amplitude da deformação e a velocidade do giro; em silêncio quase parada.
- Cor: `mix(accent clareado, accent escurecido, uv.y)` nas formas; aro fino (claro em cima,
  escuro embaixo) e halo externo suave cujo tamanho/intensidade sobem com `level`.
- Item de ~18 px; `scale` 0.92 → 1.08 conforme `level`.

## 3. Na pílula (`Island.qml` / `IslandWindow.qml`)

- `showOrb = clockPill && Media.playing` (na janela, repassado à ilha).
- `IslandWindow`: `pillLong` (horizontal) ou `pillTall` (vertical) somam ~26 px quando
  `showOrb`; a mola existente anima a troca.
- `Island`: a bolha fica à esquerda da hora (horizontal) ou abaixo dela (vertical); hora +
  bolha centralizadas juntas. Fade de opacidade ao entrar/sair; some ao expandir, como a hora.
- `AudioLevel.active` ligado só enquanto a bolha está visível.

## Teste

- Tocar música: pílula alarga, bolha aparece e pulsa com o som; volume 0 → quase parada.
- Pausar: bolha some, pílula volta ao tamanho.
- Modo com segundos e ilha na lateral (vertical).
- Trocar a saída de áudio tocando: continua reagindo.
- Sem música: timer do medidor parado.
