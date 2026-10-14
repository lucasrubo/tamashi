# Alma ao vivo (Tama-chan nova) — design

Data: 2026-10-14 · Status: aprovado em conversa, aguardando revisão da spec

## Objetivo

Trocar a Tama-chan pré-renderizada (Lottie → 24 MB de WebP em `assets/alma/`) pela **alma de
partículas** que o usuário renderizou (`soul-avatar-qt.zip`: `SoulAvatarWidget`, shader GLSL,
gerador de partículas com semente, tint e estados), **ao vivo na GPU**, no app e no site, e
atualizar ícone, instalador e favicon com ela. A Tama fica leve: render só quando aparece.

Fora de escopo agora (mas a API já atende): notificações na ilha usando a Tama, passo a passo
guiado, chat de IA.

## Fonte

O zip (em `C:\Users\lucas\Downloads\soul-avatar-qt.zip`) traz `qt/src/*` (C++/Qt 6 + shader em
`soul_generated.h`), `qt/demo/main.cpp`, `qt/export.mjs`, README. Os fontes web
(`proto/soul/*.js`) **não** vieram; o shader e o gerador do zip bastam. O código do zip vai para
`src/soul/` (vendorizado), adaptado; o shader vira arquivos `.vert/.frag` versionados.

## Decisões

| Tema | Decisão |
|---|---|
| App | Ao vivo na GPU, item Qt Quick nativo (RHI/D3D11), não `QOpenGLWidget`. |
| Cor | **Sempre branca** em repouso (não segue o tema). Estados trocam a cor com a transição do coração. |
| Posição na ilha | **Centro da borda de baixo** da ilha (não mais ao lado do relógio). |
| Site | WebGL2 ao vivo no hero (pequena) e na seção "Em breve" (maior). |
| Ícones | Quadro renderizado da alma branca → `.ico` do app/instalador, imagens do assistente Inno, favicon/logo do site, PNG estático. |

## Estados (app e site)

| Estado | Paleta | energia | ritmo | Uso agora |
|---|---|---|---|---|
| `calm` | white | 0.0 | 1.0 | repouso (padrão) |
| `thinking` | purple | 0.2 | 1.5 | Pesquisa ativa (substitui o "curioso") |
| `alert` | red | 0.65 | 1.9 | reservado: notificações |
| `happy` | blue | 0.35 | 1.2 | Controles com música tocando (substitui a "dança"); depois, chat |

Paletas `white`, `purple`, `red`, `blue` exatamente as do zip. Reações que hoje tocam "oi"/"pulo"
(abrir a ilha, Island.qml:425 e :735) viram `flare()`. "soneca" (repouso longo, `idle.sleepy`) vira
`calm` com ritmo 0.6.

## 1. App

### `SoulItem` (C++, `src/soul/soulitem.{h,cpp}`)
- `QQuickRhiItem` (Qt 6.8), registrado em QML (`import Tamashi`, `SoulItem {}`), com renderer
  `QQuickRhiItemRenderer`.
- Propriedades QML: `state` (string), `level` (0..1), `interactive` (bool), `running` (bool);
  método `flare()`. Estado desconhecido → aviso + mantém o atual.
- Desenho: **quads instanciados** (D3D não tem `gl_PointSize`). Buffer de instância com 12 floats
  por partícula (`aRand`, `aMeta`, `aFly`, como o zip) + buffer de 4 cantos. O vertex shader
  calcula o centro e o tamanho exatamente como o do zip e expande o quad pelo canto
  (`size * uPx` em pixels → NDC). O fragment usa o canto como `gl_PointCoord`. Blend aditivo pré-
  multiplicado como o zip (`SRC_ALPHA, ONE` / `ONE, ONE`), fundo transparente.
- Shader: `shaders/soul.vert`, `shaders/soul.frag` (GLSL 440 para `qsb`), adicionados ao
  `qt_add_shaders` existente. Remove do vertex o que só serve ao voo de montagem
  (`restHome`, `loose`, `fly`, `uCloud`, `uWedge`, `uCurEnds`, `uCurMids`, `uAsm`, `uBootAt`,
  `uLive`): o avatar nasce formado (`e = 1`). `stir`/`uTrail` ficam (interativo). Uniforms em um
  único UBO `std140`.
- Lógica portada do zip quase sem mudança: `soul_swarm` (mulberry32, mesma semente),
  `soul_tint` (`Tint`, `Mood`), `soul_touch`, constantes de `soul_generated.h` (sem o texto do
  shader).
- **Orçamento "Tiny"** para a ilha: ~1/3 do `Lite` = `{2000, 200, 5300, 1650, 120}` (~9.3k), com
  `uDensity` ajustado (`kDensityTiny`, calibrado a olho contra o `Lite` no mesmo tamanho).
- **Desempenho**:
  - 30 fps: o item pede `update()` por um `QTimer` de 33 ms só enquanto `running && isVisible()`.
  - Parado de verdade (sem timer, sem `update`) quando a ilha está recolhida, a mascote
    desligada, app em tela cheia, ou `running: false`. Relógio interno pausa e retoma sem salto
    (`dt` limitado a 0.1 s como no zip).
  - Buffers estáticos criados uma vez; por quadro só o UBO.
  - Meta medida: GPU < 1% com a ilha aberta e a Tama visível; 0% com a ilha fechada.

### Ilha (`qml/Island.qml`)
- Remove o `Mascot {}` da coluna do relógio; a coluna esquerda volta a 56 px
  (`sideWidth` sem a mascote), o relógio volta ao canto, `tabsTop` e alturas do layout vertical
  deixam de reservar espaço da mascote.
- Novo `SoulItem` **centralizado na borda de baixo** da ilha: base da chama rente à borda, o fogo
  subindo para dentro da faixa inferior; tamanho padrão 56 px de altura, largura pela proporção
  do quadro da alma (`kFrameMinWidth / (kFrameTop - kFrameBottom)`). No layout vertical (ilha na
  lateral), fica na borda voltada para dentro da tela, centralizada.
- A ilha ganha altura só o necessário para a Tama não cobrir conteúdo (ela fica numa faixa própria
  embaixo, sobreposta à borda).
- `running: island.mascotOn && island.contentT > 0 && !fullscreen`.
- `state: island.searchActive ? "thinking" : (Controles && Media.playing ? "happy" : "calm")`; com `idle.sleepy`, ritmo 0.6 (propriedade `pace` extra no `SoulItem`); `flare()` onde hoje há `alma.play(...)`.
- Config: "Tama-chan" (liga/desliga) e "Tamanho da Tama-chan" continuam; o tamanho passa a valer
  para a altura da Tama na borda (faixa 40–96, padrão 56).

### O que sai
- `qml/Mascot.qml`, `assets/alma/**` (24 MB), entradas de cópia de `assets/alma` no
  CMake/instalador se houver, `tools/mascot/` exceto o gerador de ícone (substituído, ver §3).

## 2. Site (`site/`)

- `lib/soul/` (TypeScript): `swarm.ts` (mulberry32 + `buildAvatarSwarm` com orçamentos
  `full/lite/tiny`), `tint.ts` (`Tint`, `Mood`), `touch.ts`, `states.ts`, `palettes.ts`,
  `shaders.ts` (GLSL ES 3.00 com `gl_PointSize` — WebGL tem pontos; mesmo corpo do shader do
  zip, sem o voo de montagem).
- `components/Soul.tsx` (client): canvas WebGL2; props `budget`, `state`, `cycle` (lista de
  estados para passear), `interactive`, `className`.
  - Cria o contexto só quando entra na tela (IntersectionObserver), pausa fora dela e com a aba
    oculta; 30 fps; DPR ≤ 2; libera o contexto ao desmontar.
  - `prefers-reduced-motion` ou sem WebGL2: mostra `/soul.png` (estático, §3).
  - `onPointerEnter` → `flare()`; com `interactive`, o cursor alimenta o `Touch`.
- Hero: `<Soul budget="tiny" interactive />` pequena ao lado do título (desktop; no mobile acima
  do título, menor).
- "Em breve": `<Soul budget="lite" cycle={['calm','thinking','happy']} interactive />` no lugar do
  `oi.webp`; remove `public/alma/**`.
- Testes (vitest): o `swarm.ts` gera os mesmos números do C++ (semente 1, primeiras partículas
  de cada parte — valores de referência impressos por um teste C++/`--dump` do app ou calculados
  do mulberry32 de referência), `Tint` (troca enfileirada), `Mood` (aproximação), estados.

## 3. Ícones, instalador, favicon

- App ganha `--grab <saida.png> [--size 1024] [--state calm] [--seconds 3]`: renderiza a alma
  offscreen (`QQuickRenderControl`/`QRhi` offscreen ou janela oculta) com fundo transparente,
  orçamento `Full`, e sai.
- `tools/icon/make_icon.py` (substitui `tools/mascot/make_icon.py`): do PNG gera
  - `assets/icon/tamashi.ico` (16, 24, 32, 48, 64, 128, 256; ≤ 32 px recorta o coração da chama);
  - `assets/icon/tamashi-256.png`, `tamashi-small.png`;
  - `installer/wizard.bmp` (164×314) e `installer/wizard-small.bmp` (55×58): alma sobre `#0e0e12`;
  - `site/public/icon.png` (favicon/logo) e `site/public/soul.png` (estático do site).
- `installer/tamashi.iss`: `WizardImageFile=wizard.bmp`, `WizardSmallImageFile=wizard-small.bmp`
  (o `SetupIconFile` já usa o `.ico`).

## Verificação
- App: build limpo; a Tama aparece na borda de baixo, branca; Pesquisa → roxo com a transição
  subindo do coração; abrir a ilha → flare; fechar a ilha → render para (medir GPU no Gerenciador
  de Tarefas: aberta < 1%, fechada 0%); tela cheia → para; mascote desligada → nada.
- Site: `npm test/typecheck/lint/build`; alma ao vivo no hero e no "Em breve"; para fora da tela;
  reduced-motion mostra o PNG; 375 px sem rolagem horizontal; sem erros de console.
- Ícones: `.ico` legível em 16/32 px; instalador gerado mostra as imagens novas.

## Riscos
- **Paridade visual RHI vs. GL**: quads instanciados podem diferir levemente dos pontos do GL
  (pontos grandes do halo eram cortados pelo limite de point size do driver; quads não). Aceito;
  calibrar `uDensity`/tamanhos a olho contra o demo do zip.
- **Transparência na ilha**: a ilha é translúcida; o blend aditivo sobre o fundo dela precisa ser
  conferido no tema claro/escuro.
- **Gerador TS × C++**: `Math.imul`/uint32 em JS exigem cuidado (`>>> 0`); o teste de paridade
  cobre.

## Decisões tomadas durante a execução (2026-10-14)
- **Posição final:** coluna da esquerda da ilha, logo acima do botão de energia (o usuário testou a borda de baixo e um rodapé próprio e preferiu a esquerda: ocupa menos espaço). A ilha tem o mesmo tamanho de com a Tama desligada.
- **Tamanho:** 28–48 px (padrão 36), encolhendo até 24 px se a coluna for curta.
- **Hover:** a Tama brilha mais (flare + nível 0.7 enquanto o cursor está em cima) em vez de espalhar partículas — no app e no site.
- **Ícone:** alma sobre quadrado arredondado escuro (#0e0e12), legível em fundo claro.
- **Menu do clique direito:** janela própria fora da ilha (sem cortar listas longas), fecha com clique fora via hook de mouse ativo só com o menu aberto.
