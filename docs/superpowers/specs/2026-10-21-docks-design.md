# Docks: janelas abertas e lançadores fora da ilha

Data: 2026-10-21 · Status: aprovado · Backlog #3 (`public.backlog`)

## Por quê

A ilha virou o lugar da produtividade: Claude, notificações, respostas rápidas. As janelas abertas
("abas abertas") disputam esse espaço e, com a barra do Windows tomada pelo Tamashi, não têm um lugar
fixo e sempre à mão. A ideia é tirar as janelas da ilha e pôr em **docks**: barras separadas, presas
a uma borda da tela, cada uma com o seu jeito. Faz parte do Tamashi ser **todo customizável**
(referência: lumabar.xyz).

## Objetivos

1. **Várias docks ao mesmo tempo.** Exatamente uma é **a dock das janelas** (a pessoa escolhe qual;
   há uma por padrão). As outras são **docks lançadoras**: apps fixados e, se quiser, widgets.
2. **Cada app pertence à dock de onde foi aberto.** Aberto por uma dock lançadora, as janelas dele
   aparecem só nela, não na dock das janelas. Aberto por outro caminho (Iniciar, atalho, Pesquisa
   da ilha, outro app), vai para a dock das janelas.
3. **Posição livre ao longo de qualquer borda** (não só canto/meio), gravada. Cada dock **presa à
   borda** ou **solta** (flutuando a um vão da moldura).
4. **Comportamento por dock:** sempre aberta · sempre escondida (aparece com o mouse na borda) ·
   esconde quando há janela maximizada (aparece com o mouse na borda).
5. **Visual por dock, separado da ilha:** estilo (moldura, escuro, claro, vidro) e forma (pílula do
   tamanho do conteúdo ou a borda inteira).
6. **Widgets dentro das docks:** os painéis que hoje vão para a borda (mídia, notificações,
   calendário, bandeja, energia, controles, notas, áreas de trabalho). **Claude fica sempre na ilha.**

## Fora do escopo (agora)

- O modal "Organizar widgets" (outra sessão; ela usa o modelo e a API daqui).
- Dock em posição livre no meio da tela (sem borda).
- Pré-visualização em miniatura das janelas ao passar o mouse.
- Arrastar arquivo sobre um ícone para abrir com aquele app.

## Anti-objetivos

- A dock **não** pode roubar foco nem teclado (mesma regra das janelas da ilha:
  `WindowDoesNotAcceptFocus`).
- Clique que abre app **nunca** chama ShellExecute dentro do handler (crash de laço aninhado):
  sempre `launch::openLater`.
- Não mexer no comportamento atual de quem **não** usa docks além do que está em "Migração".

---

## Modelo de dados (shell.json) — contrato com o "Organizar widgets"

Tudo fica em `docks` no `shell.json` do usuário. O padrão (`config/shell.json`) traz uma dock.

```jsonc
"docks": {
  // Liga/desliga todas as docks (Config > Docks). Desligado: nada de dock na tela e a aba
  // Apps volta a ser o lugar das janelas, como antes.
  "enabled": true,
  // id da dock das janelas. Se apontar para uma dock que não existe, vale a primeira da lista.
  "windowsDock": "main",
  "list": [
    {
      "id": "main",              // estável, gerado ("d" + 6 letras/números); nunca reaproveitado
      "name": "Janelas",         // só para a Config e menus
      "screen": "",              // nome da tela (QScreen::name); "" = a principal
      "edge": "bottom",          // "top" | "bottom" | "left" | "right"
      "offset": 0.5,             // 0..1: centro da dock ao longo da borda (0 = esquerda/cima)
      "attach": "glued",         // "glued" (presa à moldura) | "floating" (solta, com vão)
      "behavior": "maximized",   // "always" | "autohide" | "maximized"
      "style": "frame",          // "frame" | "dark" | "light" | "glass"
      "shape": "pill",           // "pill" (tamanho do conteúdo) | "full" (a borda inteira)
      "iconSize": 40,            // 32 | 40 | 48
      "group": false,            // agrupar janelas do mesmo app num bloco (como apps.group)
      "locked": false,           // posição travada: arrastar o fundo não move (o menu continua)
      "apps": true,              // false = dock só de widgets (sem apps nem separador); a dock
                                 // das janelas sempre mostra os apps
      "pinned": [                // apps fixados, na ordem (mesmo formato de apps.pinned)
        { "aumid": "", "exe": "C:/Program Files/.../app.exe", "name": "App" }
      ],
      "widgets": ["media", "calendar"]  // painéis nesta dock, na ordem, depois dos apps
    }
  ]
}
```

Regras do contrato:

- **Listas inteiras.** `Config.setValue` só sabe entrar em mapas; quem muda uma dock regrava
  `docks.list` inteira. Para não espalhar isso, toda escrita passa pelo singleton `Docks` (abaixo).
- **Um painel mora num lugar só:** na ilha (nenhum lugar), num lugar da borda
  (`widgets.corners`, como hoje) **ou** numa dock (`docks.list[i].widgets`). Se a config repetir,
  vale a dock (a primeira na ordem da lista) e o painel some do lugar da borda. `Docks.placeWidget`
  sempre tira o painel dos outros lugares ao pôr num novo.
- **Ids de widget aceitos numa dock:** os painéis de `IslandWindow.panelNames` (menos `claude`) e
  ainda `cpu`, `ram`, `battery` (botão com o número, como as bolhas) e `search` (botão que abre a
  Pesquisa da ilha). `apps` não é widget de dock: as janelas abertas são a própria dock das janelas.
- **`claude` nunca entra numa dock**: `placeWidget("claude", …)` é recusado; um `"claude"` escrito
  à mão em `widgets` é ignorado.
- Valores desconhecidos ou faltando caem no padrão do campo (o `Docks` normaliza ao ler); ids
  repetidos: a segunda dock ganha id novo.
- A dock das janelas também pode ter `pinned` e `widgets` (é uma dock como as outras, só que
  também recebe as janelas sem dono). Ela sempre mostra os apps: `set(id, "apps", false)` nela é
  recusado e `setWindowsDock` volta `apps` para `true` na dock escolhida.
- `locked` e `apps` só valem como bool; qualquer outra coisa cai no padrão (`false` / `true`).
- **Lugar da borda coberto por uma dock fica sem painel.** Cada lugar de `widgets.corners` ocupa
  um trecho da borda: os cantos (`top-left`…) os primeiros/últimos **200 px** da borda e
  pertencem às **duas** bordas que tocam; os do meio (`top`, `left`…) o centro **± 140 px**. Um
  lugar fica **bloqueado** numa tela quando o corpo de uma dock daquela tela e borda cruza esse
  trecho (o corpo real, medido pela janela da dock; dock escondida também conta). Fora do
  Estender (`screens.widgets != "extend"`) os lugares valem em todas as telas e a referência é a
  principal; no Estender, a tela do painel é `widgets.screens[painel]` (ou a principal, como o
  `IslandWindow.screenOf`). O lugar da própria ilha não conta (lá o painel está na ilha).
  - O Organizar widgets (`WidgetRegistry.accepts/moveTo`) e o menu de enviar **recusam** um lugar
    bloqueado e mostram-no apagado com a dica "Uma dock está aqui".
  - Painel que **já estava** num lugar que ficou bloqueado (dock movida para lá, config carregada)
    **entra na dock** que cobre o lugar (`placeWidget(painel, dock, -1)`; com duas, a que cobre
    mais). O `Docks` faz isso sozinho, 300 ms depois de os trechos ou a config mudarem.
    `claude` não entra em dock: fica onde está (só vai para o log).

### API para QML (`Docks`, singleton C++)

```text
Docks.enabled            bool           (docks.enabled)
Docks.list               var            docks normalizadas (com padrões preenchidos)
Docks.windowsDock        string         id efetivo da dock das janelas
Docks.add(init) → id                    nova dock (init: campos opcionais; padrão = lançadora,
                                        borda de baixo, vazia); devolve o id
Docks.remove(id)                        apaga; as janelas dela voltam para a dock das janelas;
                                        os widgets voltam para a ilha. A última dock não sai
                                        (desliga-se pelo enabled).
Docks.set(id, key, value)               muda um campo (edge, offset, attach, behavior, style,
                                        shape, iconSize, group, name, screen, pinned, locked,
                                        apps); apps=false na dock das janelas é recusado
Docks.setWindowsDock(id)
Docks.placeWidget(panel, dockId, index) põe o painel na dock (index -1 = no fim) e tira de
                                        widgets.corners e das outras docks; dockId "" = tira das
                                        docks (volta para a ilha, a não ser que esteja num canto)
Docks.widgetDock(panel) → id | ""
Docks.setSpan(dock, screen, edge, start, end, length)
                                        a janela da dock informa o trecho do corpo dela ao longo
                                        da borda (px lógicos, do começo da borda) e o comprimento
                                        da borda; screen "" = saiu
Docks.blockedSpots(screen) → [spot]     lugares da borda cobertos por uma dock naquela tela
Docks.dockAtSpot(spot, screen) → id|""  a dock que cobre aquele lugar
Docks.blocked                var        { tela: [spot] } (para bindings; muda com spansChanged)
signal changed()
signal spansChanged()
```

A janela de cada dock usa um modelo próprio, `DockApps { dock: "<id>" }` (QML), com os mesmos
papéis e métodos do `Windows` de hoje (pin, unpin, moveRow, launchPin, activateRow…), filtrado
para aquela dock. O `Windows` singleton continua existindo e é a visão de **todas** as janelas.

---

## Dono de cada janela

O dono é guardado **por janela (HWND)**, em memória, e compartilhado por todos os modelos:

1. **Abriu pela dock D** (clique num fixado parado, "Nova janela", item da Jump List): o Tamashi
   anota `{D, app (AUMID ou exe), hora}`. A **próxima janela nova** daquele app que aparecer em até
   30 s pertence a D (e a anotação é consumida).
2. **Janela nova do mesmo app e do mesmo processo da janela em foco**, e a em foco é de D: também
   é de D (o Ctrl+N no Word/Chrome que está na dock fica na dock; o Ctrl+N no Chrome sem dono fica
   sem dono, mesmo sendo o mesmo processo). Só conta janela que entraria no Alt+Tab. Hospedeiros
   de vários apps (`explorer.exe`, `ApplicationFrameHost.exe`) não herdam por processo, só pela
   regra 1. *(Decisão minha.)*
3. **Qualquer outra janela nova:** sem dono → aparece na dock das janelas.
4. A regra 1 vem antes da 2: o Chrome aberto pelo Iniciar (sem dono) e depois clicado na dock
   lançadora abre uma janela nova que é da dock; as antigas continuam na dock das janelas.
5. **Mudar de dono à mão:** arrastar o bloco de uma dock para outra, ou o menu do botão direito
   "Mover para ▸ <dock>". Só docks que mostram apps são destino (uma dock só de widgets não lista
   janelas: a janela sumiria de todas).
6. **Dock apagada** ou que virou a dock das janelas: as janelas dela ficam sem dono.
7. **Tamashi reiniciou** (a memória se perde): uma janela aberta cujo app está fixado em
   **exatamente uma** dock lançadora volta para ela; as outras ficam sem dono. *(Decisão minha:
   evita gravar HWNDs em disco.)* Docks só de widgets não contam.
8. **Dono que virou dock só de widgets** (`apps: false`): a janela conta como sem dono e aparece
   na dock das janelas (`dockcore::showsIn`); o dono fica guardado e volta a valer se a dock
   voltar a mostrar os apps. Apagar a dock das janelas faz a primeira que sobra virar a das
   janelas, com `apps` de volta a `true` (como "Esta é a dock das janelas").

O que cada dock mostra:

- **Dock lançadora:** os fixados dela, na ordem (aberto = as janelas que são dela; fechado = atalho),
  depois as janelas dela que não casam com nenhum fixado (abertas pela Jump List, por exemplo),
  depois os widgets.
- **Dock das janelas:** os fixados dela + **todas as janelas sem dono**, como a aba Apps faz hoje,
  depois os widgets.
- Clique num fixado com janelas **daquela dock**: foca (ou minimiza / passa para a próxima, como
  hoje). Fixado sem janelas daquela dock — mesmo que o app esteja aberto na dock das janelas —
  abre uma janela nova, que passa a ser da dock.
- "Fixar" num bloco fixa **na dock onde o bloco está**.

### A ilha e a aba Apps

- A **aba Apps continua** e mostra **todas** as janelas (de todas as docks), com os fixados de
  `apps.pinned`. Sem docks (desligadas, ou nenhuma dock que mostre apps na tela) ela é o seletor
  do **Win+Tab / Alt+Tab**, como antes.
- Com docks ligadas, o ícone "Apps" **sai da barra de abas da ilha** por padrão (as janelas estão na
  dock). Quem quiser a aba de volta liga em Config > Ilha.

### Win+Tab / Alt+Tab na dock

Com docks ligadas e pelo menos uma dock que mostra apps na tela (sem app em tela cheia na tela
dela), o Win+Tab e o Alt+Tab andam **pelas docks** e a ilha não abre (`DockTaskView.qml`, um só,
no `Main.qml`; a `IslandWindow` pergunta `claims()` e sai cedo). Uma ilha que já estava no Win+Tab
dela termina nela.

- **O que entra:** as docks que mostram apps e estão na tela, na ordem: a das janelas, depois as
  outras na ordem de `Docks.list`. Em cada uma, as linhas na ordem, só as com janela aberta
  (fixados parados ficam de fora, como no `AppsTab.runningStep`).
- **Começo:** a linha aberta seguinte à que está em foco, dando a volta pelas docks (Shift: a
  anterior). Nada para selecionar: nada acontece.
- **Andar:** Tab +1, Shift+Tab −1; setas ±1 ao longo da dock (esquerda/direita na horizontal,
  cima/baixo na vertical; a outra direção também anda um).
- **A seleção é a janela** (a que representa a linha, `hwndAt`), não o índice: uma janela que
  abre ou fecha no meio não troca a selecionada; a linha sai dela na hora (`rowOfWindow`).
- **Começar** fecha os menus e popovers abertos das docks que entram (a vigia do clique fora é
  uma só e passa a ser do seletor).
- **Soltar o Alt/Win:** `activateRow` da linha da janela guardada na dock dela, no próximo giro
  do laço (`Qt.callLater`); se ela fechou, nada abre. A janela já em foco, sozinha no bloco, fica como está (activate a minimizaria).
- **Visual:** as docks que entram ficam à mostra (`taskHeld` no `held`) e sobem
  (`Docks.raiseWindows`); o bloco selecionado ganha aro de 2 px em `text.accent` (raio do bloco),
  escala 1.08 e a dica com o título, animados.
- **Sair sem abrir:** Esc (o hook engole e manda `Shell.taskViewCancel`; o Alt/Win solto depois
  continua sem menu do app nem Iniciar), clique fora ou na dock, a ilha abrindo, docks
  desligadas. Soltar sem nada selecionado só encerra.
- Pesquisa, bolhas fixadas, alerta de app piscando: sem mudança (usam o `Windows` global).
- Dock com `widgets`: o botão daquele painel some da ilha, como acontece hoje com os cantos.

---

## Como a dock aparece

### Janela

Cada dock é **uma janela própria** (`DockWindow.qml`), na tela dela, sem moldura, sempre no topo,
sem foco, ferramenta (fora do Alt+Tab) — não é desenhada pelo shader da moldura. Motivos: visual
separado (vidro com desfoque de verdade só funciona numa janela própria), posição livre, sem limite
de vagas no shader. A área de clique é recortada no formato da dock (como a ilha faz com
`setInputRegion`). `Main.qml` cria as janelas a partir de `Docks.list`. Com app em tela cheia na
tela dela, a dock some (como a ilha).

### Posição

- Uma borda + `offset` (0..1) ao longo dela. A dock nunca passa das pontas: o centro é limitado para
  ela caber inteira entre os cantos da moldura.
- **Mover:** arrastar pelo fundo da dock (fora dos ícones) — ela segue o mouse grudada na borda
  mais próxima, troca de borda ao chegar perto de outra (vira vertical nas laterais) e grava ao
  soltar. Arrastar um ícone continua reordenando.
- **Presa (`glued`):** encosta na faixa da moldura. No estilo `frame` ela tem a cor da moldura e
  as duas curvas de encaixe (côncavas) nas pontas, como a ilha no estilo entalhe.
- **Solta (`floating`):** a `frame.thickness + 8` px da borda, os quatro cantos redondos e o aro
  (como a ilha solta).
- **Lado sem moldura** (Config > Moldura): presa encosta na borda da tela (faixa 0), sem as curvas
  de encaixe; a área de hover do `autohide` vira uma faixa de 4 px. *(Decisão minha.)*
- **Lugar da borda:** não divide; o lugar que a dock cobre fica bloqueado e o painel que estava lá
  entra na dock (ver "Regras do contrato").
- **Divide a borda com a ilha ou outra dock:** v1 não empurra nem empilha; elas
  podem se sobrepor e a dock fica por cima (ela precisa da faixa de hover na moldura para reaparecer; a regra de escorregar para fora da ilha ao soltar deixa a sobreposição rara). Ao soltar um arraste em cima da ilha, a dock escorrega
  para o lado mais próximo dela. *(Decisão minha.)*
- `shape: "full"`: ocupa a borda inteira entre os cantos da moldura, conteúdo centrado no `offset`
  (o arraste continua movendo o conteúdo).

### Comportamento

| `behavior` | O que faz |
|---|---|
| `always` | Sempre à mostra. Presa: reserva a profundidade dela na área de trabalho estendendo a AppBar daquela borda — a **borda inteira**, como a barra do Windows (uma AppBar não reserva só um trecho). *(Decisão minha.)* Só com o Tamashi assumindo a barra do Windows (`taskbar.takeOver`), que é quando as AppBars existem. Solta: não reserva. |
| `autohide` | Escondida; sobra só a área de hover (a faixa da moldura no trecho da dock). Mouse lá → aparece após `island.hoverDelayMs`; saiu → some após `island.collapseDelayMs`. Não reserva. |
| `maximized` *(padrão)* | À mostra; some quando há janela **maximizada** (não minimizada, visível, na mesma tela) e volta com o mouse como no `autohide`. Não reserva. |

Escondida = desliza para dentro da moldura com a mola de `anim.spring` (presa) ou some com fade +
escala (solta). Menu aberto, arraste ou popover de widget abertos seguram a dock à mostra.

- **Win mostra as docks escondidas.** A ilha da tela aberta pelo teclado (Win, atalho) ou no
  Win+Tab/Alt+Tab (`IslandWindow.keyboardOpen`) segura à mostra as docks `autohide`/`maximized`
  daquela tela até a ilha recolher. Passar o mouse na ilha não mostra. No Win+Tab/Alt+Tab pelas
  docks, todas as que entram ficam à mostra até soltar.
- **Traço na borda.** Escondida (conteúdo já fora), a dock desenha um traço curto e redondo no
  meio do trecho dela, dentro da faixa de hover (como o traço do painel recolhido da borda):
  espessura `max(2, min(3, frame.thickness * 0.3))`, 28 px (40 com o mouse), cor
  `text.primary` a 22% (55% com o mouse), animado. À mostra, nada.
- **Travada (`locked`):** arrastar o fundo não move; o botão direito continua.

### Visual (`style`, `shape`, `iconSize`)

| `style` | Fundo |
|---|---|
| `frame` | Cor da moldura (`frame.color`/`frame.opacity`) — parece parte dela. |
| `dark` | Quase preto, opaco, aro fino claro. |
| `light` | Quase branco, opaco, ícones e textos escuros. |
| `glass` | Translúcido com aro claro, sem desfoque nesta versão (o desfoque do Windows não respeitou o formato da dock); desfoque de verdade fica para depois. |

Blocos: ícone do app (`iconSize`), ponto embaixo = janela aberta (vários pontos = várias, até 3),
realce = em foco, pulso vermelho = pedindo atenção (piscando). Nome do app na dica ao passar o mouse.
Menu do botão direito do bloco = o mesmo da aba Apps + "Mover para ▸".

### Widgets na dock

Depois dos apps, um separador fino e um botão redondo por widget (o glifo de `panelGlyphs`; a mídia
mostra a capa pequena quando há algo tocando). Clique abre o painel num **popover** grudado na dock
(janela própria acima/ao lado dela, com o mesmo estilo da dock), usando os mesmos componentes do
`EdgeWidget` (MediaCard, CalendarTab, TrayTab…). Clique fora ou de novo no botão fecha.

### Menu do fundo da dock (botão direito)

Comportamento ▸ · Estilo ▸ · Forma ▸ · Presa/Solta · Travar/Destravar posição · Tamanho dos
ícones ▸ · Mostrar apps · Adicionar widget ▸ · Mover para a tela ▸ · "Esta é a dock das janelas" ·
Nova dock · Nova dock só de widgets · Apagar dock · Config de docks…

"Adicionar widget ▸" lista os widgets aceitos numa dock que não estão nela (os nomes de `Panels`
mais CPU, memória, bateria e Pesquisa) e põe o escolhido no fim (pelo `WidgetRegistry.moveTo`,
que chama `Docks.placeWidget(id, dock, -1)` e tira a forma da ilha). Uma dock só de widgets vazia
mostra um "+" no meio que abre esse submenu.

### Config > Docks

Liga/desliga, lista de docks (nome, qual é a das janelas, adicionar/apagar) e, para a selecionada,
os mesmos campos do menu (incluindo "Mostrar apps", desligado na dock das janelas, e "Travar
posição"). Mostrar a aba Apps na ilha fica em Config > Ilha.

---

## Migração (primeira vez com a versão de docks)

Decidido pela pessoa: **instalação nova vem com docks ligadas; quem já usa recebe desligadas** e
liga em Config > Docks.

- O padrão (`config/shell.json`) traz `docks.enabled: true` e a dock `main` (dock das janelas,
  embaixo no meio, presa, `maximized`, `frame`, pílula, sem fixados).
- Ao iniciar, se o `shell.json` do usuário **existe** e não tem `docks`, é alguém que já usava:
  grava `docks.enabled: false` e, na dock `main`, `pinned` = o `apps.pinned` atual (para quando
  ligar, os fixados já estarem lá). Sem `shell.json` do usuário = instalação nova: nada a gravar.
- `apps.pinned` continua sendo dos fixados da aba Apps (Win+Tab sem docks).

## Onde mexe no código

- `src/windows/windowlist.*`: o enumerar/ganchos viram compartilhados entre instâncias; mapa de
  dono por HWND + anotações de lançamento; `WindowList` ganha `dock` (vazio = visão global) e um
  tipo instanciável `DockApps`.
- `src/windows/docks.*` (novo): singleton `Docks` (config normalizada, escrita, `placeWidget`,
  janela maximizada por tela, reserva de espaço).
- `src/shell/taskbar.cpp`: AppBar da borda estendida pela profundidade das docks `always` presas.
- `qml/dock/DockWindow.qml`, `DockTile.qml`, `DockWidgetButton.qml`, `DockMenu.qml` (novos);
  `qml/Main.qml` (instancia); `qml/island/IslandWindow.qml` (painéis em docks saem da ilha);
  `qml/island/Island.qml` (aba Apps fora da barra com docks); `qml/config/DocksSettings.qml`.
- O conteúdo dos painéis (componentFor do `EdgeWidget`) vira um componente compartilhado.

## Limitações conhecidas

- **Lugares cobertos fora do Estender:** com os painéis espelhados (não Estender), os lugares da
  borda valem em toda tela e a referência é a principal: só docks da tela principal bloqueiam
  lugares (uma dock numa tela secundária não bloqueia nada).
- **A dock cresce:** o trecho coberto acompanha o comprimento da dock; uma dock que cresce (mais
  apps abertos) pode passar a cobrir um canto vizinho, e o painel que estava lá entra nela.
- **Ids que a borda não mostra** (abas como `apps`/`search`, bolhas) gravados em
  `widgets.corners` não ocupam lugar: a passada de lugares cobertos os ignora.

## Deixado para quem constrói

Medidas finas (padding, raio, tamanho do separador), animação exata de troca de borda, desenho do
aro no estilo vidro, ícones dos menus.
