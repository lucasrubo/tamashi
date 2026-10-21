# Ilha com bolhas, Claude Code, estilo flutuante e widgets nas bordas — plano

Data: 2026-10-16 · Status: alinhado · Fases 0 a 5 e 7 feitas (4 só os gráficos) · **Fases 4 e 4b feitas na v0.4.0** (ver [2026-10-20-claude-na-ilha-design.md](2026-10-20-claude-na-ilha-design.md)) · **Fase 6: mídia num canto da tela feita** · próximos widgets de borda a combinar

Inspiração: [heyyczer/windows-dynamic-island](https://github.com/heyyczer/windows-dynamic-island)
(prints colados na conversa: pílula "Waiting for you", painel AI Agents, estilos Dynamic/Windows Island).

## Decisões (alinhamento de 2026-10-16)

| Pergunta | Decisão |
|---|---|
| Várias bolhas do mesmo lado | **Empilham** para fora, a de maior prioridade colada na pílula |
| Borda vermelha da notificação | **Some de vez** (sem opção `"border"`) |
| Claude na pílula | **Só toma o lugar da hora quando chega aviso**; sessão rodando fica numa bolha |
| Responder permissão pela ilha | **Depois** (Fase 4b) |
| Bolha esquerda | **Quantas quiser** fixadas |
| Estilo flutuante | A moldura **não some** |
| Ordem | **0 → 2 → 1 → 3 → 7 → 4 → 5 → 6** |
| Uso do Claude | **Claude Desktop** (ver Fase 4: o que funciona lá) |
| Novo | **"Fixar no Tamashi" no botão direito do Explorer** (Fase 7) |

## Objetivo

1. **Bolhas laterais** na pílula recolhida: círculos colados à ilha, um de cada lado.
   - **Direita:** o visualizer de som (a bolha que já existe sai de dentro da pílula e vira bolha).
   - **Esquerda:** algo fixado pela pessoa: um app, um script ou um widget.
2. **Notificações sem a borda vermelha:** uma bolha à direita com a **Tama dentro**, pulsando em
   vermelho, e o **resumo em uma linha** na pílula quando chega notificação.
3. **Claude Code na ilha:** sessões rodando, status (esperando permissão, editando, pronto), uso
   (5 h / semana, tokens do dia) e os avisos do Claude como **animação da ilha**, não toast do Windows.
4. **Estilo "Windows Island"** (pílula flutuante com aro: fino, cinza, degradês, duas cores, brilho)
   ao lado do estilo atual (notch preso à moldura).
5. **Widgets nas bordas:** peças fixadas em cantos/bordas da tela, ex.: mídia no canto inferior
   direito que abre os controles no hover.

## O que já existe e muda

| Hoje | Onde | Vira |
|---|---|---|
| Bolha de som ao lado da hora, dentro da pílula (`AudioOrb`, `showOrb`, `pillLong + 16`) | `qml/Island.qml`, `qml/IslandWindow.qml` | Bolha **direita** separada da pílula (estilo "line" continua opção) |
| Borda vermelha que explode e pulsa (`glow`, `glowSpread`, `explode()`) | `IslandWindow.qml`, `shaders/frame.frag` | Desligada por padrão; fica como opção `notifications.style: "border"` |
| Tama (`SoulItem`, estado `"alert"` já é vermelho) só na ilha aberta | `Island.qml` | Também dentro da bolha de notificação, `quality: "tiny"` |
| Shader da moldura com **um** retângulo de ilha | `frame.frag` (`vec4 island`) | Lista fixa de formas (ilha + bolhas + widgets) unidas por smooth-min |
| Área de clique com **um** retângulo | `Shell::setInputRegion(window, th, r, QRectF)` | Aceita lista de retângulos |

## Arquitetura comum (Fase 0 — base para todo o resto)

- **Formas no shader:** `frame.frag` passa a receber até N (ex.: 8) formas `vec4 rect + float radius`
  num array do UBO, unidas à moldura e entre si por smooth-min. A bolha encosta na pílula e "gruda"
  (efeito gota), como a ilha já gruda na moldura. Formas com tamanho 0 não desenham.
- **Recorte de clique:** `Shell::setInputRegion` recebe `QVariantList` de retângulos e monta a região
  com `CombineRgn`. Mantém a assinatura antiga chamando a nova.
- **`IslandBubble.qml`:** item genérico (círculo do tamanho da profundidade da pílula, ~28 px),
  com `side: "left" | "right"`, `shown`, `content` (Component), `clicked()`. A janela calcula o
  retângulo de cada bolha a partir da caixa da pílula e manda para o shader e para o recorte.
  Entra e sai com a mesma mola da ilha.
- **Várias bolhas do mesmo lado:** empilham para fora, cada uma grudada na anterior; ordem por
  prioridade (notificação > Claude > som) à direita e pela ordem fixada à esquerda. Limite de
  largura: o que não cabe até ~1/3 da tela vira uma bolha "+N" que abre a lista.
- **Nas laterais (ilha vertical):** bolhas em cima/embaixo da pílula em vez de esquerda/direita.

Config (`config/shell.json`), proposta:

```json
"island": {
  "position": "top",
  "collapsed": "clock",
  "style": "notch",
  "bubbles": {
    "left":  [{ "type": "app", "target": "C:\\...\\Spotify.exe" }, { "type": "widget", "target": "cpu" }],
    "right": ["notifications", "claude", "sound"]
  }
}
```

## Fase 1 — Visualizer vira bolha direita

- `AudioOrb` sai de dentro do `pillClock` e vai para a bolha direita; a pílula volta ao tamanho
  fixo (some o `+16` de `pillLong`, o `+44` de `pillTall`), a hora fica sempre no centro.
- Opcional: capa do álbum (`Media`) como fundo da bolha, a bola de som por cima; clique abre os
  Controles.
- `AudioLevel.active` continua amarrado a "bolha visível".

## Fase 2 — Notificações: bolha com a Tama e resumo em uma linha

- **Bolha:** com `Notifications.unread > 0 || Windows.flashingCount > 0`, aparece a bolha direita
  com um `SoulItem` `state: "alert"` dentro (`running` só enquanto visível e sem app em tela cheia).
  Pulso vermelho = halo da bolha no shader + `soul.flare()` a cada chegada. Badge com a contagem
  (`99+`, como no print). Clique abre a aba de notificações (`markRead`).
- **Resumo em uma linha:** em `Notifications.arrived(app, title, body)` a pílula estica ao longo
  da borda (mesma mola) e mostra `ícone · App — título` por ~4 s, depois volta à hora. Chegando
  várias seguidas, fila curta (mostra a última e "+2").
- **Borda vermelha sai de vez:** some `glow`/`glowSpread`/`explode()`/`pulse` de `IslandWindow.qml`
  e o trecho do brilho em `frame.frag`. O "acender forte de novo a cada 25 s" passa para a bolha.
- Config > Notificações ganha "mostrar resumo na ilha".

## Fase 3 — Bolha esquerda fixável

Tipos:

| `type` | Mostra | Clique |
|---|---|---|
| `app` | Ícone do app (`appiconprovider`) | Abre/foca o app (reusa `AppSearch`/`WindowList`) |
| `script` | Ícone ou glifo escolhido; opcional: texto curto da saída | Roda o comando (`QProcess`, sem console) |
| `widget` | Embutidos: CPU/RAM (`Hardware`), bateria, capa da mídia, Claude | Abre o painel daquele widget |

- Script com saída: `"interval": 30` roda de tempos em tempos e mostra a 1ª linha (ex.: tempo,
  build). Timeout e sem rodar com tela cheia.
- Config > Ilha: "Bolha da esquerda" com escolher app (lista da Pesquisa), comando, ou widget.

## Fase 4 — Claude Code na ilha (4 e 4b feitas na v0.4.0, ver [2026-10-20-claude-na-ilha-design.md](2026-10-20-claude-na-ilha-design.md))

### Claude Desktop: o que funciona

O Claude Desktop tem dois mundos, e só um deles deixa rastro no PC:

| No Desktop | Hooks (`~/.claude/settings.json`) | Transcripts (`~/.claude/projects`) | Statusline |
|---|---|---|---|
| Aba **Code** (Claude Code local) | Devem funcionar (é o mesmo motor do Claude Code) — **conferir na máquina** | Devem existir — **conferir** | Não roda (como nas extensões de IDE) |
| **Chat** normal | Não existe | Não existe (conversa fica na nuvem) | — |

Consequências:

- Sessões, status ("Editing…", "Waiting for you"), avisos e tokens do dia: OK para o que roda na
  aba Code, via hooks + transcripts.
- **Limites 5 h / semana:** sem statusline no Desktop, a única fonte é o endpoint de uso da
  Anthropic (o mesmo do `/usage`) com o token OAuth local. Precisa confirmar **onde** o Desktop guarda
  esse token no Windows (`~/.claude/.credentials.json` ou cofre do sistema). Se não houver token
  acessível, o card de limites fica oculto e mostramos só tokens.
- Conversas de chat comum não aparecem; no máximo dá para saber se o app está aberto/em foco.
- **Task 0 da Fase 4 (antes de codar):** no seu PC, rodar uma sessão na aba Code e conferir se o
  hook dispara (um hook que grava num arquivo), se o `.jsonl` aparece e onde está a credencial.
  Script: `scripts/claude-check.ps1` (só lê; `-InstallTestHook` / `-RemoveTestHook` para o hook,
  com backup do `settings.json` e sem mexer nos hooks que já existem).

### Como os dados chegam

- **Servidor local** `127.0.0.1:<porta>` (padrão 5199, só localhost) em C++ (`QTcpServer` simples
  ou `QHttpServer`, que entraria nos `find_package`). Rota `POST /claude/hook` → 204.
- **Hooks do Claude Code** instalados pelo Tamashi em `~/.claude/settings.json` (com backup antes de
  mudar; botão "Instalar/Atualizar integração" em Config): `SessionStart`, `UserPromptSubmit`,
  `PreToolUse`, `PostToolUse`, `Notification`, `Stop`, `SessionEnd`. Cada hook é um `curl`/
  `powershell` curto que manda o JSON do hook; timeout curto para nunca travar o Claude.
- **Statusline bridge:** a statusline do Claude Code recebe JSON com modelo/custo/limites; um
  script de ponte manda para o servidor e repassa para a statusline que a pessoa já tinha.
- **Tokens do dia / 7 dias / 5 h:** lidos dos transcripts locais `~/.claude/projects/**/*.jsonl`
  (`message.usage`: input, output, cache read, cache write), incremental (guarda offset por arquivo).
- **Limites 5 h / semana:** pela statusline. Consulta direta à API com o token OAuth de
  `~/.claude/.credentials.json` (como o projeto de referência faz) fica **opcional e desligada**
  até decidirmos — mexe em credencial.

### `ClaudeService` (singleton QML)

- `sessions`: `{id, project (nome da pasta do cwd), status: "working"|"waiting"|"done"|"idle",
  activity ("Editing Island.tsx", "Running bun test"), lastPrompt, startedAt, model}`.
- `usage`: `{session5h, week7d, resets5h, resets7d, tokensToday, responsesToday, byDay[7], last5h}`.
- `waitingCount`, sinal `attention(sessionId, text)` (permissão / pergunta / terminou).

### Na ilha

- **Sessão ativa (sem aviso):** bolha à direita com o glifo do Claude (asterisco laranja girando
  enquanto trabalha, ponto amarelo esperando, check verde pronto) e o número de sessões. A hora
  continua na pílula.
- **Chegou aviso (permissão, pergunta, terminou):** aí sim toma o lugar da hora: glifo + "Waiting
  for you" / "Pronto: landing-page" + contador + tempo do turno — o print 1. Fica até o aviso ser
  visto (clique ou foco no app) ou ~8 s para "terminou".
- **Avisos do Claude = animação da ilha:** hook `Notification` / `Stop` → a pílula pulsa em laranja
  e mostra a linha; nada de toast do Windows. Desligar o canal de notificação do próprio Claude Code
  na instalação (`preferredNotifChannel` — conferir o valor certo na doc atual).
- **Aba "Agentes"** (ilha aberta), como o print 2: card de uso 5 h / 7 d com barras e reset, card
  de tokens do dia, gráfico de 7 dias, lista "Agora" com cada sessão (status, atividade, contexto %,
  timer). Clique na sessão abre a pasta no VS Code/terminal.
- **Depois (Fase 4b):** responder permissão pela ilha (Permitir / Sempre / Negar) com o hook
  esperando a resposta. Fica fora da primeira entrega.

## Fase 5 — Estilo "Windows Island" (flutuante)

- `island.style`: `"notch"` (atual, preso à moldura) | `"floating"` (pílula solta, a ~8 px da borda,
  sem fundir com a moldura; a moldura pode até ficar oculta).
- Aro (`island.rim`), desenhado no `frame.frag` como faixa do SDF da ilha:
  - `color`: `"hairline"` | `"gray"` | preset (`"apple"`, `"aurora"`, `"sunset"`, `"ocean"`,
    `"claude"`, `"neon"`, `"mono"`) | `["#c1", "#c2"]`.
  - `width`: `"thin"` (1 px) | `"medium"` (2 px) | `"thick"` (3 px).
  - `animated`: degradê girando em volta (ângulo + `time`); `glow`: halo externo na cor do aro.
- Presets ficam em `config/tokens.json` (`rimPresets`). Config > Aparência ganha prévia ao vivo.
- Abas em ícones embaixo no modo flutuante (como o print 3) — avaliar depois do básico.
- As bolhas da Fase 0 também ganham aro quando o estilo é flutuante.

## Fase 6 — Widgets nas bordas da tela

- `widgets`: lista de `{type, anchor}` com `anchor` em bordas/cantos (`"bottom-right"`, `"left"`...).
  Primeiro widget: **mídia** no canto inferior direito.
- Recolhido: uma "aba" pequena colada na moldura (mesma fusão por smooth-min, Fase 0) com a capa
  ou a bola de som. Hover (com o mesmo atraso da ilha) abre um cartão com `MediaCard` (controles,
  progresso). Sai do hover → recolhe.
- Mesma `IslandWindow` por monitor (as formas entram no mesmo shader e no mesmo recorte de clique);
  cada widget é um item próprio, não uma janela.
- Próximos candidatos: Claude, calendário, CPU, script.

## Fase 7 — "Fixar no Tamashi" no botão direito do Explorer

Como o "Abrir com Code": uma entrada no menu de contexto que fixa o item numa bolha da esquerda.

- **Registro (por usuário, sem admin)**, criado pelo instalador (`[Registry]` em
  `installer/tamashi.iss`, `uninsdeletekey`) e por um botão em Config (para quem não reinstalar):
  - `HKCU\Software\Classes\*\shell\Tamashi` — arquivos (exe, lnk, ps1, bat, qualquer um)
  - `HKCU\Software\Classes\Directory\shell\Tamashi` — pastas
  - `HKCU\Software\Classes\Directory\Background\shell\Tamashi` — fundo da pasta aberta (fixa a pasta)
  - `MUIVerb = "Fixar no Tamashi"`, `Icon = tamashi.exe,0`,
    `command = "...\tamashi.exe" --pin "%1"` (`%V` no fundo da pasta).
- **`--pin <caminho>` em `main.cpp`:** como o `--quit`, não sobe outra instância: acha a janela
  `TamashiHotkeys` e manda o caminho por `WM_COPYDATA`; a instância aberta adiciona em
  `island.bubbles.left`, salva a config e a ilha mostra a bolha nova com um "pop". Tamashi fechado:
  grava na config e sai.
- **Tipo pelo caminho:** `.exe`/`.lnk`/`.url` → `app`; `.ps1`/`.bat`/`.cmd`/`.py` → `script`; pasta →
  abre no Explorer; outro arquivo → abre com o app padrão. Mandar de novo um caminho já fixado
  desafixa (com aviso de uma linha na ilha).
- **Windows 11:** entradas clássicas do registro aparecem em "Mostrar mais opções" (Shift+F10).
  Ficar no menu novo exige `IExplorerCommand` + pacote esparso assinado (ou Modo Desenvolvedor) —
  fica para depois; é assim que o "Abrir com Code" do VS Code aparece no menu novo.

## Ordem sugerida e tamanho

| # | Fase | Depende de | Tamanho |
|---|---|---|---|
| 0 | Formas múltiplas no shader + recorte com N retângulos + `IslandBubble` | — | M |
| 1 | Som na bolha direita | 0 | P |
| 2 | Notificação: bolha com Tama, resumo em uma linha, estilo da borda | 0 | M |
| 3 | Bolha esquerda fixável (app, script, widget) | 0 | M |
| 4 | Claude Code: servidor, hooks, transcripts, pílula, aba Agentes | 0 (bolha), 2 (fila de avisos) | G |
| 5 | Estilo flutuante com aro | 0 | M |
| 6 | Widgets nas bordas (mídia primeiro) | 0 | M |
| 7 | "Fixar no Tamashi" no Explorer | 3 | P |

Ordem escolhida: **0 → 2 → 1 → 3 → 7 → 4 → 5 → 6** (a Fase 4 começa pela Task 0 de verificação
no Claude Desktop).

Cada fase vira seu par spec/plano em `docs/superpowers/` quando for implementada.

## Teste (por fase, no app rodando — o projeto não tem testes de UI)

- Bolhas em cima, embaixo e nas laterais; com e sem segundos; moldura fina e grossa.
- Música + notificação + Claude ao mesmo tempo: fila/prioridade sem bolhas se sobrepondo.
- Notificação com a ilha aberta: só conta, não anima. Tela cheia: nada roda.
- Hooks: Claude parado/fechado não deixa sessão fantasma (timeout por `SessionEnd` ou inatividade).
- Instalação dos hooks preserva o `settings.json` e a statusline existentes; desinstalar restaura.
- Recorte de clique: área fora das formas continua clicando nos apps de baixo.

## Ainda em aberto

1. Fase 4 depende da verificação no Claude Desktop (hooks, transcripts e credencial).
2. Fase 7 no menu novo do Windows 11 (`IExplorerCommand` + pacote esparso): vale o custo depois?
