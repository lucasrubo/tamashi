# Organizar widgets Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Modal "Organizar widgets" (mapa da tela + lista de todos os widgets, arrastar para ligar/mover/desligar) sobre a ilha.

**Architecture:** Um singleton QML `WidgetRegistry` lê/grava as chaves que já existem (`shell.tabs`, `widgets.corners`, `widgets.screens`, `island.bubbles.left`, `notifications.enabled`, novo `widgets.off`) e, se presente, o singleton `Docks` da branch irmã. `OrganizeWindow.qml` é uma janela própria (como `NotesWindow`) aberta pela Config. Ilha e borda passam a respeitar `widgets.off`.

**Tech Stack:** Qt 6.8.3, QML, C++ (só o que já existe), build `scripts\build.cmd`.

**Spec:** `docs/superpowers/specs/2026-10-21-organizar-widgets-design.md`

## Global Constraints

- Claude e Config: sempre na ilha, sem arrastar, sem desligar.
- Modal: fecha só pelo X; redimensionável (mín. 520×420, inicial 760×560); a ilha atrás não muda de tamanho nem recolhe enquanto ele está aberto.
- Um widget mora num lugar só. Lugares aceitos: painéis = ilha/borda/dock; apps, search, cpu, ram, battery = ilha/desligado.
- `Docks` só via `typeof Docks !== "undefined"`; sem ele, nada de dock na UI.
- Textos em pt-BR, comentários no estilo do código vizinho. Sem Co-Authored-By nos commits.

## Review Focus

- Config antiga (`widgets.corners` com texto em vez de lista, `widgets.media`) aparece certa na lista — reaproveitar `nameList` e a mesma leitura do `IslandWindow.allCorners`.
- Soltar no lugar da ilha (`island.position`) = voltar para a ilha, não "borda".
- Desligar Notificações liga `notifications.enabled=false` (já existe), não `widgets.off`.
- Desligar uma aba que está selecionada na ilha não pode deixar a ilha numa aba inexistente (`syncTabOrder` já trata).
- Ligar de volta um painel desligado que estava numa borda: volta para a ilha.

---

### Task 1: WidgetRegistry

**Files:** Create `qml/common/WidgetRegistry.qml`; Modify `CMakeLists.txt` (QML_FILES + `set_source_files_properties(... QT_QML_SINGLETON_TYPE TRUE)`).

**Produces:**
- `widgets: [{ id, name, glyph, kind: "fixed"|"panel"|"tab"|"bubble", tab?: string }]` na ordem do catálogo da spec.
- `placeOf(id) → { where: "island"|"edge"|"dock"|"off", spot?, screen?, dock? }`
- `accepts(id, where) → bool`
- `moveTo(id, where, arg)` — where "island" | "edge" (arg = { spot, screen }) | "dock" (arg = dockId) ; tira de onde estava.
- `turnOff(id)`, `isOff(id)`, `offList` (de `widgets.off`).
- `docksAvailable`, `dockList` (de `Docks.list` ou []).
- `corners` = mesma normalização de `IslandWindow.allCorners` (mover `nameList` para cá).

- [ ] Implementar; abas: on = nome em `shell.tabs` (ligar = append); bolhas: `Pins.addWidget` / `Pins.remove(index)` sobre `island.bubbles.left`.
- [ ] Build passa; commit.

### Task 2: Ilha e borda respeitam `widgets.off`

**Files:** Modify `qml/island/IslandWindow.qml` (allCorners filtra off; `dock()` passa a usar `WidgetRegistry.moveTo`; tabs filtra), `qml/island/Island.qml` (painéis em `docked` ou off somem: passar `docked: dockedPanels.concat(WidgetRegistry.offList)`).

- [ ] Implementar; rodar o app com `widgets.off=["power"]` no shell.json e ver o botão de energia sumir. Commit.

### Task 3: OrganizeWindow

**Files:** Create `qml/island/OrganizeWindow.qml`, `qml/island/OrganizeMap.qml`; Modify `CMakeLists.txt`, `IslandWindow.qml` (instancia, `openOrganize()`, `organizeOpen`), `Island.qml` (`organizeOpen` segura o timer de recolher; sinal `organizeRequested`), `qml/config/ConfigTab.qml` (sinal), `qml/config/BubbleSettings.qml` (botão "Organizar widgets"; a nota de "Enviar para" encurta), `qml/island/SendMenu.qml` (ação "Organizar widgets…").

- [ ] Janela sem moldura, `transientParent: host`, centrada na área útil, cabeçalho arrastável (`startSystemMove`), alça de canto (`startSystemResize(Qt.BottomEdge|Qt.RightEdge)`), X fecha.
- [ ] Mapa: proporção da tela, ilha na `position`, 8 lugares, docks (se houver) por edge/offset, alvos "+ nova dock" durante arraste de painel. Zona acende só se `accepts`. Linha de dica embaixo.
- [ ] Lista: linha por widget (ícone, nome, onde, toggle; cadeado nos fixos). Arraste com `Drag`/`DropArea` (proxy com ícone). Soltar fora do mapa vindo do mapa = `turnOff`.
- [ ] Clique na dock: painel de opções (campos da spec).
- [ ] Build, rodar, capturar com PrintWindow; mover mídia para um canto e de volta, desligar energia, ligar de novo. Commit.
