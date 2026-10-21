# Organizar widgets — design

Data: 2026-10-21 · Backlog #4 · Branch `claude/organizar-widgets-e393af`
Depende de: docks (`docs/superpowers/specs/2026-10-21-docks-design.md`, sessão irmã) — ver "Modelo das docks". Aprovado pelo usuário em 2026-10-21.

## Por quê

Hoje, decidir onde cada coisa do Tamashi mora está espalhado: abas em `shell.tabs`, painéis na borda pelo botão direito (`SendMenu.qml`, 8 lugares fixos), widgets de bolha (CPU, RAM, bateria) em Config > Bolhas e widgets, e a lista "Fora da ilha" em chips. Não existe um lugar que mostre **tudo que existe, ligado ou não, e onde está**. Com as docks chegando (várias, em qualquer ponto da borda), isso piora. Inspiração: o catálogo de widgets do lumabar.xyz.

Sucesso: o usuário abre uma tela, vê a tela dele em miniatura com a ilha, as docks e as bordas, vê a lista de todos os widgets, e arrasta para ligar, mover ou desligar. Sem caçar opção.

## Decidido com o usuário (mockup "A")

- Um botão na Config abre um **modal** que sobe por cima da ilha **sem espremer nem redimensionar** o conteúdo dela. Fecha **só pelo X** (não fecha ao tirar o mouse). É **redimensionável**.
- Em cima: **mini mapa da tela** com zonas de soltar: a ilha, cada dock na posição salva, bordas/cantos, e **"+ nova dock"**.
- Embaixo: **lista de TODOS os widgets** com status (ligado/desligado) e onde cada um mora.
- Arrastar da lista para o mapa liga/move. Arrastar para fora do mapa desliga.
- **Claude fica sempre na ilha** (não move). O resto pode ir para qualquer lugar: ilha, qualquer dock, borda.
- (A confirmar — palpite) Clicar numa dock no mapa abre as opções dela (comportamento, colada/solta, estilo, se é a dock de janelas abertas). Isso substitui as opções espalhadas do "Enviar para"; o botão direito continua como atalho.

## Objetivos

1. Registro único de widgets (id, nome, ícone, onde pode morar, onde mora agora).
2. Modal "Organizar widgets" com mapa + lista + arrastar e soltar.
3. Mover/ligar/desligar grava na config que já existe (e na das docks), então a ilha, a borda e as docks reagem na hora, como hoje.

## Não-objetivos

- Construir as docks (é da sessão irmã). Aqui só se lê/grava o modelo delas e se desenha no mapa.
- Reordenar widgets dentro de um lugar pelo modal (continua no arraste da própria ilha/painel da borda). *Minha decisão; dá para entrar depois.*
- Widgets novos (clima, etc.). O registro deixa fácil adicionar depois.
- Mudar a aparência de cada widget.

## Anti-objetivos (seria falha mesmo funcionando)

- A ilha mudar de tamanho ou piscar enquanto o modal está aberto.
- O modal sumir sozinho no meio de um arraste (mouse saindo da ilha).
- Conseguir "perder" o acesso à Config ou ao Claude (desligar ou esconder os dois).
- Quebrar configs antigas: quem já tem painéis na borda abre o modal e vê tudo onde estava.

## Catálogo (registro)

`qml/common/WidgetRegistry.qml`, singleton QML (`pragma Singleton`, registrado no `qt_add_qml_module`). Cada entrada:

| id | nome | forma na ilha | pode sair? | pode desligar? |
|---|---|---|---|---|
| claude | Claude | bolinha/aba Claude | não | não |
| config | Config | botão do canto | não | não |
| apps | Apps (janelas abertas) | aba | sim | sim |
| search | Pesquisa | aba | sim | sim |
| notes | Notas | aba | sim | sim |
| desktops | Áreas de trabalho | aba | sim | sim |
| media | Mídia | botão de cima | sim | sim |
| notifications | Notificações | sino | sim | sim (= `notifications.enabled`) |
| tray | Bandeja | ícones de cima | sim | sim |
| calendar | Calendário | hora | sim | sim (a hora fica, só não abre) |
| power | Energia | botão do canto | sim | sim |
| controls | Controles | botão do canto | sim | sim |
| cpu, ram, battery | CPU, Memória, Bateria | bolha à esquerda | sim | sim |

Lugares que cada um aceita (o mapa só acende as zonas válidas para o widget arrastado):
- painéis (media, notifications, tray, calendar, power, controls, notes, desktops): ilha, borda, dock — a borda já sabe mostrá-los (`EdgeWidget`) e a spec das docks aceita só estes.
- search: ilha ou dock (na dock vira botão que abre a Pesquisa da ilha); não borda (precisa de teclado).
- apps: ilha ou desligado (com docks, as janelas abertas já são a dock das janelas).
- cpu, ram, battery: ilha (bolha) ou dock; não borda (não têm painel para abrir).
- Indo para a dock, a forma da ilha sai (aba da Pesquisa, bolha); voltando, ela volta.

Os ids são os de `IslandWindow.panelNames` mais `apps`, `search`, `cpu`, `ram`, `battery`. Nomes e glifos que hoje estão duplicados em `IslandWindow.qml` e `BubbleSettings.qml` passam a vir do registro.

"Voltar para a ilha" põe o widget na **forma nativa dele** (aba volta a ser aba, bolha volta a ser bolha). *Minha decisão.*

## Onde um widget mora

Um widget mora em **um** lugar: `island` | `edge:<spot>` (+ tela, em Estender) | `dock:<id>` | `off`.

O registro **não cria uma chave nova de verdade**: lê e grava as chaves que já existem, para não quebrar config antiga nem brigar com a branch das docks.

| lugar | lido de / gravado em |
|---|---|
| ilha (abas) | `shell.tabs` contém o nome da aba |
| ilha (bolhas cpu/ram/battery) | `island.bubbles.left` tem `{type:"widget", target}` (via `Pins`) |
| ilha (painéis) | não está em nenhum outro lugar e não está desligado |
| borda | `widgets.corners[spot]` (+ `widgets.screens[id]`), exatamente como `IslandWindow.dock()` faz hoje |
| dock | `docks.list[i].widgets`, via `Docks.placeWidget` |
| desligado | nova lista `widgets.off` (painéis); abas: fora de `shell.tabs`; notificações: `notifications.enabled=false`; bolhas: removida de `island.bubbles.left` |

API do registro: `widgets` (lista), `placeOf(id)`, `moveTo(id, place)`, `turnOff(id)`. `moveTo` tira o id de onde estava e põe no novo lugar — a lógica de `IslandWindow.dock()` sai de lá e passa a ser chamada daqui (o `SendMenu` também usa a do registro).

A ilha e a borda passam a respeitar `widgets.off` (um painel desligado não aparece em lugar nenhum).

## Modelo das docks (segue a spec das docks)

Fonte: `docs/superpowers/specs/2026-10-21-docks-design.md` (branch `claude/docks-ac7ff5`, rascunho). O modal usa o contrato de lá, não um modelo próprio:

- `shell.docks = { enabled, windowsDock, list: [{ id, name, screen, edge, offset, attach, behavior, style, shape, iconSize, group, pinned, widgets }] }`.
- Toda escrita passa pelo singleton C++ `Docks`: `Docks.list`, `Docks.enabled`, `Docks.windowsDock`, `Docks.add(init) → id`, `Docks.remove(id)`, `Docks.set(id, key, value)`, `Docks.setWindowsDock(id)`, `Docks.placeWidget(panel, dockId, index)`, `Docks.widgetDock(panel)`.
- Nas docks entram os painéis (media, notifications, tray, calendar, power, controls, notes, desktops) mais cpu, ram, battery e search; `claude`, `config` e `apps` nunca (confirmado pela sessão das docks).
- Um painel numa dock sai de `widgets.corners`; `placeWidget` cuida disso.

Como `Docks` ainda não está na `master` (e não existe nesta branch), o registro testa `typeof Docks !== "undefined"`. Sem ele, o mapa mostra só ilha + bordas e o "+ nova dock" fica escondido; com ele (depois do merge das duas branches), as docks aparecem no mapa e as opções delas abrem ao clicar. Isso só dá para verificar de verdade depois do merge.

Opções da dock no modal (clique na dock): tipo ("Esta é a dock das janelas" → `setWindowsDock`), presa/solta (`attach`), comportamento (`always`/`autohide`/`maximized`), estilo (`frame`/`dark`/`light`/`glass`), forma (`pill`/`full`) e "Apagar dock" (`remove`; não aparece na última). Tudo via `Docks.set`.

## O modal

**Janela própria** (`qml/island/OrganizeWindow.qml`), como `NotesWindow.qml`: `Window` sem moldura, sempre no topo, `transientParent` = a janela da ilha, centrada na tela por cima da ilha. Por ser outra janela, a ilha atrás não muda de tamanho. Abre pelo botão **"Organizar widgets"** em Config > Funcionalidades > Bolhas e widgets (e substitui o texto explicativo de lá). Tamanho inicial ~760×560, mínimo ~520×420, redimensionável pelas bordas/canto (`startSystemResize`), arrastável pelo cabeçalho (`startSystemMove`). Fecha só pelo X (ou Esc). Enquanto aberto, a ilha não recolhe por mouse-leave (mesma trava que o menu de enviar já usa: `sendMenuOpen`).

Cabeçalho: título, X.

**Mapa (parte de cima, ~45% da altura):** retângulo na proporção da tela. Dentro:
- a ilha na posição dela (`island.position`), pílula — zona de soltar "Ilha";
- os 8 lugares da borda (cantos e meio das laterais) como pontos/zonas, mais fortes se ocupados, com os ícones dos widgets que estão lá;
- cada dock na `edge`/`offset`, como barra com os ícones dela; clicar abre as opções dela;
- "+ nova dock": ao arrastar um widget, aparecem alvos ao longo de cada borda; soltar cria uma dock lançadora ali (`Docks.add({ edge, offset })`) e põe o widget nela (`Docks.placeWidget`). Só para painéis, e só com `Docks` presente.
- Em Estender (várias telas), um mapa por tela lado a lado, como o `SendMenu` já faz.
Ao passar o mouse arrastando: a zona acende e uma linha embaixo diz "Canto superior direito · com Mídia".

**Lista (parte de baixo, rolável):** uma linha por widget do registro: ícone, nome, onde está ("Na ilha", "Borda · canto superior direito", "Dock 1", "Desligado") e um toggle liga/desliga. Claude e Config aparecem com cadeado ("sempre na ilha"), sem arrastar. Desligar pelo toggle = `turnOff`; ligar pelo toggle = volta para a ilha.

**Arrastar:** pega a linha da lista (ou o ícone de um widget no mapa) e solta numa zona → `moveTo`. Solta fora do mapa (na lista ou fora) partindo do mapa → `turnOff`. Solta fora partindo da lista → nada.

**Opções da dock** (ao clicar numa dock): painel lateral dentro do modal com os campos da dock (tipo janelas/lançador, colada/solta, comportamento, estilo) e "Remover dock" (os widgets dela voltam para a ilha). Os campos exatos vêm da spec das docks.

## Botão direito (atalho)

O `SendMenu` continua, mas ganha "Organizar widgets…" no fim, que abre o modal. Ele passa a chamar `WidgetRegistry.moveTo` em vez da lógica própria. *(Se a opção das docks for confirmada, as opções de dock saem do SendMenu e ficam só no modal.)*

## Restrições

- Qt 6.8 / QML, Windows 11. Abrir janela a partir de clique: usar `Qt.callLater`/`launch::openLater` se houver chamada síncrona do sistema no handler (ver memória "QML handler nested-loop").
- `Config.setValue` com objetos JS: já convertido no C++; gravar listas novas inteiras.
- Sem testes de QML automatizados no repo para isso; verificação é rodando o app (build `scripts\build.cmd`, captura via PrintWindow).

## Deixado para quem constrói

Visual exato (seguir tokens da ilha e o estilo do `SendMenu`), animações, textos finais, ícones de cada lugar, como desenhar o arraste (proxy com ícone).

## Decisões minhas (para o usuário conferir)

1. Config também fica fixa na ilha (como o Claude), para nunca perder o acesso.
2. Voltar para a ilha = forma nativa do widget.
3. Registro adapta as chaves existentes em vez de uma chave nova única (compatibilidade + menos conflito com a branch das docks); desligado de painel em `widgets.off`.
4. Reordenar dentro de um lugar fica fora do modal por agora.
5. Sem docks na `master`, o modal funciona só com ilha + bordas.
