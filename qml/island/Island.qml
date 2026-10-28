import QtQuick
import Tamashi

// Conteúdo e gatilhos da ilha. A forma é desenhada pelo shader em Main.qml;
// este item só ocupa o mesmo retângulo.
Item {
    id: island

    required property var tokens
    required property var tabs
    required property var shell
    required property bool expanded
    required property real contentT
    // Alinhamento na tela (-1 início, 0 centro, 1 fim): diz quais bordas a
    // ilha toca, e a moldura ocupa a faixa desses lados.
    required property int ax
    required property int ay
    // Nas laterais o conteúdo vira coluna: abas empilhadas, apps em lista.
    readonly property bool vertical: ay === 0

    signal expandRequested()
    signal collapseRequested()

    // Recolhida em pílula (modo hora) e o que vai nela; quem decide é a
    // janela (IslandWindow).
    property bool clockPill: false
    // Recolhida escondida: nem o ponto aparece.
    property bool hiddenIsland: false
    property bool clockSeconds: false
    property bool notifyOn: true
    property bool bubbleHovered: false
    // Painéis desacoplados para um lugar da borda: o botão deles some daqui.
    property var docked: []
    function isDocked(panel) {
        return docked.indexOf(panel) >= 0
    }
    // Botão direito num botão de painel: o menu de enviar (x, y na tela).
    signal sendRequested(string panel, real x, real y)
    // Clique num atalho de painel que está fora (a bolha da notificação...).
    signal dockedOpenRequested(string panel)
    // Notas em tela cheia: a janela própria abre nesta nota.
    signal notesPopOut(string path)
    function requestSend(panel, area, mouse) {
        const g = area.mapToGlobal(mouse.x, mouse.y)
        sendRequested(panel, g.x, g.y)
    }
    // Resumo da notificação nova numa linha, no lugar da hora; peekMore conta
    // as que chegaram por cima.
    property string peekText: ""
    // Notificações desacopladas: o resumo leva ao painel da borda, não à ilha.
    property bool peekOpensDocked: false
    readonly property bool peekToDock: peekOpensDocked && peekText !== "" && !expanded
    property string peekIcon: ""
    property int peekMore: 0
    readonly property bool peeking: peekText !== ""
    // O último resumo continua escrito enquanto some.
    property string peekShown: ""
    onPeekTextChanged: if (peekText !== "") peekShown = peekText
    property real peekT: peeking ? 1 : 0
    Behavior on peekT { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    // Largura que a pílula pede para o resumo (a janela usa na mola).
    readonly property real peekWidth: insetLeft + insetRight + 32 + peekRow.implicitWidth
    // O texto só aparece quando a pílula já esticou (90% → 100% da largura
    // pedida), e some junto quando ela encolhe: nunca sai cortado.
    readonly property real peekFit: Math.max(0, Math.min(1, (width - 0.9 * peekWidth) / (0.1 * peekWidth)))
    readonly property string clockFormat: clockSeconds ? "HH:mm:ss" : "HH:mm"

    // Claude na pílula (quem decide é a janela): "live" com a sessão
    // trabalhando ou esperando, "done" pronto por uns segundos, "pending"
    // o ponto amarelo de um card recolhido, "gone" pendente no app (soltou),
    // "pulse" aviso só pulsando, "card" o card aberto, "" a hora.
    property string claudeMode: ""
    property var claudeLive: ({})
    property var claudeDone: null
    // O aviso atual (ClaudeSessions.pending), o "Pendente no app" e o pulso ({kind, project}).
    property var claudePending: ({})
    property var claudeGone: null
    property var claudePulse: null
    property var claudeCfg: ({})
    signal cardRequested()
    signal cardCollapseRequested()
    signal cardDismissed()
    signal claudeChatRequested()
    property string claudeShow: "full"
    property color claudeTint: "#d97757"
    property string claudeGlyph: "asterisk"
    property bool claudeActive: false
    // O último estado continua desenhado enquanto some.
    property string claudeShownMode: ""
    onClaudeModeChanged: if (claudeMode !== "" && claudeMode !== "card") claudeShownMode = claudeMode
    property var claudeDoneShown: null
    onClaudeDoneChanged: if (claudeDone) claudeDoneShown = claudeDone
    // Só sessões ativas entram: some sem piscar "Claude" e a estrela parada.
    property var claudeLiveShown: ({})
    onClaudeLiveChanged: if (claudeLive.status === "working" || claudeLive.status === "waiting") claudeLiveShown = claudeLive
    property var claudePendingShown: ({})
    onClaudePendingChanged: if (claudePending.id) claudePendingShown = claudePending
    property var claudeGoneShown: null
    onClaudeGoneChanged: if (claudeGone) claudeGoneShown = claudeGone
    property var claudePulseShown: null
    onClaudePulseChanged: {
        if (!claudePulse)
            return
        claudePulseShown = claudePulse
        if (claudeActive)
            pulseAnim.restart()
    }
    property real claudeT: claudeMode !== "" && claudeMode !== "card" ? 1 : 0
    Behavior on claudeT { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    readonly property bool claudeIsDone: claudeShownMode === "done"
    function claudeKindName(kind) {
        return kind === "done" ? qsTr("Pronto") : kind === "question" ? qsTr("Pergunta") : qsTr("Permissão")
    }

    // Card do Claude: a ilha cresce da pílula até ele (a janela põe o tamanho
    // na mola) e o conteúdo entra como o das abas.
    readonly property bool cardOpen: claudeMode === "card"
    readonly property real cardW: insetLeft + insetRight + (vertical ? 360 : 500)
    readonly property real cardH: insetTop + insetBottom + 16 + claudeCardItem.implicitHeight + 18
    property real cardT: 0
    readonly property real cardTotal: (anim.contentDelayMs + anim.contentFadeMs) * anim.durationScale
    NumberAnimation { id: cardAnim; target: island; property: "cardT" }
    // Entrou no card: sair dele por collapseDelayMs recolhe pro ponto.
    property bool cardArmed: false
    onCardOpenChanged: {
        cardArmed = cardOpen && hover.hovered
        // Fechou sob o mouse (respondeu): o hover não reabre nada até sair.
        if (!cardOpen) {
            hoverSuppressed = hover.hovered
            // Reabrir pelo ponto não volta digitando (nem pega o foco sem clique).
            claudeCardItem.typing = false
        }
        cardAnim.stop()
        cardAnim.to = cardOpen ? cardTotal : 0
        cardAnim.duration = cardOpen ? cardTotal : 90 * anim.durationScale
        cardAnim.start()
    }
    Timer {
        interval: island.tokens.island.collapseDelayMs
        running: island.cardOpen && island.cardArmed && !hover.hovered && !claudeCardItem.wantsKeyboard
        onTriggered: island.cardCollapseRequested()
    }
    // A pílula recolhida some com a ilha aberta ou com o card.
    readonly property real pillHide: Math.min(1, Math.max(contentT, cardT) / (60 * anim.durationScale))
    readonly property real claudeWidth: insetLeft + insetRight + 32 + claudeRow.implicitWidth
    readonly property real claudeFit: vertical ? 1 : Math.max(0, Math.min(1, (width - 0.9 * claudeWidth) / (0.1 * claudeWidth)))
    // m:ss (h:mm:ss passada 1 h).
    function turnClock(ms) {
        const s = Math.max(0, Math.floor(ms / 1000))
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), ss = s % 60
        const two = n => (n < 10 ? "0" : "") + n
        return h > 0 ? h + ":" + two(m) + ":" + two(ss) : m + ":" + two(ss)
    }

    readonly property var anim: tokens.anim

    readonly property real frameT: tokens.frame.thickness
    // Do lado da borda, o conteúdo começa depois da faixa da moldura; solta
    // (estilo flutuante), depois do vão até a borda, que ainda é da ilha
    // para o hover (encostar o mouse na borda abre, como presa).
    property real edgeInset: frameT
    readonly property real insetTop: ay < 0 ? edgeInset : 0
    readonly property real insetBottom: ay > 0 ? edgeInset : 0
    readonly property real insetLeft: ax < 0 ? edgeInset : 0
    readonly property real insetRight: ax > 0 ? edgeInset : 0

    // Nas laterais: uma faixa estreita do lado da borda só com ícones, na
    // mesma ordem da ilha de cima, em pé: hora e Claude no topo, abas, bandeja
    // e sino, e embaixo config, controles e energia.
    readonly property real tabColumnWidth: 44
    // Na lateral direita o layout vertical é espelhado: a coluna das abas, a
    // hora e os botões ficam do lado da borda, como na esquerda.
    readonly property bool mirrored: vertical && ax > 0
    readonly property int dir: mirrored ? -1 : 1
    // Lado de onde o layout vertical começa (a borda).
    readonly property real startInset: mirrored ? insetRight : insetLeft
    // x de um item de largura w posto a `x` do começo, já espelhado.
    function mx(x, w) {
        return mirrored ? width - x - w : x
    }
    // x de um item de largura w centrado na faixa (já espelhado).
    function railX(w) {
        return mx(startInset + 18 + (tabColumnWidth - w) / 2, w)
    }
    // Altura da Tama (Config > Tamanho da Tama). Horizontal: fica na
    // coluna da esquerda, entre a hora (linha de 30 no topo) e a energia, a
    // 4 px de cada; numa ilha baixa encolhe até caber (mínimo 24) em vez de
    // crescer a ilha. Vertical: ao lado dos botões de baixo, sem limite.
    readonly property real soulSize: Math.max(28, Math.min(48, (shell.mascot || {}).size || 36))
    readonly property real soulRoom: powerButton.y - 4 - (insetTop + 10 + 30 + 4)
    readonly property real soulHeight: vertical ? soulSize : Math.max(24, Math.min(soulSize, soulRoom))
    // A hora fica no canto de cima; clicar abre o Calendário.
    readonly property real clockHeight: 22
    // Vertical: onde começam as abas, abaixo da hora.
    // Vertical: abaixo da hora (e da bolinha do Claude, que vem embaixo dela).
    readonly property real tabsTop: 30 + 8 + (claudeOn ? 30 + 6 : 0)
    // Altura da faixa toda (vertical), para a ilha não cortar os botões.
    readonly property real railHeight: tabsTop + tabBar.implicitHeight + 8
        + (trayPill.visible ? 36 : 0) + (notifyOn ? 36 : 0) + (Media.available ? 36 : 0) + (isDocked("presets") ? 0 : 36)
        + 12 + 3 * cornerSize + 2 * 6
        + (mascotOn ? soulHeight + 6 : 0)

    // Margem dos dois lados (horizontal): a hora e o botão de energia.
    readonly property real sideWidth: 56
    // Altura que o conteúdo da aba atual pede; Main.qml usa como alvo da mola.
    // Horizontal: o máximo que cabe entre as margens. Vertical: a coluna de
    // conteúdo ao lado das abas.
    // Tamanho máximo aberta (horizontal): Notas e Config pedem mais espaço
    // que as outras, para as colunas (pastas, lista e a nota; navegação e
    // opções).
    readonly property bool wideTab: currentName === "Notas"
    readonly property real maxWidthH: wideTab ? Math.max(tokens.island.expanded.width, 920) : tokens.island.expanded.width
    readonly property real maxHeightH: wideTab ? Math.max(tokens.island.expanded.height, 620) : tokens.island.expanded.height
    readonly property real layoutWidth: vertical ? 300
        : maxWidthH - 36 - 2 * sideWidth
    // Horizontal: a ilha encolhe até a largura que a aba pede (implicitWidth),
    // sem passar do máximo; aba sem largura própria usa o máximo.
    readonly property real contentWidth: tabLoader.item && tabLoader.item.implicitWidth > 0
        ? Math.min(layoutWidth, tabLoader.item.implicitWidth) : layoutWidth
    // Pouco conteúdo (um app aberto): a ilha estreita até onde a linha de
    // cima cabe: as abas no meio e, sem encostar nelas, a bolinha do Claude
    // à esquerda e mídia, sino e bandeja à direita.
    readonly property real topRightWidth: {
        const n = (Tray.count > 0 && !isDocked("tray") ? 1 : 0) + (notifyOn && !isDocked("notifications") ? 1 : 0)
                + (Media.available && !isDocked("media") ? 1 : 0) + (isDocked("presets") ? 0 : 1)
        return n > 0 ? n * 36 - 6 : 0
    }
    readonly property real minContentWidth: Math.max(120,
        tabBar.implicitWidth + 2 * Math.max(topRightWidth, claudeOn ? 30 : 0) + 16 - 2 * sideWidth)
    readonly property real preferredWidthH: insetLeft + insetRight + 36 + 2 * sideWidth + Math.max(minContentWidth, contentWidth)
    readonly property real contentHeight: tabLoader.item ? tabLoader.item.implicitHeight : 0
    // Aviso de versão nova acima do conteúdo (mais o respiro até ele).
    readonly property bool updateShown: Updater.state !== "idle"
    readonly property real updateHeight: updateShown ? updateBar.implicitHeight + 8 : 0
    // Horizontal: a hora fica no canto de baixo à esquerda, ao lado da
    // energia. Com a energia ali, as duas passam da margem do lado e o
    // conteúdo sobe uma linha para não ficar por cima da hora.
    readonly property bool powerHere: !isDocked("power")
    // Sem a energia ali, a hora fica sozinha no canto, ao lado do conteúdo;
    // as abas largas (Notas, Config) ocupam até lá e passavam por cima dela.
    // Faixa de baixo (horizontal): a hora no meio, energia e config nos cantos.
    readonly property real clockRow: vertical ? 0 : 22
    // Respiro entre as abas e o conteúdo (horizontal).
    readonly property real tabsGap: 4
    // Quanto conteúdo cabe na ilha no máximo (a altura dela é limitada):
    // abas com lista comprida (Config) usam para rolar em vez de cortar.
    readonly property real maxContentHeight: vertical
        ? Window.height - 120 - insetTop - insetBottom - 28 - updateHeight
        : maxHeightH - insetTop - insetBottom - 10 - 18 - 30 - tabsGap - clockRow - updateHeight
    readonly property real preferredHeight: Math.max(
        insetTop + insetBottom + 10 + 18
            + (vertical ? Math.max(railHeight, updateHeight + contentHeight)
                        : 30 + tabsGap + clockRow + updateHeight + contentHeight),
        // Numa ilha baixa ainda cabem a bandeja e os botões da direita
        // (os Controles só se não foram para a borda).
        insetTop + insetBottom + 10 + 30 + 10 + (isDocked("controls") ? cornerSize : 2 * cornerSize + 6) + 12)
    // Botões dos cantos de baixo: energia (esquerda) e configuração (direita).
    readonly property real cornerSize: 30
    // Vertical: a faixa mais o que a aba pede (só ícones dos apps é estreito),
    // até layoutWidth; sem espaço sobrando do lado do conteúdo.
    readonly property real preferredWidth: insetLeft + insetRight + 18 + tabColumnWidth + 16 + Math.max(56, contentWidth) + 18
    readonly property var text: tokens.text
    property int currentTab: 0
    property var orderedTabs: []
    property string selectedTabName: ""
    // Com as docks ligadas, as janelas moram nelas: a aba Apps sai da barra (a não ser que
    // island.appsTab ligue de volta), mas continua na lista para o Win+Tab abrir a visão.
    readonly property bool appsTabHidden: Docks.enabled && (shell.island || {}).appsTab !== true
    function tabShown(name) {
        return !(name === "Apps" && appsTabHidden)
    }
    // Aba ao abrir a ilha: a primeira que aparece na barra.
    function homeTab() {
        const i = orderedTabs.findIndex(n => tabShown(n))
        return i >= 0 ? i : 0
    }
    // Aba atual escondida (fora do Win+Tab): vai para a primeira da barra, sem fechar o
    // painel aberto por cima (trocar currentTab limpa o extraTab; volta com ele).
    function fixHiddenTab() {
        if (taskView || tabShown(orderedTabs[currentTab] || ""))
            return
        const keep = extraTab
        currentTab = homeTab()
        extraTab = keep
    }
    onAppsTabHiddenChanged: fixHiddenTab()
    ListModel {
        id: tabOrderModel
    }
    // Abas em ícone: janelas abertas (Apps), lupa (Pesquisa) e equalizador
    // (Controles, nas laterais quando ainda listados).
    readonly property var tabGlyphs: ({
        "Apps": "\uE7C4",
        "Áreas de trabalho": "\uE8A9",
        "Pesquisa": "",
        "Notas": "\uE70B",
        "Controles": ""
    })
    // Painel aberto fora das abas: Calendário (hora no canto), Energia,
    // Controles e Config (cantos de baixo) e Bandeja (ícones no canto de cima).
    property string extraTab: ""
    // Sem conta (ou na fila do beta): a ilha aberta só mostra o painel de
    // entrar; abas, botões e atalhos ficam travados.
    readonly property bool locked: Account.locked
    readonly property string currentName: extraTab !== "" ? extraTab : (orderedTabs[currentTab] ?? "")
    onCurrentTabChanged: {
        extraTab = ""
        selectedTabName = orderedTabs[currentTab] || ""
    }
    onTabsChanged: syncTabOrder()

    function syncTabOrder() {
        const selected = selectedTabName || orderedTabs[currentTab] || ""
        const next = tabs.slice()
        tabOrderModel.clear()
        for (const name of next)
            tabOrderModel.append({ name })
        orderedTabs = next
        const selectedIndex = next.indexOf(selected)
        currentTab = selectedIndex >= 0 && (tabShown(selected) || taskView) ? selectedIndex : homeTab()
        selectedTabName = orderedTabs[currentTab] || ""
    }

    function moveTab(from, to) {
        if (from < 0 || to < 0 || from >= orderedTabs.length || to >= orderedTabs.length || from === to)
            return false
        const selected = orderedTabs[currentTab] || ""
        tabOrderModel.move(from, to, 1)
        const next = orderedTabs.slice()
        const moved = next.splice(from, 1)[0]
        next.splice(to, 0, moved)
        orderedTabs = next
        currentTab = next.indexOf(selected)
        selectedTabName = selected
        return true
    }

    function saveTabOrder() {
        const configured = Array.from(Config.shell.tabs || [])
        const visiblePositions = []
        for (let i = 0; i < configured.length; ++i) {
            if (tabs.indexOf(configured[i]) >= 0)
                visiblePositions.push(i)
        }
        if (visiblePositions.length !== orderedTabs.length) {
            console.warn("Tamashi: não foi possível salvar a ordem das abas; a lista mudou durante o arraste.")
            return
        }
        const next = configured.slice()
        for (let i = 0; i < visiblePositions.length; ++i)
            next[visiblePositions[i]] = orderedTabs[i]
        Config.setValue("shell", "tabs", next)
    }

    Component.onCompleted: syncTabOrder()

    // A Config abre num modal (IslandWindow); `section` ("Grupo · Item") vai direto nela.
    signal configRequested(string section)

    // Clicar de novo no mesmo botão volta para a aba.
    function openExtra(name) {
        if (name === "Config") {
            configRequested("")
            return
        }
        extraTab = extraTab === name ? "" : name
    }

    // Pesquisa e Win+Tab precisam de teclado: só então a janela aceita foco.
    readonly property bool searchActive: expanded && currentName === "Pesquisa"
    property bool taskView: false
    // Teclado: a Pesquisa, ou uma aba que esteja pedindo (texto do feedback).
    readonly property bool interactive: searchActive
        || (expanded && tabLoader.item !== null && tabLoader.item.wantsKeyboard === true)
        || (cardOpen && claudeCardItem.wantsKeyboard)
    // Segura a ilha aberta com o mouse fora: só quem está digitando. A
    // Pesquisa vazia (aba inicial com as docks ligadas) fecha como as outras.
    readonly property bool holdsKeyboard: (searchActive && Search.query !== "")
        || (expanded && tabLoader.item !== null && tabLoader.item.wantsKeyboard === true)
        || (cardOpen && claudeCardItem.wantsKeyboard)
    // O teclado da janela (Shell.setInteractive) fica com a IslandWindow,
    // que soma a ilha e os painéis da borda (Notas na borda digita).
    onInteractiveChanged: {
        if (interactive)
            Qt.callLater(() => {
                if (island.cardOpen) {
                    claudeCardItem.focusInput()
                    return
                }
                if (tabLoader.item && tabLoader.item.focusInput)
                    tabLoader.item.focusInput()
                // Letras digitadas antes de a Pesquisa pegar o foco.
                if (pendingSearch !== "" && tabLoader.item && tabLoader.item.appendText) {
                    tabLoader.item.appendText(pendingSearch)
                    pendingSearch = ""
                }
            })
    }

    // Win e sair digitando: abre a Pesquisa com o que foi digitado.
    property string pendingSearch: ""
    function typeToSearch(text) {
        if (locked) {
            expandRequested()
            return
        }
        if (searchActive && interactive && tabLoader.item && tabLoader.item.appendText) {
            tabLoader.item.appendText(text)
            return
        }
        pendingSearch += text
        const i = orderedTabs.indexOf("Pesquisa")
        if (i < 0)
            return
        extraTab = ""
        currentTab = i
    }

    // Win+Tab, como o Alt+Tab: com o Win segurado, o primeiro Tab abre a
    // aba Apps com a próxima janela selecionada, os seguintes avançam (Shift
    // volta) e soltar o Win abre a selecionada.
    function taskViewStep(delta) {
        if (locked) {
            expandRequested()
            return
        }
        if (expanded && taskView && tabLoader.item && tabLoader.item.move) {
            if (tabLoader.item.step)
                tabLoader.item.step(delta)
            else
                tabLoader.item.move(delta)
            return
        }
        const i = orderedTabs.indexOf("Apps")
        if (i < 0)
            return
        // Painel aberto (Config, Bandeja...) por cima da aba: se a aba já era
        // a Apps, trocar o índice não dispara nada e o painel ficava na frente.
        extraTab = ""
        currentTab = i
        taskView = true
        expandRequested()
        Qt.callLater(() => { if (tabLoader.item && tabLoader.item.beginSelection) tabLoader.item.beginSelection() })
    }
    // Setas com o Win segurado: esquerda/direita andam um, cima/baixo uma fileira.
    function taskViewArrow(dx, dy) {
        if (!expanded || !taskView || !tabLoader.item || !tabLoader.item.move)
            return
        tabLoader.item.move(dx + dy * (tabLoader.item.columns || 1))
    }
    function taskViewCommit() {
        if (!taskView)
            return
        if (tabLoader.item && tabLoader.item.open && tabLoader.item.selected >= 0)
            tabLoader.item.open(tabLoader.item.selected)
        else
            collapseRequested()
    }

    function taskViewCancel() {
        if (taskView)
            collapseRequested()
    }

    // Win+K: abre direto na Pesquisa; de novo, fecha.
    function toggleSearch() {
        if (locked) {
            expanded ? collapseRequested() : expandRequested()
            return
        }
        const i = orderedTabs.indexOf("Pesquisa")
        if (i < 0)
            return
        if (searchActive) {
            collapseRequested()
            return
        }
        extraTab = ""
        currentTab = i
        expandRequested()
    }

    clip: true

    // Fechar por uma ação dentro da ilha (abrir app, botão, Esc). A ilha
    // encolhe ainda sob o mouse e o hover a reabriria (a "piscada"): segura o
    // hover até o mouse sair, mas só se ele estiver mesmo em cima.
    function closeFromContent() {
        hoverSuppressed = hover.hovered
        collapseRequested()
    }

    function fade(delayMs) {
        const s = anim.durationScale
        return Math.max(0, Math.min(1, (contentT - delayMs * s) / (anim.contentFadeMs * s)))
    }

    // Hover de 80 ms abre; sair da ilha fecha depois de um respiro. Aberta
    // pelo atalho, só fecha sozinha depois que o mouse passou por ela.
    property bool hoverArmed: false
    // Depois de abrir um app a ilha encolhe ainda sob o mouse; sem isto o
    // hover a reabriria. Libera quando o mouse sai.
    property bool hoverSuppressed: false
    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (hovered && island.expanded) island.hoverArmed = true
            if (hovered && island.cardOpen) island.cardArmed = true
            if (!hovered) island.hoverSuppressed = false
        }
    }
    Timer {
        interval: island.tokens.island.hoverDelayMs
        running: island.openOnHover && hover.hovered && !island.expanded && !island.hoverSuppressed && !island.peekToDock
                 && !island.cardOpen && island.claudeMode !== "gone"
        // Card recolhido no ponto: o hover reabre o mesmo card.
        onTriggered: island.claudeMode === "pending" ? island.cardRequested() : island.expandRequested()
    }
    Timer {
        interval: island.tokens.island.collapseDelayMs
        running: !hover.hovered && !island.bubbleHovered && island.expanded && island.hoverArmed && !island.holdsKeyboard
                 && !island.holdOpen && !(tabLoader.item && tabLoader.item.busy === true)
        onTriggered: island.collapseRequested()
    }

    // Trocar de aba (ou de seção, abrir uma lista) muda o tamanho da ilha
    // com o mouse parado: ela pode encolher e deixar o cursor de fora. Nesse
    // caso segura aberta até o mouse voltar para dentro ou andar de verdade.
    property bool holdOpen: false
    property point holdAt
    function holdForResize() {
        if (!expanded || !hover.hovered)
            return
        holdOpen = true
        holdAt = Shell.cursorPos()
    }
    onPreferredHeightChanged: holdForResize()
    onPreferredWidthHChanged: holdForResize()
    Timer {
        interval: 100
        repeat: true
        running: island.holdOpen
        onTriggered: {
            const p = Shell.cursorPos()
            if (Math.abs(p.x - island.holdAt.x) + Math.abs(p.y - island.holdAt.y) > 24)
                island.holdOpen = false
        }
    }

    // Roda do mouse só abre a ilha recolhida. Aberta, o scroll é do conteúdo
    // (lista de apps, resultados); antes, rolar para cima fechava e o
    // touchpad, que manda rajadas, ficava abrindo e fechando.
    // Abrir com clique (Config > Ilha > Abrir com): recolhida, só o clique
    // abre; nem o hover nem a roda.
    readonly property bool openOnHover: (shell.island || {}).mode !== "click"
    TapHandler {
        enabled: !island.expanded && !island.openOnHover && !island.peekToDock && !island.cardOpen
                 && island.claudeMode !== "pending" && island.claudeMode !== "gone"
        onTapped: island.expandRequested()
    }
    // Ponto amarelo: reabre o card; "Pendente no app": abre a conversa.
    TapHandler {
        enabled: !island.expanded && (island.claudeMode === "pending" || island.claudeMode === "gone")
        onTapped: island.claudeMode === "pending" ? island.cardRequested() : island.claudeChatRequested()
    }
    TapHandler {
        enabled: island.peekToDock
        onTapped: island.dockedOpenRequested("notifications")
    }

    WheelHandler {
        enabled: !island.expanded && island.openOnHover && !island.cardOpen
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: island.expandRequested()
    }

    // Arrastar para longe da borda (ou do canto) abre a ilha recolhida.
    // Aberta, arrastar é do conteúdo: puxar a barra de brilho na direção da
    // borda fechava a ilha.
    DragHandler {
        target: null
        enabled: !island.expanded && !island.cardOpen
        onActiveTranslationChanged: {
            const t = activeTranslation
            if (-island.ax * t.x - island.ay * t.y > island.tokens.island.dragThreshold)
                island.expandRequested()
        }
    }

    // Notificação nova: ícone do app e "App · título" numa linha, no meio da
    // parte da pílula fora da moldura, por cima da hora (que some).
    Row {
        id: peekRow
        spacing: 7
        x: island.insetLeft + (island.width - island.insetLeft - island.insetRight - width) / 2
        y: island.insetTop + (island.height - island.insetTop - island.insetBottom - height) / 2
        opacity: island.peekT * island.peekFit * (1 - island.pillHide)
        visible: opacity > 0
        Image {
            anchors.verticalCenter: parent.verticalCenter
            visible: island.peekIcon !== ""
            width: 14
            height: 14
            sourceSize: Qt.size(28, 28)
            source: island.peekIcon
            smooth: true
            mipmap: true
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 300)
            elide: Text.ElideRight
            text: island.peekShown
            color: island.text.primary
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: island.peekMore > 0
            text: "+" + island.peekMore
            color: island.text.secondary
            font.pixelSize: 11
        }
    }

    // Claude ao vivo: glifo, atividade e tempo do turno (Config > Claude >
    // "icon" | "activity" | "full"), +N com mais sessões; pronto: check verde,
    // "Pronto · projeto" e quanto o turno levou. Nas laterais só o glifo.
    Row {
        id: claudeRow
        readonly property bool texts: !island.vertical
        readonly property string mode: island.claudeShownMode
        readonly property bool live: mode === "live"
        readonly property var done: island.claudeDoneShown || ({})
        readonly property var pend: island.claudePendingShown || ({})
        readonly property var gone: island.claudeGoneShown || ({})
        readonly property var pulse: island.claudePulseShown || ({})
        // Ponto amarelo: quanto falta pro card soltar.
        readonly property real pendLeft: Math.min((pend.holdSec || 0) * 1000 - 999,
                                                  (pend.shownAt > 0 ? pend.shownAt : turnTick.now) + (pend.holdSec || 0) * 1000 - turnTick.now)
        spacing: 7
        x: island.insetLeft + (island.width - island.insetLeft - island.insetRight - width) / 2
        y: island.insetTop + (island.height - island.insetTop - island.insetBottom - height) / 2
        opacity: island.claudeT * island.claudeFit * (1 - island.peekT) * (1 - island.pillHide)
        visible: opacity > 0
        ClaudeGlyph {
            anchors.verticalCenter: parent.verticalCenter
            size: 13
            status: claudeRow.live ? (island.claudeLiveShown.status || "idle")
                  : claudeRow.mode === "done" || (claudeRow.mode === "pending" && claudeRow.pend.kind === "done") ? "done"
                  : claudeRow.mode === "pulse" ? "idle" : "waiting"
            tint: island.claudeTint
            glyph: island.claudeGlyph
            fadeMs: island.anim.contentFadeMs * island.anim.durationScale
            active: claudeRow.visible && island.claudeActive
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: claudeRow.texts && (!claudeRow.live || island.claudeShow !== "icon")
            width: Math.min(implicitWidth, 260)
            elide: Text.ElideRight
            text: claudeRow.live ? (island.claudeLiveShown.activity || island.claudeLiveShown.title || island.claudeLiveShown.project || "Claude")
                : claudeRow.mode === "pending" ? island.claudeKindName(claudeRow.pend.kind) + " · " + (claudeRow.pend.title || claudeRow.pend.project || "Claude")
                : claudeRow.mode === "gone" ? qsTr("Pendente no app · %1").arg(claudeRow.gone.project || "Claude")
                : claudeRow.mode === "pulse" ? island.claudeKindName(claudeRow.pulse.kind) + " · " + (claudeRow.pulse.project || "Claude")
                : qsTr("Pronto · %1").arg(claudeRow.done.project || "Claude")
            color: island.text.primary
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
        Text {
            id: turnText
            anchors.verticalCenter: parent.verticalCenter
            visible: claudeRow.texts && (!claudeRow.live || island.claudeShow === "full")
                     && (claudeRow.live ? island.claudeLiveShown.turnStartedAt > 0
                         : claudeRow.mode === "pending" ? true
                         : claudeRow.mode === "done" ? claudeRow.done.ms > 0 : false)
            text: island.turnClock(claudeRow.live ? turnTick.now - island.claudeLiveShown.turnStartedAt
                                   : claudeRow.mode === "pending" ? claudeRow.pendLeft + 999 : claudeRow.done.ms)
            color: claudeRow.live || claudeRow.mode === "pending" ? island.claudeTint : island.text.secondary
            font.pixelSize: 12
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }

            QtObject { id: turnTick; property real now: Date.now() }
            Timer {
                interval: 1000
                repeat: true
                triggeredOnStart: true
                running: turnText.visible && claudeRow.visible && (claudeRow.live || claudeRow.mode === "pending") && island.claudeActive
                onTriggered: turnTick.now = Date.now()
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: claudeRow.texts && claudeRow.live && (island.claudeLiveShown.more || 0) > 0
            text: "+" + island.claudeLiveShown.more
            color: island.text.secondary
            font.pixelSize: 11
        }
    }

    // Aviso só pulsando (claude.alerts.<tipo> = "pulse"): a pílula acende em
    // laranja três vezes, sem card.
    Rectangle {
        id: pulseGlow
        x: island.insetLeft
        y: island.insetTop
        width: island.width - island.insetLeft - island.insetRight
        height: island.height - island.insetTop - island.insetBottom
        radius: Math.min(height / 2, island.tokens.island.radius)
        color: island.claudeTint
        opacity: 0
        visible: opacity > 0
        SequentialAnimation {
            id: pulseAnim
            loops: 3
            NumberAnimation { target: pulseGlow; property: "opacity"; to: 0.32; duration: 260; easing.type: Easing.OutCubic }
            NumberAnimation { target: pulseGlow; property: "opacity"; to: 0; duration: 420; easing.type: Easing.InOutQuad }
        }
    }

    ClaudeCard {
        id: claudeCardItem
        z: 2
        x: island.insetLeft + 20
        y: island.insetTop + 16
        width: island.cardW - island.insetLeft - island.insetRight - 40
        visible: island.cardT > 0
        enabled: island.cardOpen
        opacity: Math.max(0, Math.min(1, (island.cardT - island.anim.contentDelayMs * island.anim.durationScale)
                                          / (island.anim.contentFadeMs * island.anim.durationScale)))
        transform: Translate { y: (1 - claudeCardItem.opacity) * -6 }
        pending: island.claudePendingShown
        tokens: island.tokens
        cfg: island.claudeCfg
        tint: island.claudeTint
        glyph: island.claudeGlyph
        active: island.claudeActive
        onDismissed: island.cardDismissed()
    }

    // Recolhida: um traço curto na cor do tema no meio da faixa da moldura,
    // como o dos painéis da borda (no canto, que não tem reta, um ponto).
    // Notificação não vista ou app pedindo atenção: vermelho (recolhida
    // assim não há bolha da Tama ao lado).
    Rectangle {
        id: dot
        readonly property bool inCorner: island.ax !== 0 && island.ay !== 0
        readonly property bool alongX: island.ay !== 0
        readonly property real thick: inCorner ? Math.max(4, island.frameT * 0.6) : Math.max(2, Math.min(3, island.frameT * 0.3))
        // Mais comprido no hover e com versão nova esperando: chama a abrir.
        property real len: inCorner ? thick
                         : (hover.hovered && !island.expanded) || Updater.state === "available" ? 30 : 18
        Behavior on len { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        width: alongX ? len : thick
        height: alongX ? thick : len
        x: island.ax < 0 ? (island.frameT - width) / 2
         : island.ax > 0 ? island.width - (island.frameT + width) / 2
         : (island.width - width) / 2
        y: island.ay < 0 ? (island.frameT - height) / 2
         : island.ay > 0 ? island.height - (island.frameT + height) / 2
         : (island.height - height) / 2
        radius: thick / 2
        // Com docks, o app piscando fica na dock (o bloco dele pisca).
        color: island.notifyOn && (Notifications.unread > 0 || (Windows.flashingCount > 0 && !Docks.enabled))
               ? "#ff4730" : island.text.accent
        Behavior on color { ColorAnimation { duration: 160 } }
        opacity: (1 - island.pillHide) * (hover.hovered ? 1 : 0.85) * (1 - island.peekT) * (1 - island.claudeT)
        visible: opacity > 0 && !island.clockPill && !island.hiddenIsland
        scale: inCorner && ((hover.hovered && !island.expanded) || Updater.state === "available") ? 1.35 : 1
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }

    // Recolhida no modo hora: só o relógio, no meio da parte da pílula fora
    // da moldura. Nas laterais, em pé: uma parte da hora por linha. O som
    // fica na bolha ao lado da ilha (IslandWindow).
    Text {
        id: pillClock
        horizontalAlignment: Text.AlignHCenter
        lineHeight: 0.92
        x: island.insetLeft + (island.width - island.insetLeft - island.insetRight - width) / 2
        y: island.insetTop + (island.height - island.insetTop - island.insetBottom - height) / 2
        opacity: (1 - island.pillHide) * (1 - island.peekT) * (1 - island.claudeT)
        visible: island.clockPill && opacity > 0
        color: island.text.primary
        font.pixelSize: 13
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
        text: island.vertical ? island.clockFormat.split(":").map(f => Qt.formatTime(clockTick.now, f)).join("\n")
                              : Qt.formatTime(clockTick.now, island.clockFormat)

        QtObject { id: clockTick; property date now: new Date() }
        Timer {
            interval: 1000
            running: pillClock.visible
            repeat: true
            triggeredOnStart: true
            onTriggered: clockTick.now = new Date()
        }
    }

    // Aberta: abas no topo e o painel da aba atual (conteúdo real na fase 2).
    Item {
        anchors.fill: parent
        anchors.topMargin: island.insetTop + 10
        anchors.bottomMargin: island.insetBottom + 18 + island.clockRow
        anchors.leftMargin: island.insetLeft + 18
        anchors.rightMargin: island.insetRight + 18
        visible: island.contentT > 0

        // Horizontal: uma linha centralizada no topo. Vertical: coluna à
        // esquerda, abaixo da hora.
        Grid {
            id: tabBar
            visible: !island.locked
            columns: island.vertical ? 1 : island.orderedTabs.length
            spacing: island.vertical ? 2 : 6
            // Vertical: centrada na faixa.
            x: island.vertical ? (island.mirrored ? parent.width - island.tabColumnWidth + (island.tabColumnWidth - width) / 2
                                                  : (island.tabColumnWidth - width) / 2)
                               : (parent.width - width) / 2
            y: island.vertical ? island.tabsTop : 0

            Repeater {
                id: tabRepeater
                model: tabOrderModel
                delegate: Rectangle {
                    required property string name
                    required property int index
                    readonly property bool current: index === island.currentTab && island.extraTab === ""
                    // Apps escondida com as docks: o Grid pula o botão, o índice continua o mesmo.
                    visible: island.tabShown(name)

                    // Abas de ícone (Segoe Fluent Icons); nas laterais, ícone + nome.
                    readonly property string glyph: island.tabGlyphs[name] || ""
                    readonly property bool iconTab: glyph !== ""
                    width: iconTab ? 34 : label.implicitWidth + 24
                    height: 30
                    radius: height / 2
                    color: tabMouse.moving ? Qt.alpha(island.text.accent, 0.22)
                         : current ? Qt.alpha(island.text.accent, 0.18)
                         : (tabHover.hovered ? Qt.alpha(island.text.primary, 0.06) : "transparent")
                    border.width: tabMouse.moving ? 1 : 0
                    border.color: Qt.alpha(island.text.accent, 0.6)
                    opacity: island.fade(island.anim.contentDelayMs + index * island.anim.contentStaggerMs)
                    transform: Translate { y: (1 - opacity) * -6 }

                    Text {
                        id: tabIcon
                        visible: parent.iconTab
                        anchors.verticalCenter: parent.verticalCenter
                        x: (parent.width - width) / 2
                        text: parent.glyph
                        font.family: "Segoe Fluent Icons"
                        font.pixelSize: 15
                        color: current ? island.text.accent : island.text.secondary
                    }
                    Text {
                        id: label
                        visible: !parent.iconTab
                        anchors.verticalCenter: parent.verticalCenter
                        x: (parent.width - width) / 2
                        text: qsTranslate("Names", parent.name)
                        color: current ? island.text.accent : island.text.secondary
                        font.pixelSize: 13
                        font.weight: current ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        id: tabMouse
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        hoverEnabled: true
                        property point pressAt
                        property bool moving: false
                        property bool dragged: false
                        property bool reordered: false

                        onPressed: mouse => {
                            pressAt = Qt.point(mouse.x, mouse.y)
                            moving = false
                            dragged = false
                            reordered = false
                        }
                        onPositionChanged: mouse => {
                            if (!(pressedButtons & Qt.LeftButton))
                                return
                            if (!dragged && Math.abs(mouse.x - pressAt.x) + Math.abs(mouse.y - pressAt.y) < 8)
                                return
                            dragged = true
                            moving = true
                            const p = mapToItem(tabBar, mouse.x, mouse.y)
                            for (let i = 0; i < tabRepeater.count; ++i) {
                                const target = tabRepeater.itemAt(i)
                                // A Apps escondida não conta (ficava no lugar de outra aba).
                                if (!target || !target.visible)
                                    continue
                                const at = target.mapFromItem(tabBar, p.x, p.y)
                                if (at.x >= 0 && at.x < target.width && at.y >= 0 && at.y < target.height) {
                                    reordered = island.moveTab(index, target.index) || reordered
                                    break
                                }
                            }
                        }
                        onReleased: {
                            moving = false
                            if (reordered)
                                island.saveTabOrder()
                        }
                        onCanceled: {
                            moving = false
                            dragged = false
                            reordered = false
                        }
                        onClicked: {
                            if (dragged)
                                return
                            island.extraTab = ""
                            island.currentTab = index
                        }
                    }
                    HoverHandler { id: tabHover }
                    IconTip {
                        text: label.visible ? "" : qsTr("%1 · Arraste para reordenar").arg(qsTranslate("Names", name))
                        hovered: tabHover.hovered && !tabMouse.moving
                        tokens: island.tokens
                    }
                    // Notas e Áreas: botão direito manda a aba para um lugar da borda.
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        enabled: name === "Notas" || name === "Áreas de trabalho"
                        onTapped: point => {
                            const g = parent.mapToGlobal(point.position.x, point.position.y)
                            island.sendRequested(name === "Notas" ? "notes" : "desktops", g.x, g.y)
                        }
                    }
                }
            }
        }

        UpdateBar {
            id: updateBar
            visible: island.updateShown
            tokens: island.tokens
            // Centralizado sob as abas; nas laterais, no topo da coluna.
            x: island.vertical ? (island.mirrored ? 0 : island.tabColumnWidth + 16) : (parent.width - width) / 2
            y: island.vertical ? 0 : tabBar.height + island.tabsGap
            opacity: tabLoader.opacity
        }

        Loader {
            id: tabLoader
            x: island.vertical && !island.mirrored ? island.tabColumnWidth + 16 : 0
            y: (island.vertical ? 0 : tabBar.height + island.tabsGap) + island.updateHeight
            width: parent.width - (island.vertical ? island.tabColumnWidth + 16 : 0)
            height: parent.height - y
            opacity: island.fade(island.anim.contentDelayMs + island.orderedTabs.length * island.anim.contentStaggerMs)
            sourceComponent: island.locked ? loginTab
                           : island.currentName === "Apps" ? appsTab
                           : island.currentName === "Pesquisa" ? searchTab
                           : island.currentName === "Notas" ? notesTab
                           : island.currentName === "Áreas de trabalho" ? desktopsTab
                           : island.currentName === "Calendário" ? calendarTab
                           : island.currentName === "Bandeja" ? trayTab
                           : island.currentName === "Controles" ? controlsTab
                           : island.currentName === "Energia" ? powerTab
                           : island.currentName === "Notificações" ? notificationsTab
                           : island.currentName === "Claude" ? claudeTab
                           : island.currentName === "Mídia" ? mediaTab
                           : island.currentName === "Presets" ? presetsTab : placeholder
        }
    }

    Component {
        id: loginTab
        LoginPanel {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
        }
    }

    Component {
        id: notesTab
        NotesTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            maxHeight: island.maxContentHeight
            onPopOut: path => island.notesPopOut(path)
        }
    }

    Component {
        id: desktopsTab
        DesktopsTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            onDone: island.closeFromContent()
        }
    }

    Component {
        id: appsTab
        AppsTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            vertical: island.vertical
            scrollRows: ((island.shell.apps || {}).layout || "row") === "row"
            iconsOnly: (island.shell.apps || {}).iconsOnly === true
            rowsShown: (island.shell.apps || {}).rows || 2
            perRow: (island.shell.apps || {}).perRow || 0
            maxHeight: island.maxContentHeight
            onDone: island.closeFromContent()
            onActivated: {
                soul.flare()
                island.closeFromContent()
            }
        }
    }

    Component {
        id: searchTab
        SearchTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            onDone: island.closeFromContent()
        }
    }

    Component {
        id: presetsTab
        PresetsTab {
            tokens: island.tokens
            layoutWidth: 260
            onDone: island.closeFromContent()
        }
    }

    Component {
        id: powerTab
        PowerTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            onDone: island.closeFromContent()
        }
    }

    Component {
        id: controlsTab
        ControlsTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            onDone: island.closeFromContent()
        }
    }

    Component {
        id: trayTab
        TrayTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            onDone: island.closeFromContent()
        }
    }

    Component {
        id: notificationsTab
        NotificationsTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            maxHeight: island.maxContentHeight
            onDone: island.closeFromContent()
        }
    }

    Component {
        id: mediaTab
        Item {
            implicitWidth: Math.min(420, island.layoutWidth)
            implicitHeight: mediaCard.implicitHeight
            // O Loader estica o item até a largura toda da ilha: o cartão
            // fica no meio dela, como o conteúdo das outras abas.
            MediaCard {
                id: mediaCard
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.implicitWidth
                tokens: island.tokens
            }
        }
    }

    Component {
        id: claudeTab
        ClaudeTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            maxHeight: island.maxContentHeight
            onDone: island.closeFromContent()
        }
    }

    Component {
        id: calendarTab
        CalendarTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
        }
    }

    Component {
        id: placeholder
        Item {
            implicitHeight: 96
            Text {
                anchors.centerIn: parent
                color: island.text.secondary
                font.pixelSize: 14
                text: qsTr("%1 · em breve").arg(qsTranslate("Names", island.orderedTabs[island.currentTab] ?? ""))
            }
        }
    }

    // Tama: uma chama acesa, só com a ilha aberta. Horizontal: na coluna da
    // esquerda, centrada sobre o botão de energia e logo acima dele (soulHeight
    // já cabe entre a hora e o botão). Vertical: na fileira de baixo, depois
    // de energia, Controles e config, centrada na altura deles (antes da
    // coluna do conteúdo, que começa 16 px depois das abas; abaixo da bandeja).
    readonly property bool mascotOn: (island.shell.mascot || {}).enabled === true
    SoulItem {
        id: soul
        height: island.soulHeight
        width: height * 5.6 / 11
        x: island.vertical ? island.railX(width)
                           : powerButton.x + (powerButton.width - width) / 2
        y: island.vertical ? configButton.y - 6 - height
                           : powerButton.y - 4 - height
        z: 1
        // Notas e Config usam a largura toda da ilha (as colunas): ali a
        // Tama ficava por cima do "Nova pasta" e da navegação; nelas ela
        // descansa.
        running: island.mascotOn && island.contentT > 0 && !Shell.fullscreenApp && !(island.wideTab && !island.vertical)
        opacity: running ? 1 : 0
        visible: running || opacity > 0
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        quality: "tiny"
        // O cursor em cima não espalha as partículas: a Tama brilha mais
        // (flare ao entrar, nível alto enquanto fica) e assenta devagar ao sair.
        HoverHandler {
            onHoveredChanged: {
                if (hovered)
                    soul.flare()
                soul.level = hovered ? 0.7 : 0
            }
        }
        // Roxa pensando na Pesquisa; azul com música nos Controles; devagar
        // depois de um tempo parada.
        state: island.searchActive ? "thinking"
             : island.currentName === "Controles" && Media.playing ? "happy" : "calm"
        pace: idle.sleepy ? 0.6 : 1
    }

    // Hora no pé da ilha (nas laterais, no topo da faixa). Clicar abre (ou fecha) o
    // Calendário.
    Text {
        id: almaClock
        visible: island.contentT > 0
        opacity: island.fade(0)
        // Horizontal: no meio da faixa de baixo, entre a energia e a config.
        x: island.vertical ? island.railX(width) : (island.width - width) / 2
        y: island.vertical ? island.insetTop + 10 + (30 - height) / 2
                           : island.height - island.insetBottom - 12 - island.cornerSize / 2 - height / 2
        z: 1
        // Na faixa estreita das laterais, sem os segundos (não cabem).
        text: Qt.formatTime(almaTick.now, island.vertical ? "HH:mm" : island.clockFormat)
        font.features: { "tnum": 1 }
        color: island.currentName === "Calendário" || clockArea.containsMouse ? island.text.accent : island.text.primary
        font.pixelSize: 14
        font.weight: Font.DemiBold

        QtObject { id: almaTick; property date now: new Date() }
        Timer {
            interval: 1000
            repeat: true
            running: almaClock.visible
            triggeredOnStart: true
            onTriggered: almaTick.now = new Date()
        }
        MouseArea {
            id: clockArea
            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton)
                    island.requestSend("calendar", clockArea, mouse)
                else if (island.isDocked("calendar"))
                    island.dockedOpenRequested("calendar")
                else
                    island.openExtra("Calendário")
            }
        }
    }

    // Bolinha do Claude, à direita da hora, no mesmo jeito dos outros botões
    // (sino, bandeja), com o asterisco na cor do Claude; clicar abre o painel
    // com os gráficos. Só aparece se o Claude já rodou neste PC (Config >
    // Claude desliga).
    readonly property bool claudeOn: ClaudeUsage.available && (shell.claude || {}).button !== false
    Binding {
        target: ClaudeUsage
        property: "active"
        value: island.expanded && island.claudeOn && !Shell.fullscreenApp
    }
    PanelButton {
        id: claudeBall
        island: island
        panel: "Claude"
        dockId: "claude"
        shown: island.claudeOn
        currentColor: "#d97757"
        tip: ClaudeUsage.hasLimits ? qsTr("Claude · sessão %1% · semana %2%")
            .arg(Math.round(ClaudeUsage.session * 100)).arg(Math.round(ClaudeUsage.week * 100)) : "Claude"
        opacity: island.fade(0)
        // Horizontal: no canto de cima à esquerda (onde a hora ficava).
        x: island.vertical ? island.railX(width) : island.insetLeft + 18
        y: island.insetTop + 10 + (island.vertical ? 30 + 6 : 0)
        // Com os limites: o uso em dois an\u00E9is (fora 5 h, dentro a semana);
        // sem eles, o asterisco.
        UsageRings {
            anchors.centerIn: parent
            width: 20
            height: 20
            visible: ClaudeUsage.hasLimits
            session: ClaudeUsage.session
            week: ClaudeUsage.week
            track: Qt.alpha(island.text.primary, 0.12)
        }
        Text {
            anchors.centerIn: parent
            visible: !ClaudeUsage.hasLimits
            text: "\u273B"
            color: "#d97757"
            font.pixelSize: 13
        }
    }

    // Energia no canto de baixo à esquerda; configuração no oposto, com os
    // Controles logo acima. Nas laterais ficam lado a lado no pé da coluna.
    PanelButton {
        id: powerButton
        island: island
        flat: true
        tipAbove: true
        width: island.cornerSize
        glyph: "\uE7E8"
        panel: "Energia"
        dockId: "power"
        x: island.vertical ? island.railX(width) : island.insetLeft + 18
        y: island.height - island.insetBottom - 12 - height
    }
    PanelButton {
        id: configButton
        island: island
        flat: true
        tipAbove: true
        width: island.cornerSize
        glyph: "\uE713"
        panel: "Config"
        dockId: "config"
        x: island.vertical ? powerButton.x : island.width - island.insetRight - 18 - width
        y: island.vertical ? powerButton.y - 2 * (height + 6) : powerButton.y
    }
    PanelButton {
        island: island
        flat: true
        tipAbove: true
        width: island.cornerSize
        glyph: "\uE9E9"
        panel: "Controles"
        dockId: "controls"
        x: island.vertical ? powerButton.x : configButton.x
        y: island.vertical ? powerButton.y - height - 6 : configButton.y - height - 6
    }

    // Sino das notificações, à esquerda da bandeja; com
    // notificação não vista ganha um ponto vermelho.
    PanelButton {
        id: bellPill
        readonly property Item anchorItem: trayPill.visible ? trayPill : null
        island: island
        panel: "Notificações"
        dockId: "notifications"
        glyph: "\uEA8F"
        shown: island.notifyOn
        x: island.vertical ? island.railX(width)
         : (anchorItem ? anchorItem.x - width - 6 : island.width - island.insetRight - 18 - width)
        // Vertical: embaixo da bandeja (ou no lugar dela).
        y: island.vertical && anchorItem ? trayPill.y + trayPill.height + 6 : trayPill.y
        Rectangle {
            visible: Notifications.unread > 0
            x: parent.width - width - 5
            y: 5
            width: 7
            height: 7
            radius: 3.5
            color: "#ff4730"
        }
    }

    // Mídia: botão próprio (antes ficava dentro dos Controles), com a capa do
    // que toca; abre o cartão de mídia. À esquerda do sino (nas laterais,
    // embaixo dele). Botão direito: enviar para um lugar da borda.
    PanelButton {
        id: mediaPill
        readonly property Item before: bellPill.visible ? bellPill : trayPill.visible ? trayPill : null
        island: island
        panel: "Mídia"
        dockId: "media"
        shown: Media.available
        glyph: Media.cover !== "" ? "" : "\uE8D6"
        tip: Media.title !== "" ? Media.title : qsTr("Mídia")
        x: island.vertical ? island.railX(width)
         : (before ? before.x - width - 6 : island.width - island.insetRight - 18 - width)
        y: island.vertical ? (before ? before.y + before.height + 6 : trayPill.y) : trayPill.y
        Image {
            anchors.centerIn: parent
            width: 16
            height: 16
            visible: Media.cover !== ""
            source: visible ? Media.cover : ""
            fillMode: Image.PreserveAspectCrop
            smooth: true
            mipmap: true
        }
    }

    // Presets: à esquerda da mídia (nas laterais, embaixo dela); só quando
    // ligado (nasce desligado, WidgetRegistry.optIn).
    PanelButton {
        id: presetsPill
        readonly property Item before: mediaPill.visible ? mediaPill : bellPill.visible ? bellPill : trayPill.visible ? trayPill : null
        island: island
        panel: "Presets"
        dockId: "presets"
        glyph: ""
        tip: Presets.dirty ? qsTr("Presets · alterado") : qsTr("Presets")
        x: island.vertical ? island.railX(width)
         : (before ? before.x - width - 6 : island.width - island.insetRight - 18 - width)
        y: island.vertical ? (before ? before.y + before.height + 6 : trayPill.y) : trayPill.y
    }

    // Bandeja numa bola só: até 4 ícones empilhados dentro (1 no meio, 2
    // lado a lado, 3 em triângulo, 4 em quadrado), cada um num disco da cor
    // da ilha que recorta o vizinho; clicar abre a bandeja completa (clique,
    // menu e reorganizar ficam lá).
    PanelButton {
        id: trayPill
        readonly property int maxIcons: 4
        readonly property int shownIcons: Math.min(maxIcons, Tray.count)
        island: island
        panel: "Bandeja"
        dockId: "tray"
        shown: Tray.count > 0
        tip: Tray.count > maxIcons ? qsTr("Bandeja · %1 ícones").arg(Tray.count) : qsTr("Bandeja")
        x: island.vertical ? island.railX(width) : island.width - island.insetRight - 18 - width
        y: island.vertical ? island.insetTop + 10 + island.tabsTop + tabBar.height + 8
                           : island.insetTop + 10

        // Lugar (centro, relativo ao meio da bola) e tamanho de cada ícone.
        function slot(i, n) {
            if (n <= 1) return { x: 0, y: 0, d: 18 }
            if (n === 2) return { x: i === 0 ? -5 : 5, y: 0, d: 15 }
            if (n === 3) return [{ x: -5, y: -4, d: 13 }, { x: 5, y: -4, d: 13 }, { x: 0, y: 5, d: 13 }][i]
            return { x: i % 2 === 0 ? -5 : 5, y: i < 2 ? -5 : 5, d: 12 }
        }
        Repeater {
            model: Tray
            delegate: Rectangle {
                required property int index
                required property string icon
                required property bool hidden
                readonly property var place: trayPill.slot(index, trayPill.shownIcons)
                visible: !hidden && index < trayPill.maxIcons
                z: trayPill.maxIcons - index
                x: trayPill.width / 2 + (place ? place.x : 0) - width / 2
                y: trayPill.height / 2 + (place ? place.y : 0) - height / 2
                width: place ? place.d + 2 : 0
                height: width
                radius: width / 2
                color: island.tokens.frame.color
                Image {
                    anchors.centerIn: parent
                    width: parent.width - 3
                    height: width
                    source: parent.icon
                    smooth: true
                    mipmap: true
                }
            }
        }
    }

    // Cinco minutos sem abrir a ilha: a Tama desacelera. Ao abrir, aviva.
    QtObject { id: idle; property bool sleepy: false }
    Timer {
        interval: 5 * 60 * 1000
        running: !island.expanded
        onTriggered: idle.sleepy = true
    }
    onExpandedChanged: {
        hoverArmed = expanded && hover.hovered
        if (!expanded) {
            holdOpen = false
            pendingSearch = ""
            // Recolheu: na próxima vez abre na aba inicial (sem painel extra).
            extraTab = ""
            currentTab = homeTab()
            taskView = false
            if (tabLoader.item && tabLoader.item.selected !== undefined)
                tabLoader.item.selected = -1
            if (tabLoader.item && tabLoader.item.closeMenu)
                tabLoader.item.closeMenu()
        }
        if (expanded) {
            // Primeira abertura (ou aba escondida nesse meio-tempo): nunca na Apps escondida.
            fixHiddenTab()
            if (tabLoader.item && tabLoader.item.revealActive)
                tabLoader.item.revealActive()
            idle.sleepy = false
            soul.flare()
            // Abriu com notificação esperando: mostra a lista (se ela mora aqui).
            if (island.notifyOn && Notifications.unread > 0 && !island.isDocked("notifications"))
                extraTab = "Notificações"
        }
    }
}
