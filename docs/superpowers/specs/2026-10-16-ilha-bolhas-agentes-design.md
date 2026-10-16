# Ilha com bolhas, Claude Code, estilo flutuante e widgets nas bordas — plano

Data: 2026-10-16 · Status: **rascunho para alinhar** (nada implementado ainda)

Inspiração: [heyyczer/windows-dynamic-island](https://github.com/heyyczer/windows-dynamic-island)
(prints colados na conversa: pílula "Waiting for you", painel AI Agents, estilos Dynamic/Windows Island).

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
- **Várias bolhas do mesmo lado:** fila com prioridade (notificação > Claude > som > fixada); a de
  maior prioridade fica colada, as outras empilham para fora ou esperam. Decidir no alinhamento.
- **Nas laterais (ilha vertical):** bolhas em cima/embaixo da pílula em vez de esquerda/direita.

Config (`config/shell.json`), proposta:

```json
"island": {
  "position": "top",
  "collapsed": "clock",
  "style": "notch",
  "bubbles": {
    "left":  { "type": "app", "target": "C:\\...\\Spotify.exe" },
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
- **Borda vermelha:** `notifications.style` = `"bubble"` (padrão) | `"border"` (comportamento atual)
  | `"both"`. Assim dá para testar as duas sem apagar código.
- Config > Notificações ganha o seletor de estilo e "mostrar resumo".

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

## Fase 4 — Claude Code na ilha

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

- **Pílula recolhida com sessão ativa:** glifo do Claude (asterisco laranja) + status curto
  ("Waiting for you", "Editing Island.tsx") + contador de sessões + tempo do turno — o print 1.
  Notificação normal tem prioridade de 4 s e depois volta.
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

Cada fase vira seu par spec/plano em `docs/superpowers/` quando for implementada.

## Teste (por fase, no app rodando — o projeto não tem testes de UI)

- Bolhas em cima, embaixo e nas laterais; com e sem segundos; moldura fina e grossa.
- Música + notificação + Claude ao mesmo tempo: fila/prioridade sem bolhas se sobrepondo.
- Notificação com a ilha aberta: só conta, não anima. Tela cheia: nada roda.
- Hooks: Claude parado/fechado não deixa sessão fantasma (timeout por `SessionEnd` ou inatividade).
- Instalação dos hooks preserva o `settings.json` e a statusline existentes; desinstalar restaura.
- Recorte de clique: área fora das formas continua clicando nos apps de baixo.

## Para alinhar

1. **Várias bolhas à direita** (som + notificação + Claude): empilhar para fora, ou uma só que
   troca por prioridade?
2. **Borda vermelha:** sumir de vez depois do teste, ou manter como opção?
3. **Limites 5 h / semana:** só pela statusline (só no CLI), ou também a consulta com o token OAuth?
4. **Claude na pílula:** substitui a hora enquanto há sessão, ou divide (hora + bolha do Claude)?
5. **Responder permissão pela ilha** entra na primeira entrega do Claude ou fica para depois?
6. **Bolha esquerda:** um item só, ou vários fixados (como uma mini-barra)?
7. **Estilo flutuante:** a moldura some junto, ou continua com a pílula solta?
8. Por onde começar: proposta é **0 → 2 → 1** (bolhas + notificação, que é o que você quer testar
   primeiro), depois 4.
