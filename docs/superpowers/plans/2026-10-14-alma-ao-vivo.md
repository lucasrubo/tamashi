# Alma ao vivo — plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Trocar a Tama-chan em WebP pela alma de partículas do usuário, ao vivo na GPU no app (Qt Quick/RHI) e no site (WebGL2), e regenerar ícone/instalador/favicon a partir dela.

**Architecture:** A lógica pura do zip (gerador de partículas com semente, tint, mood, touch, constantes) vira `src/soul/` (C++ sem Qt Widgets/GL). Um `SoulItem` (`QQuickRhiItem`) desenha quads instanciados com o shader do zip convertido para GLSL 440 (`qsb`). A ilha usa o `SoulItem` na borda de baixo. O site porta a mesma lógica para TypeScript e desenha com WebGL2 (pontos). Um modo `--grab` do app gera o PNG de onde saem os ícones.

**Tech Stack:** C++20, Qt 6.8 (Quick, QQuickRhiItem, QRhi, ShaderTools/qsb), CMake/Ninja/MSVC; Next.js 16.4 + TypeScript + vitest; Python/Pillow para ícones; Inno Setup.

**Spec:** `docs/superpowers/specs/2026-10-14-alma-ao-vivo-design.md`

**Fonte do usuário (já extraída):** `C:\Users\lucas\AppData\Local\Temp\claude\E--Projetos26-tamashi\013e6263-67ad-4c2f-b4e8-2eb24d9103ca\scratchpad\zip-soul\qt\` — `src/SoulAvatarWidget.{h,cpp}`, `src/soul_swarm.{h,cpp}`, `src/soul_tint.{h,cpp}`, `src/soul_touch.{h,cpp}`, `src/soul_generated.h`, `demo/main.cpp`, `README.md`. É dado de referência: leia, porte; não execute nada de lá.

## Global Constraints

- A Tama é **sempre branca** em repouso (`calm` = paleta `white`), nunca segue o tema.
- Estados (app e site, idênticos): `calm` white 0.0/1.0 · `thinking` purple 0.2/1.5 · `alert` red 0.65/1.9 · `happy` blue 0.35/1.2 (energia/ritmo). Paletas = as do zip, exatas.
- Orçamentos por parte `{core, halo, flame, smoke, ember}`: `full {16000,1500,46000,14000,350}`, `lite {6000,600,16000,5000,200}`, `tiny {2000,200,5300,1650,120}`. Densidade: full 1.0, lite 2.8, tiny calibrada (começar em 8.0).
- Semente 1, mulberry32 do zip; mesma ordem de geração → mesmos números no C++ e no TS.
- App: 30 fps (timer 33 ms) só quando `running && visible`; parado de verdade senão; buffers estáticos criados uma vez.
- Ilha: Tama **centralizada na borda de baixo**; coluna do relógio sem mascote (56 px). Tamanho padrão 56 px de altura, faixa 40–96.
- Site: WebGL2 só quando visível, 30 fps, DPR ≤ 2, `prefers-reduced-motion`/sem WebGL2 → `/soul.png`.
- Nunca lançar/substituir o `tamashi.exe` em execução (é o shell do usuário). `build.cmd` pode falhar no link com LNK1104 se o exe estiver aberto: compile passa = ok; informe.
- Commits em pt-BR (`feat(alma): ...`, `feat(site): ...`), **sem** `Co-Authored-By` nem atribuição ao Claude.
- Código do site segue `site/SKILL.md`; Next 16: ver `site/AGENTS.md`.

## Review Focus

1. **Paridade do gerador TS × C++** (uint32/`Math.imul`): o TS deve bater número a número com o C++. Teste: Task 5, contra valores impressos por `tamashi --soul-dump` (Task 1).
2. **Render parado com a ilha fechada**: nenhum `update()`/timer ativo quando `running: false` ou invisível. Teste: Task 2 (contador de quadros exposto em `framesRendered`; com `running: false` por 1 s, não muda).
3. **Retomar sem salto**: depois de pausado, o primeiro `dt` é limitado (≤ 0.1 s), o fogo não pula. Teste: Task 2, `frameDt` resetado ao retomar.
4. **Estado desconhecido** no QML/TS: aviso e mantém o atual, sem crash. Teste: Task 1 (C++ `stateOf` lança, `SoulItem` captura) e Task 5 (TS).
5. **Reduced motion / sem WebGL2 no site**: mostra o PNG, sem canvas. Teste: Task 6.

---

### Task 1: `src/soul/` — lógica pura da alma no app

**Files:**
- Create: `src/soul/soul_constants.h` (de `soul_generated.h`, **sem** o texto dos shaders), `src/soul/soul_swarm.{h,cpp}`, `src/soul/soul_tint.{h,cpp}`, `src/soul/soul_touch.{h,cpp}` (portados do zip)
- Modify: `CMakeLists.txt` (fontes), `src/main.cpp` (`--soul-dump`)

**Interfaces (Produces):**
- `namespace soul`: `enum class Quality { Full, Lite, Tiny }`; `Swarm buildAvatarSwarm(Quality, uint32_t seed = 1)`; `float densityOf(Quality)`; `struct Rgb, Palette, AvatarState`; `using AvatarStates = std::map<std::string, AvatarState>`; `const Palette &paletteOf(const std::string&)` (lança `std::invalid_argument`); `AvatarStates builtInStates()` (os 4 estados do Global Constraints); `const AvatarState &stateOf(const std::string&, const AvatarStates&)`; `class Tint`, `class Mood`, `struct Drive`, `struct View`, `class Touch` — assinaturas iguais às do zip.
- `namespace soul::constants`: `kTrailN, kAssemblyEnd, kFrameBottom, kFrameTop, kFrameMinWidth, kTintSettle, kTintHurry, kPalettes[], kFlight[5], kBudgetFull/Lite/Tiny[5], kDensityFull/Lite/Tiny`.
- CLI: `tamashi.exe --soul-dump <quality> <n>` imprime em stdout, para as primeiras `n` partículas, uma linha com os 12 floats separados por espaço (`%.9g`), e sai com 0. Não abre janela.

- [ ] **Step 1:** Ler os fontes do zip (paths no topo). Copiar `soul_swarm`, `soul_tint`, `soul_touch` para `src/soul/` mantendo a lógica; `soul_generated.h` → `soul_constants.h` com as constantes (sem `kVertexShader/kFragmentShader`, sem `kStates` antigos), namespace `soul::constants` (ajustar os usos de `generated::`).
- [ ] **Step 2:** Estados novos em `builtInStates()`/`kStates`: `calm` white 0/1, `thinking` purple 0.2/1.5, `alert` red 0.65/1.9, `happy` blue 0.35/1.2. Adicionar `Quality::Tiny` com `kBudgetTiny {2000,200,5300,1650,120}` e `kDensityTiny = 8.0f`.
- [ ] **Step 3:** `--soul-dump` em `src/main.cpp`, tratado antes de criar `QGuiApplication` (como `--watchdog`): `AttachConsole(ATTACH_PARENT_PROCESS)` + `freopen("CONOUT$","w",stdout)` (o exe é WIN32), imprime e retorna.
- [ ] **Step 4:** CMake: adicionar os fontes de `src/soul/` à lista `SOURCES` do `qt_add_qml_module` ou do executável. Build: `cmd /c scripts\build.cmd`. Se o link falhar só por LNK1104 (exe aberto), copie o build para outro dir de saída não é preciso — aceite e reporte.
- [ ] **Step 5:** Se o link passou, rode `build\tamashi.exe --soul-dump tiny 3` e cole a saída no relatório (a Task 5 usa esses números). Se não passou por LNK1104, compile num diretório separado: `cmake -S . -B build-dump -G Ninja -DCMAKE_BUILD_TYPE=Release` (mesmo ambiente do `build.cmd`; leia o `build.cmd` para o setup do MSVC/Qt) e rode o exe de lá.
- [ ] **Step 6:** Commit: `feat(alma): lógica da alma (partículas, tint, toque) portada para src/soul`.

---

### Task 2: `SoulItem` — render ao vivo com RHI

**Files:**
- Create: `src/soul/soulitem.{h,cpp}`, `shaders/soul.vert`, `shaders/soul.frag`
- Modify: `CMakeLists.txt` (`qt_add_shaders` + fontes), `src/main.cpp` (`--grab`)

**Interfaces:**
- Consumes: Task 1.
- Produces: QML `SoulItem` (`QML_ELEMENT`, `import Tamashi`) — `property string state` (padrão `"calm"`), `property real level`, `property real pace` (multiplicador, padrão 1), `property bool interactive`, `property bool running` (padrão true), `property string quality` (`"tiny"|"lite"|"full"`, padrão `"tiny"`), `readonly property int framesRendered`, `Q_INVOKABLE void flare()`.
- CLI: `tamashi.exe --grab <out.png> [--size <px altura>=1024] [--state calm] [--seconds 3] [--quality full]` renderiza o `SoulItem` numa `QQuickWindow` oculta com fundo transparente, espera `seconds`, salva com `grabWindow()` e sai.

Implementação:
- `SoulItem : QQuickRhiItem`; `createRenderer()` → `SoulRenderer : QQuickRhiItemRenderer`. O item guarda o estado lógico (Swarm, Tint, Mood, Touch, relógios) e o `synchronize()` copia os uniforms para o renderer.
- **Quads instanciados**: buffer estático de instância com 12 floats/partícula (`aRand`, `aMeta`, `aFly`, `QRhiVertexInputBinding` com `PerInstance`), buffer de 4 cantos `(-1,-1),(1,-1),(-1,1),(1,1)` (triangle strip) e `drawIndexed`/`draw(4, count)`. Blend: `srcColor=SrcAlpha, dstColor=One, srcAlpha=One, dstAlpha=One`. Clear transparente. Pipeline sem depth.
- **Shaders** (GLSL 440 para qsb), a partir do `kVertexShader/kFragmentShader` do zip:
  - Uniforms todos num `layout(std140, binding = 0) uniform buf { ... }` (`uTime, uFire, uFlare, uLevel, uHot..uCoolWas (vec4 por alinhamento), uShift, uView (vec2), uYMid, uPx, uDensity, uViewport (vec2 px), uTrail[8] (vec4) }`).
  - Remover o voo de montagem: `restHome`, `loose`, `fly`, `uCloud`, `uWedge`, `uCurEnds`, `uCurMids`, `uAsm`, `uBootAt`, `uLive`, e `mote` só se não usada: com `e = 1.0`, `p = s.xy + stir(s.xy, w)`, cor `heatColor(min(1, s.heat + 0.25*turning), k)`, alpha `s.alpha*(1+0.6*uFlare+0.5*uLevel)*(1+0.5*turning)*uDensity`.
  - Centro em NDC como o zip (`p.x*uView.x, (p.y-uYMid)*uView.y`); tamanho em px `max(1, s.size*uPx)`; o quad expande `corner * size / uViewport` (NDC = 2·px/viewport ⇒ meio-lado `size/uViewport`). Passar `vCorner` ao fragment.
  - Fragment: `c = vCorner*0.5`, `d2 = dot(c,c)*4`, `discard` se `>1`, saída `vec4(vColor * a, a)` com `a = exp(-d2*3)*(1-d2)*vAlpha` (premultiplicado — o Qt Quick compõe premultiplicado). Ajustar o blend do pipeline para `One, One` em cor se premultiplicar no shader; manter coerência e conferir a olho contra o demo.
  - Inverter Y conforme `rhi()->isYUpInNDC()`.
- **Desempenho**: `QTimer` 33 ms → `update()` só com `running && isVisible() && window()`; `itemChange(ItemVisibleHasChanged)` e `runningChanged` ligam/desligam o timer; ao religar, zera `lastNs_` (primeiro `dt` = 0). `framesRendered` incrementa em `render()`.
- **Interativo**: `setAcceptHoverEvents(interactive)`; `hoverMoveEvent` → `Touch::move` (px lógicos do item).
- `resize`: igual a `resizeGL` do zip (`pxPerUnit = min(h/(top-bottom), w/minWidth)`), `uPx = pxPerUnit * window()->effectiveDevicePixelRatio()`.

- [ ] **Step 1:** Ler `QQuickRhiItem`/`QRhi` na doc do Qt 6.8 instalado (`E:\Qt\6.8.3\msvc2022_64\include\QtQuick\qquickrhiitem.h`, exemplos em `E:\Qt\Examples` se houver) antes de escrever.
- [ ] **Step 2:** Escrever `shaders/soul.vert`/`soul.frag` e adicioná-los ao `qt_add_shaders` (mesmo bloco do `frame.frag`). Build até o `qsb` compilar.
- [ ] **Step 3:** `SoulItem` + renderer + timer. Registrar com `QML_ELEMENT` (fontes no `SOURCES` do `qt_add_qml_module`).
- [ ] **Step 4:** `--grab` em `main.cpp` (antes do fluxo normal do shell; cria `QGuiApplication`, `QQuickWindow` com `setColor(Qt::transparent)`, `SoulItem` filho do `contentItem` ocupando a janela; tamanho: altura `size`, largura `size * kFrameMinWidth/(kFrameTop-kFrameBottom)` arredondada; `show()` fora da tela (x=-10000) para garantir render; após `seconds`, `grabWindow().save(out)`; `quit`).
- [ ] **Step 5:** Build (compile ok; link pode exigir `build-dump` como na Task 1). Rodar `tamashi --grab grab-calm.png --size 640 --state calm` e `--state thinking --seconds 6` (o segundo pega a transição). Abrir os PNGs (Read) e conferir: fundo transparente, chama branca reconhecível como a do demo, sem quadrados (quads) visíveis. Repetir com `--quality tiny` e `--size 160` e calibrar `kDensityTiny` até o brilho ficar próximo do `lite` no mesmo tamanho; registrar o valor final.
- [ ] **Step 6:** Teste de parada: no `--grab`, logar `framesRendered` aos 1 s com `running=true`, setar `running=false`, esperar 1 s, logar de novo → deve ser igual. Colocar a saída no relatório.
- [ ] **Step 7:** Commit: `feat(alma): SoulItem desenha a alma ao vivo com RHI (quads instanciados)`.

---

### Task 3: A Tama na borda de baixo da ilha

**Files:**
- Modify: `qml/Island.qml`, `qml/ConfigTab.qml`, `CMakeLists.txt`, `installer/tamashi.iss` (se copiar `assets/alma`)
- Delete: `qml/Mascot.qml`, `assets/alma/**`, `tools/mascot/**` (exceto nada — o ícone vai para `tools/icon/` na Task 4)

**Interfaces:** Consumes `SoulItem` (Task 2).

- [ ] **Step 1:** Ler `qml/Island.qml` inteiro: o bloco do `Mascot` (~:500), `mascotOn`, `mascotSize/Width`, `sideWidth`, `tabsTop`, `preferredHeight` (vertical e horizontal), `clockArea`/relógio (~:520–590), `alma.play(...)` (:425, :735), `idle.sleepy`, `searchActive`, `currentName`, `Media.playing`, e como saber "app em tela cheia" (procure `fullscreen`/`Shell`).
- [ ] **Step 2:** Remover o `Mascot {}` e toda reserva de espaço dele na coluna do relógio: `sideWidth` = 56 sempre; relógio sempre no canto (o caminho "sem mascote" atual); `tabsTop` sem o termo da mascote.
- [ ] **Step 3:** Novo `SoulItem { id: soul }` centralizado na borda de baixo: `height: island.soulSize` (de `shell.mascot.size`, padrão 56, clamp 40–96), `width: height * 5.6/11`, `anchors.horizontalCenter`, `y` tal que a base da chama (≈ `height * 2/11` acima da base do item, pelo `kFrameBottom=-2`) fique rente à borda de baixo da ilha; reservar no fim da altura da ilha uma faixa de `soulSize * 0.55` quando `mascotOn`, para não cobrir conteúdo. Vertical: na borda voltada para dentro da tela, centralizada (ler como `position` define o lado).
- [ ] **Step 4:** Ligações: `running: island.mascotOn && island.contentT > 0 && !<telaCheia>`; `visible: running || opacity > 0` com fade de 160 ms; `state: island.searchActive ? "thinking" : (island.currentName === "Controles" && Media.playing ? "happy" : "calm")`; `pace: idle.sleepy ? 0.6 : 1`; trocar `alma.play("oi"|"pulo")` por `soul.flare()`; `interactive: true`; `quality: "tiny"`.
- [ ] **Step 5:** `ConfigTab.qml`: "Tamanho da Tama-chan" com `from: 40, to: 96, step: 8`, padrão 56. Não mexer em "Cor de destaque".
- [ ] **Step 6:** Remover `qml/Mascot.qml` do CMake e do disco; `git rm -r assets/alma tools/mascot`; manter `assets/icon`. O `POST_BUILD` que copia `assets` continua (ícone); atualizar o comentário dele. Instalador: se `[Files]` copiar `assets\alma`, remover a linha.
- [ ] **Step 7:** Build (compile ok). Não lançar o shell. Commit: `feat(ilha): Tama ao vivo na borda de baixo; sai a Tama-chan em WebP`.

---

### Task 4: Ícones, instalador e favicon

**Files:**
- Create: `tools/icon/make_icon.py`, `installer/wizard.bmp`, `installer/wizard-small.bmp`
- Modify: `assets/icon/tamashi.ico`, `assets/icon/tamashi-256.png`, `assets/icon/tamashi-small.png`, `installer/tamashi.iss`, `site/public/icon.png`; Create: `site/public/soul.png`

- [ ] **Step 1:** Gerar a fonte: `tamashi --grab tools/icon/soul-1024.png --size 1024 --state calm --seconds 3 --quality full` (usar o exe do `build-dump` se o `build\` estiver bloqueado). Não versionar o PNG grande (adicionar ao `.gitignore`).
- [ ] **Step 2:** `tools/icon/make_icon.py <soul.png>` (Pillow; baseado no antigo `tools/mascot/make_icon.py`, que pode ser lido no git: `git show HEAD~3:tools/mascot/make_icon.py`):
  - recorte quadrado da alma inteira para ≥ 48 px; para ≤ 32 px, recorte do coração da chama (terço inferior-central) para continuar legível;
  - `assets/icon/tamashi.ico` com 16, 24, 32, 48, 64, 128, 256; `tamashi-256.png`; `tamashi-small.png` (mesmo tamanho do atual);
  - `installer/wizard.bmp` 164×314 e `installer/wizard-small.bmp` 55×58: alma centrada sobre `#0e0e12`, BMP 24 bits;
  - `site/public/icon.png` 256×256 (fundo transparente) e `site/public/soul.png` (alma inteira, ~480 px de altura, transparente, PNG otimizado).
- [ ] **Step 3:** `installer/tamashi.iss`: `WizardImageFile=wizard.bmp` e `WizardSmallImageFile=wizard-small.bmp` em `[Setup]` (paths relativos ao .iss).
- [ ] **Step 4:** Conferir visualmente (Read) o `.ico` em 16/32/256 (extrair com Pillow) e os BMPs. Commit: `feat(alma): ícone, instalador e favicon com a alma nova`.

---

### Task 5: Site — lógica da alma em TypeScript

**Files:**
- Create: `site/lib/soul/{swarm,tint,touch,states,palettes,constants,shaders}.ts`, `site/lib/soul/swarm.test.ts`, `site/lib/soul/tint.test.ts`

**Interfaces (Produces):** `buildAvatarSwarm(budget: 'full'|'lite'|'tiny', seed = 1): { data: Float32Array /* 12 floats/partícula */, count: number }`; `densityOf(budget)`; `PALETTES`, `STATES` (iguais ao Global Constraints); `class Tint { constructor(palette); pick(name); tick(dt); was; to; since }`; `class Mood`; `class Touch { move(xPx, yPx, view); tick(dt); trail(): Float32Array /* 8×4 */ }`; `VERTEX_SHADER`, `FRAGMENT_SHADER` (GLSL ES 3.00, `#version 300 es`, `precision highp float;`, pontos com `gl_PointSize` — corpo igual ao do zip sem o voo de montagem, como na Task 2).

- [ ] **Step 1:** Ler os fontes do zip (`soul_swarm.cpp`, `soul_tint.cpp`, `soul_touch.cpp`, `soul_generated.h`) e o `src/soul/` da Task 1.
- [ ] **Step 2:** Testes primeiro: `swarm.test.ts` compara as 3 primeiras partículas do orçamento `tiny` com a saída de `--soul-dump tiny 3` (do relatório da Task 1 — o controlador cola os números no dispatch), tolerância 1e-6; conta total por orçamento; `tint.test.ts`: troca enfileirada enquanto uma está em curso, `since` cresce, `Mood` aproxima o alvo; estado desconhecido lança com a lista de estados.
- [ ] **Step 3:** Portar. mulberry32 com `Math.imul` e `>>> 0` em cada passo. Rodar `npm test`, `npm run typecheck`, `npm run lint`.
- [ ] **Step 4:** Commit: `feat(site): lógica da alma em TypeScript (mesmos números do app)`.

---

### Task 6: Site — `<Soul>` no hero e no "Em breve"

**Files:**
- Create: `site/components/Soul.tsx`
- Modify: `site/app/page.tsx`; Delete: `site/public/alma/**`

**Interfaces:** Consumes Task 5; `/soul.png` (Task 4). Props: `budget: 'tiny'|'lite'`, `state?: string`, `cycle?: string[]` (troca a cada 4 s), `interactive?: boolean`, `className?`, `label: string` (aria).

- [ ] **Step 1:** `Soul.tsx` (client): `<canvas>` com `role="img"`/`aria-label`; cria WebGL2 só quando visível (IntersectionObserver) e com a aba visível; loop `requestAnimationFrame` limitado a 30 fps; DPR ≤ 2; `resize` como o zip; `onPointerEnter` → `flare`; `interactive` → `Touch`. Sem WebGL2 ou com reduced-motion (`useReducedMotionSafe`) → `<Image src="/soul.png">`. Libera buffers/programa e `loseContext` ao desmontar.
- [ ] **Step 2:** Hero: alma `tiny` pequena ao lado do título (desktop, à direita/esquerda do bloco de texto; mobile acima do título, menor), sem quebrar o layout editorial da Task 12 anterior.
- [ ] **Step 3:** "Em breve": trocar o `next/image` do `oi.webp` por `<Soul budget="lite" cycle={['calm','thinking','happy']} interactive label="A alma do Tamashi" />`; `git rm -r site/public/alma`.
- [ ] **Step 4:** `npm test && npm run typecheck && npm run lint && npm run build`. Navegador embutido em `next start`: hero e "Em breve" desenham, a cor passeia, para fora da tela (contador de quadros no `window.__soulFrames` só em dev, ou checar via Performance), 375 px sem rolagem, sem erros de console; reduced-motion mostra o PNG. Parar o servidor.
- [ ] **Step 5:** Commit: `feat(site): alma ao vivo no hero e no Em breve`.

---

### Task 7: Verificação final ao vivo (controlador)

- [ ] Fechar o shell (atalho de pânico), `build.cmd`, relançar `build\tamashi.exe`; abrir a ilha (clique), conferir a Tama branca na borda de baixo, Pesquisa → roxo, Controles + música → azul, abrir → flare.
- [ ] Medir GPU (contador `\GPU Engine(*engtype_3D)\Utilization Percentage` do processo `tamashi`) com a ilha aberta por 10 s e fechada por 10 s; registrar.
- [ ] Screenshot (ddagrab) da ilha com a Tama para o relatório.
