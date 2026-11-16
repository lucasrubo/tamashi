import QtQuick
import Tamashi

// Aba Apps: janelas abertas. Clique foca (ou minimiza a que já está em foco),
// botão do meio ou o × fecha. No Win+Tab, a seleção é movida pelo hook
// (Tab/Shift+Tab com o Win segurado) e soltar o Win abre a selecionada.
FocusScope {
    id: tab

    required property var tokens
    // Largura final da ilha aberta: as colunas não mudam durante a mola.
    required property real layoutWidth
    // Nas laterais: lista de cima para baixo, ícone e título lado a lado.
    property bool vertical: false
    // Rolagem, como uma dock: duas fileiras à mostra, as outras embaixo, e a
    // roda do mouse passa de uma em uma.
    property bool scrollRows: false
    // Rolagem (Config > Ilha): fileiras à mostra e blocos por fileira
    // (0 = quantos couberem na largura da ilha).
    property int rowsShown: 2
    property int perRow: 0
    // Altura que a ilha consegue dar: fileiras a mais que isso não aparecem.
    property real maxHeight: 100000
    // Só ícones (Config > Ilha): blocos menores sem o título; o título vira
    // dica com o mouse em cima. Vale também nas laterais, em grade.
    property bool iconsOnly: false
    readonly property bool compact: iconsOnly
    // Nas laterais, sem "só ícones": lista com ícone e título em cada linha.
    readonly property bool listMode: vertical && !compact
    readonly property bool rolling: scrollRows && !vertical
    signal activated()
    signal done()

    readonly property var text: tokens.text
    readonly property int fitColumns: Math.max(1, Math.floor(layoutWidth / grid.cellWidth))
    // Nas laterais, uma coluna (lista, ou só os ícones um embaixo do outro).
    readonly property int columns: listMode || vertical ? 1 : rolling && perRow > 0 ? Math.min(perRow, fitColumns) : fitColumns
    readonly property int maxRows: vertical ? Math.max(1, Math.min(12, Math.floor(maxHeight / grid.cellHeight)))
        : scrollRows ? Math.max(1, Math.min(rowsShown, Math.floor(maxHeight / grid.cellHeight))) : 3
    readonly property int totalRows: Math.max(1, Math.ceil(grid.count / columns))
    readonly property int rows: Math.min(maxRows, totalRows)
    // Rolagem: primeira fileira à mostra e quantas posições existem.
    readonly property int currentRow: Math.round(grid.contentY / grid.cellHeight)
    readonly property int lastRow: Math.max(0, totalRows - rows)

    // Ao abrir a ilha: a janela em foco à mostra (ou o começo), sem animar.
    function revealActive() {
        if (!rolling)
            return
        let row = 0
        for (let i = 0; i < grid.count; ++i) {
            const item = grid.itemAtIndex(i)
            if (item && item.active) { row = Math.floor(i / columns); break }
        }
        rowScroll.stop()
        grid.contentY = Math.min(row, lastRow) * grid.cellHeight
    }

    function showRow(row) {
        row = Math.max(0, Math.min(lastRow, row))
        rowScroll.stop()
        rowScroll.to = row * grid.cellHeight
        rowScroll.start()
    }

    // Garante a fileira de um índice à mostra (Win+Tab, setas).
    function revealIndex(i) {
        const row = Math.floor(i / columns)
        if (row < currentRow)
            showRow(row)
        else if (row >= currentRow + rows)
            showRow(row - rows + 1)
    }
    implicitHeight: rows * grid.cellHeight
    // Só a largura dos blocos (e dos pontinhos da rolagem).
    // Nas laterais: a lista usa a largura toda; só ícones, só a coluna.
    implicitWidth: vertical ? (listMode ? layoutWidth : grid.cellWidth)
        : Math.max(1, Math.min(grid.count, columns)) * grid.cellWidth + (rolling && lastRow > 0 ? 24 : 0)

    // -1 = sem seleção de teclado (uso só com o mouse).
    property int selected: -1
    // Menu do clique direito aberto: a ilha não fecha sozinha.
    readonly property bool busy: contextMenu.visible || dragItem !== null
    readonly property bool menuOpen: contextMenu.visible
    function closeMenu() { contextMenu.visible = false }

    // Win+Tab e Alt+Tab: só as janelas abertas, como no Windows (os
    // fixados parados ficam de fora). Começa na seguinte à que está em foco.
    function runningStep(from, delta) {
        const n = grid.count
        for (let k = 1; k <= n; ++k) {
            const i = ((from + delta * k) % n + n) % n
            if (Windows.isRunning(i))
                return i
        }
        return -1
    }
    // Config > Teclado, "mais recentes primeiro": o Tab anda pelas abertas
    // na ordem de uso, como o Alt+Tab do Windows (as setas seguem a grade).
    readonly property bool recentOrder: ((Config.shell.hotkeys || {}).switchOrder || "") === "recent"
    function recentRows() {
        const out = []
        for (let i = 0; i < grid.count; ++i)
            if (Windows.isRunning(i))
                out.push(i)
        return out.sort((a, b) => Windows.recentRank(a) - Windows.recentRank(b))
    }
    function beginSelection() {
        if (recentOrder) {
            // A primeira é a em foco: começa na anterior a ela.
            const seq = recentRows()
            selected = seq.length === 0 ? -1 : seq.length > 1 && Windows.isActiveRow(seq[0]) ? seq[1] : seq[0]
            if (selected >= 0)
                reveal(selected)
            return
        }
        let current = -1
        for (let i = 0; i < grid.count; ++i) {
            const item = grid.itemAtIndex(i)
            if (item && item.active) { current = i; break }
        }
        selected = grid.count === 0 ? -1 : runningStep(current < 0 ? -1 : current, 1)
        if (selected >= 0)
            reveal(selected)
    }
    function reveal(i) {
        if (rolling)
            revealIndex(i)
        else
            grid.positionViewAtIndex(i, GridView.Contain)
    }
    // Tab/Shift+Tab andam pelas abertas; as setas (dx + fileira), também,
    // pulando os fixados parados no caminho.
    function move(delta) {
        if (grid.count === 0)
            return
        const from = selected < 0 ? 0 : selected
        let i = ((from + delta) % grid.count + grid.count) % grid.count
        if (!Windows.isRunning(i))
            i = runningStep(i, delta < 0 ? -1 : 1)
        if (i < 0)
            return
        selected = i
        reveal(selected)
    }
    // Tab/Shift+Tab: na ordem de uso, se for a escolhida; senão como as setas.
    function step(delta) {
        if (!recentOrder) {
            move(delta)
            return
        }
        const seq = recentRows()
        if (seq.length === 0)
            return
        const cur = seq.indexOf(selected)
        selected = seq[cur < 0 ? 0 : ((cur + delta) % seq.length + seq.length) % seq.length]
        reveal(selected)
    }
    function open(i) {
        const item = grid.itemAtIndex(i)
        if (!item)
            return
        if (item.launcher)
            Windows.launchPin(item.pinIndex)
        else
            Windows.activateRow(i)
        tab.activated()
    }

    // Arrastando um bloco: ele vai mudando de lugar ao vivo (os outros abrem
    // espaço, animados) e o ícone segue o cursor. Fixados só entre fixados,
    // janelas só entre janelas.
    property Item dragItem: null
    property point ghostAt
    property bool justDragged: false

    // Casa da grade sob o ponto (coordenadas do conteúdo da grade), ou -1.
    function slotAt(x, y) {
        const col = Math.floor(x / grid.cellWidth), row = Math.floor(y / grid.cellHeight)
        if (col < 0 || col >= tab.columns || row < 0)
            return -1
        const i = row * tab.columns + col
        return i < grid.count ? i : -1
    }

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Right: move(1); break
        case Qt.Key_Left: move(-1); break
        case Qt.Key_Down: move(tab.columns); break
        case Qt.Key_Up: move(-tab.columns); break
        case Qt.Key_Tab: move(1); break
        case Qt.Key_Backtab: move(-1); break
        case Qt.Key_Return:
        case Qt.Key_Enter: open(selected); break
        case Qt.Key_Delete: {
            const item = grid.itemAtIndex(selected)
            if (item) Windows.close(item.hwnd)
            break
        }
        case Qt.Key_Escape: if (menuOpen) closeMenu(); else tab.done(); break
        default: return
        }
        event.accepted = true
    }

    GridView {
        id: grid
        // Só a largura dos itens, centralizada: poucos apps ficam no meio.
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        // Rolagem: a ilha pode ser mais alta que as fileiras (Alma, botões dos
        // cantos); sem prender a altura a fileira seguinte vazaria. Só a
        // altura muda entre os modos: soltar anchors.bottom guardava a altura
        // ancorada (0 com a ilha fechada) e a rolagem ficava vazia.
        height: tab.rolling ? tab.rows * cellHeight : tab.height
        // Todos os blocos criados: revealActive acha a janela em foco mesmo
        // fora da vista.
        cacheBuffer: tab.rolling ? 4000 : 0
        width: tab.listMode ? tab.layoutWidth : Math.max(1, Math.min(count, tab.columns)) * cellWidth
        clip: true
        model: Windows
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: tab.listMode ? tab.layoutWidth : tab.compact ? 56 : 96
        cellHeight: tab.listMode ? 44 : tab.compact ? 56 : 84
        // Rolagem: sem arrastar, a roda troca de fileira inteira.
        interactive: !tab.rolling

        // Reordenar, abrir e fechar janelas: os blocos deslizam para o lugar
        // novo; quem chega cresce do centro, quem sai encolhe e some.
        move: Transition {
            NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic }
        }
        moveDisplaced: Transition {
            NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic }
        }
        displaced: Transition {
            NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic }
            NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 }
        }
        add: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.7; to: 1; duration: 260; easing.type: Easing.OutBack }
        }
        remove: Transition {
            NumberAnimation { property: "opacity"; to: 0; duration: 180 }
            NumberAnimation { property: "scale"; to: 0.7; duration: 180; easing.type: Easing.InCubic }
        }

        NumberAnimation on contentY {
            id: rowScroll
            running: false
            duration: 220
            easing.type: Easing.OutCubic
        }
        WheelHandler {
            enabled: tab.rolling && tab.lastRow > 0
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            // Touchpad manda rajadas pequenas: acumula até um "dente" da roda.
            property real pending: 0
            onWheel: event => {
                pending += event.angleDelta.y
                if (Math.abs(pending) < 120)
                    return
                const step = pending < 0 ? 1 : -1
                pending = 0
                tab.showRow((rowScroll.running ? rowScroll.to / grid.cellHeight : tab.currentRow) + step)
            }
        }

        delegate: Item {
            id: tile
            required property int index
            required property var hwnd
            required property string title
            required property string app
            required property string icon
            required property bool active
            required property bool minimized
            required property bool pinned
            required property bool launcher
            // Pedindo atenção (piscaria na barra do Windows): pisca em vermelho
            // até ganhar o foco.
            required property bool flashing
            required property int pinIndex
            // Agrupado por programa: quantas janelas o bloco junta.
            required property int windows
            readonly property bool picked: index === tab.selected
            // Sendo arrastado: a casa dele fica marcada (é onde ele vai cair)
            // e o ícone de verdade viaja com o cursor.
            readonly property bool dragged: tab.dragItem === tile
            readonly property bool hovered: area.containsMouse || closeArea.containsMouse
            onHoveredChanged: {
                if (hovered)
                    tab.hoveredTile = tile
                else if (tab.hoveredTile === tile)
                    tab.hoveredTile = null
            }

            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: tab.listMode ? 2 : 4
                radius: tab.listMode ? 12 : 14
                color: tile.picked ? Qt.alpha(tab.text.accent, 0.28)
                     : tile.active ? Qt.alpha(tab.text.accent, 0.16)
                     : (area.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : "transparent")
                border.width: tile.active || tile.picked || tile.dragged ? 1 : 0
                border.color: Qt.alpha(tab.text.accent, tile.picked || tile.dragged ? 0.8 : 0.45)
                Behavior on color { ColorAnimation { duration: 120 } }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: tab.listMode ? 2 : 4
                radius: tab.listMode ? 12 : 14
                visible: tile.flashing
                color: Qt.alpha(tab.text.danger, 0.22)
                border.width: 1
                border.color: Qt.alpha(tab.text.danger, 0.8)
                SequentialAnimation on opacity {
                    running: tile.flashing
                    loops: Animation.Infinite
                    NumberAnimation { from: 1; to: 0.25; duration: 650; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.25; to: 1; duration: 650; easing.type: Easing.InOutSine }
                }
            }

            Image {
                id: iconImage
                x: tab.listMode ? 12 : (parent.width - width) / 2
                y: tab.listMode || tab.compact ? (parent.height - height) / 2 : 12
                width: tab.listMode ? 24 : 28
                height: width
                source: tile.icon
                sourceSize: Qt.size(64, 64)
                asynchronous: true
                smooth: true
                mipmap: true
                opacity: tile.dragged ? 0.15 : tile.launcher ? 0.4 : 1
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }

            // Fixado: alfinete pequeno no canto.
            Text {
                visible: tile.pinned
                x: tab.listMode ? 4 : 9
                y: tab.listMode ? 4 : 8
                text: "\uE718"
                font.family: "Segoe Fluent Icons"
                font.pixelSize: 9
                color: Qt.alpha(tab.text.secondary, 0.8)
            }

            // Várias janelas do mesmo app: quantas, no canto do ícone.
            Rectangle {
                visible: tile.windows > 1
                x: iconImage.x + iconImage.width - width / 2 - 2
                y: iconImage.y - 4
                width: Math.max(16, countText.implicitWidth + 8)
                height: 16
                radius: 8
                color: tab.text.accent
                Text {
                    id: countText
                    anchors.centerIn: parent
                    text: tile.windows
                    color: tab.tokens.scheme === "light" ? "white" : tab.tokens.frame.color
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }
            }

            Text {
                visible: !tab.compact
                x: tab.listMode ? iconImage.x + iconImage.width + 10 : 7
                y: tab.listMode ? (parent.height - height) / 2 : iconImage.y + iconImage.height + 6
                width: tab.listMode ? parent.width - x - 34 : parent.width - 14
                horizontalAlignment: tab.listMode ? Text.AlignLeft : Text.AlignHCenter
                text: tile.title
                color: tile.launcher ? Qt.alpha(tab.text.secondary, 0.7) : tab.text.primary
                opacity: tile.dragged ? 0.15 : 1
                font.pixelSize: tab.listMode ? 12 : 11
                wrapMode: tab.listMode ? Text.NoWrap : Text.Wrap
                maximumLineCount: tab.listMode ? 1 : 2
                elide: Text.ElideRight
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                property point pressAt
                onPressed: mouse => {
                    pressAt = Qt.point(mouse.x, mouse.y)
                    tab.justDragged = false
                }
                onPositionChanged: mouse => {
                    if (!(pressedButtons & Qt.LeftButton))
                        return
                    if (tab.dragItem === null) {
                        if (Math.abs(mouse.x - pressAt.x) + Math.abs(mouse.y - pressAt.y) < 10)
                            return
                        tab.dragItem = tile
                    }
                    tab.ghostAt = mapToItem(tab, mouse.x, mouse.y)
                    // A casa sob o cursor pela geometria (e não pelo bloco que
                    // está lá, que pode estar no meio da animação): sem vaivém.
                    const p = mapToItem(grid.contentItem, mouse.x, mouse.y)
                    const slot = tab.slotAt(p.x, p.y)
                    const other = slot >= 0 ? grid.itemAtIndex(slot) : null
                    if (other && slot !== tile.index && other.pinned === tile.pinned)
                        Windows.moveRow(tile.index, slot)
                }
                onReleased: {
                    if (tab.dragItem === tile) {
                        Windows.commitOrder()
                        tab.dragItem = null
                        tab.justDragged = true
                    }
                }
                onCanceled: tab.dragItem = null
                onClicked: mouse => {
                    if (tab.justDragged) {
                        tab.justDragged = false
                        return
                    }
                    if (mouse.button === Qt.RightButton) {
                        const p = mapToGlobal(mouse.x, mouse.y)
                        contextMenu.openFor(tile, p.x, p.y)
                    } else if (mouse.button === Qt.MiddleButton) {
                        if (!tile.launcher)
                            Windows.close(tile.hwnd)
                    } else if (tile.launcher) {
                        Windows.launchPin(tile.pinIndex)
                        tab.activated()
                    } else if (tile.windows > 1) {
                        // Várias janelas do app: a lista delas, embaixo do bloco.
                        const p = mapToGlobal(width / 2, height)
                        contextMenu.openFor(tile, p.x, p.y, true)
                    } else {
                        Windows.activateRow(tile.index)
                        tab.activated()
                    }
                }
            }

            // Arquivo arrastado de fora (Explorer) e segurado em cima do bloco:
            // traz a janela pra frente, como a barra do Windows, pra soltar nela.
            DropArea {
                anchors.fill: parent
                enabled: !tile.launcher
                onEntered: drag => {
                    if (drag.hasUrls)
                        raiseTimer.restart()
                }
                onExited: raiseTimer.stop()
                onDropped: raiseTimer.stop()
                Timer {
                    id: raiseTimer
                    interval: 600
                    onTriggered: {
                        Windows.activateRow(tile.index)
                        tab.activated()
                    }
                }
            }

            // Fechar: aparece no hover, por cima da área do bloco.
            Rectangle {
                anchors.top: tab.listMode ? undefined : parent.top
                anchors.verticalCenter: tab.listMode ? parent.verticalCenter : undefined
                anchors.right: parent.right
                anchors.margins: 7
                width: 18
                height: 18
                radius: 9
                visible: !tile.launcher && (area.containsMouse || closeArea.containsMouse)
                color: closeArea.containsMouse ? Qt.alpha(tab.text.danger, 0.85) : Qt.alpha(tab.text.primary, 0.12)

                Text {
                    anchors.centerIn: parent
                    text: "×"
                    color: tab.text.primary
                    font.pixelSize: 13
                }
                MouseArea {
                    id: closeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Windows.close(tile.hwnd)
                }
            }
        }
    }

    // Ícone que segue o cursor durante o arraste.
    Image {
        visible: tab.dragItem !== null
        z: 12
        width: 34
        height: 34
        x: tab.ghostAt.x - width / 2
        y: tab.ghostAt.y - height / 2
        source: tab.dragItem ? tab.dragItem.icon : ""
        sourceSize: Qt.size(64, 64)
        smooth: true
        mipmap: true
        opacity: 0.95
        scale: visible ? 1.1 : 0.8
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
    }

    // Só ícones: o título da janela sob o mouse, como dica (numa janela
    // própria, que pode passar da ilha). Acompanha o bloco ao trocar de um
    // para outro.
    property Item hoveredTile: null
    onHoveredTileChanged: {
        if (!hoveredTile)
            return
        const p = hoveredTile.mapToItem(tab, 0, 0)
        tipAnchor.x = p.x
        tipAnchor.y = p.y
        tipAnchor.width = hoveredTile.width
        tipAnchor.height = hoveredTile.height
        tileTip.place()
    }
    Item {
        id: tipAnchor
        z: 50
        visible: tab.compact
        IconTip {
            id: tileTip
            text: tab.hoveredTile ? tab.hoveredTile.title : ""
            hovered: tab.hoveredTile !== null && tab.dragItem === null && !contextMenu.visible
            tokens: tab.tokens
        }
    }

    // Clique direito num app: menu numa janela própria, que pode passar da
    // ilha. Fecha com um clique em qualquer lugar fora dele (área de trabalho,
    // outro app, abas, rodapé: hook do mouse do Shell), o app perder/ganhar
    // foco ou a ilha recolher. Dentro da aba, o clique que fecha não chega
    // aos apps.
    MouseArea {
        anchors.fill: parent
        z: 9
        visible: contextMenu.visible
        acceptedButtons: Qt.AllButtons
        onPressed: contextMenu.visible = false
    }
    Connections {
        target: Qt.application
        function onStateChanged() { contextMenu.visible = false }
    }
    Connections {
        target: Shell
        enabled: contextMenu.visible
        function onPressedOutside() { contextMenu.visible = false }
    }
    Window {
        id: contextMenu
        property var hwnd: 0
        property bool minimized: false
        property bool pinned: false
        property bool launcher: false
        property int pinIndex: -1
        // Bloco agrupado: a linha e as janelas dele (clicar vai para ela).
        property int row: -1
        property var groupRows: []
        // Aberto pelo clique esquerdo num bloco agrupado: só as janelas.
        property bool windowsOnly: false
        readonly property int groupRowH: 34
        // Jump List do app (recentes, tarefas), já em linhas: cabeçalho por
        // lista e até kMaxJump itens no total.
        property var jumpRows: []
        readonly property int kMaxJump: 8
        // Mesmo tipo de janela da ilha, presa a ela (fica sempre por cima) e
        // na mesma tela (mesma escala).
        transientParent: tab.Window.window
        screen: tab.Window.window ? tab.Window.window.screen : Qt.application.screens[0]
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
        color: "transparent"
        visible: false
        onVisibleChanged: Shell.watchPressOutside(contextMenu, visible)
        Component.onDestruction: Shell.watchPressOutside(contextMenu, false)
        width: jumpRows.length > 0 || groupRows.length > 0 ? 280 : 200
        // Altura pelas linhas, já na hora de abrir (a Column só arruma no
        // quadro seguinte): cabeçalho 22, item 26, divisória 1, ação 30.
        height: {
            let h = 8
            if (groupRows.length > 0)
                h += groupRows.length * groupRowH + (windowsOnly ? 0 : 1)
            for (let i = 0; i < jumpRows.length; ++i)
                h += jumpRows[i].header ? 22 : 26
            if (jumpRows.length > 0)
                h += 1
            return h + actions.length * 30
        }

        Timer {
            id: activateLater
            property var hwnd: 0
            interval: 50
            onTriggered: {
                Windows.activate(hwnd)
                tab.activated()
            }
        }

        // x, y: ponto do clique na tela (px lógicos). windowsOnly: a lista
        // das janelas do bloco, centrada em x, sem a Jump List nem as ações.
        function openFor(tile, x, y, windowsOnly) {
            contextMenu.windowsOnly = windowsOnly === true
            contextMenu.hwnd = tile.hwnd
            contextMenu.minimized = tile.minimized
            contextMenu.pinned = tile.pinned
            contextMenu.launcher = tile.launcher
            contextMenu.pinIndex = tile.pinIndex
            contextMenu.row = tile.index
            contextMenu.groupRows = tile.windows > 1 ? Windows.groupWindows(tile.index) : []
            const target = tile.launcher ? Windows.pinBubbleTarget(tile.pinIndex) : Windows.bubbleTarget(tile.hwnd)
            contextMenu.inBubble = target.target ? Pins.has(target.target) : false
            const rows = []
            let shown = 0, last = ""
            const items = contextMenu.windowsOnly ? []
                        : tile.launcher ? Windows.pinJumpList(tile.pinIndex) : Windows.jumpList(tile.hwnd)
            for (let i = 0; i < items.length && shown < kMaxJump; ++i) {
                if (items[i].category !== last) {
                    last = items[i].category
                    rows.push({ header: true, label: last })
                }
                rows.push({ header: false, label: items[i].title, index: i })
                ++shown
            }
            contextMenu.jumpRows = rows
            // Dentro da área útil da tela da ilha (sem a barra do Windows);
            // sem espaço embaixo, abre para cima.
            const m = 8
            const area = Shell.availableGeometry(tab.Window.window)
            const left = area.x + m, top = area.y + m
            const right = area.x + area.width - m
            const bottom = area.y + area.height - m
            const wantX = contextMenu.windowsOnly ? x - width / 2 : x
            contextMenu.x = Math.max(left, Math.min(wantX, right - width))
            contextMenu.y = Math.max(top, y + height > bottom ? y - height : y)
            contextMenu.show()
            contextMenu.raise()
        }
        // × (ou clique do meio) numa janela do bloco: fecha só ela. A linha
        // sai no giro seguinte (o delegate que chamou não pode sumir no meio
        // do próprio handler); sem nenhuma, o menu fecha.
        function closeWindow(hwnd) {
            Windows.close(hwnd)
            Qt.callLater(() => {
                const rest = groupRows.filter(w => Number(w.hwnd) !== Number(hwnd))
                if (rest.length === 0)
                    visible = false
                else
                    groupRows = rest
            })
        }
        function run(what) {
            visible = false
            if (what === "close")
                Windows.close(hwnd)
            else if (what === "closeAll")
                Windows.closeGroup(row)
            else if (what === "pin")
                Windows.pin(hwnd)
            else if (what === "unpin")
                Windows.unpin(pinIndex)
            else if (what === "launch")
                Windows.launchPin(pinIndex)
            else if (what === "bubble") {
                const t = launcher ? Windows.pinBubbleTarget(pinIndex) : Windows.bubbleTarget(hwnd)
                Pins.toggleTarget(t.target || "", t.name || "")
            }
            else
                Windows.action(hwnd, what)
            if (what === "new" || what === "restore" || what === "launch")
                tab.activated()
        }

        // Itens do menu: atalho de fixado fechado só abre e desafixa; janela
        // tem as ações dela e fixar/desafixar.
        // Já está numa bolha da ilha (o menu muda para tirar).
        property bool inBubble: false
        readonly property var bubbleAction: ({ what: "bubble", label: inBubble ? qsTr("Tirar da bolha") : qsTr("Fixar na bolha"),
                                               glyph: inBubble ? "\uE77A" : "\uE840" })
        readonly property var actions: windowsOnly ? [] : launcher ? [
            { what: "launch", label: qsTr("Abrir"), glyph: "\uE8A7" },
            { what: "unpin", label: qsTr("Desafixar"), glyph: "\uE77A" },
            bubbleAction
        ] : [
            { what: "new", label: qsTr("Nova janela"), glyph: "\uE710" },
            { what: pinned ? "unpin" : "pin", label: pinned ? qsTr("Desafixar") : qsTr("Fixar na barra"),
              glyph: pinned ? "\uE77A" : "\uE718" },
            bubbleAction,
            { what: "location", label: qsTr("Abrir local do arquivo"), glyph: "\uE838" },
            { what: "properties", label: qsTr("Propriedades"), glyph: "\uE946" },
            { what: minimized ? "restore" : "minimize", label: minimized ? qsTr("Restaurar") : qsTr("Minimizar"),
              glyph: minimized ? "\uE923" : "\uE921" },
            { what: "close", label: qsTr("Fechar janela"), glyph: "\uE711" }
        ].concat(groupRows.length > 1 ? [{ what: "closeAll", label: qsTr("Fechar todas as janelas"), glyph: "\uE711" }] : [])

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: tab.tokens.scheme === "light" ? tab.tokens.surface : Qt.darker(tab.tokens.frame.color, 0.85)
            border.width: 1
            border.color: Qt.alpha(tab.text.primary, 0.1)
        }

        Column {
            id: menuColumn
            x: 4
            y: 4
            width: contextMenu.width - 8

            // Agrupado: as janelas do app, pelo título (clicar vai para ela).
            Repeater {
                model: contextMenu.groupRows
                delegate: Rectangle {
                    id: groupRow
                    required property var modelData
                    width: menuColumn.width
                    height: contextMenu.groupRowH
                    radius: 8
                    color: windowArea.containsMouse ? Qt.alpha(tab.text.accent, 0.16)
                         : modelData.active ? Qt.alpha(tab.text.accent, 0.08) : "transparent"
                    Image {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        height: 18
                        source: "image://appicon/" + parent.modelData.hwnd
                        sourceSize: Qt.size(36, 36)
                        asynchronous: true
                        smooth: true
                        mipmap: true
                        opacity: parent.modelData.minimized ? 0.5 : 1
                    }
                    Text {
                        x: 36
                        width: parent.width - x - 34
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.title
                        elide: Text.ElideRight
                        color: parent.modelData.minimized ? tab.text.secondary : tab.text.primary
                        font.pixelSize: 12
                        font.weight: parent.modelData.active ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        id: windowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.MiddleButton) {
                                contextMenu.closeWindow(parent.modelData.hwnd)
                                return
                            }
                            // Esconder o menu devolve a ativação à janela da
                            // ilha (que não aceita foco) depois do clique, e o
                            // Windows ficava sem janela na frente: troca de
                            // janela só depois que ele sumiu.
                            const hwnd = parent.modelData.hwnd
                            contextMenu.visible = false
                            activateLater.hwnd = hwnd
                            activateLater.restart()
                        }

                        // × no hover: fecha só esta janela (o clique do meio também).
                        Rectangle {
                            visible: windowArea.containsMouse
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 24
                            height: 24
                            radius: 6
                            color: closeArea.containsMouse ? Qt.alpha("#e81123", 0.85) : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: ""
                                font.family: "Segoe Fluent Icons"
                                font.pixelSize: 10
                                color: closeArea.containsMouse ? "white" : tab.text.secondary
                            }
                            MouseArea {
                                id: closeArea
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: contextMenu.closeWindow(groupRow.modelData.hwnd)
                            }
                        }
                    }
                }
            }
            Rectangle {
                visible: contextMenu.groupRows.length > 0 && !contextMenu.windowsOnly
                width: menuColumn.width - 16
                x: 8
                height: 1
                color: Qt.alpha(tab.text.primary, 0.1)
            }

            // Jump List: cabeçalho da lista e itens (clicar abre).
            Repeater {
                model: contextMenu.jumpRows
                delegate: Rectangle {
                    required property var modelData
                    width: menuColumn.width
                    height: modelData.header ? 22 : 26
                    radius: 8
                    color: !modelData.header && jumpArea.containsMouse ? Qt.alpha(tab.text.accent, 0.16) : "transparent"
                    Text {
                        x: parent.modelData.header ? 10 : 34
                        width: parent.width - x - 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.label
                        elide: Text.ElideMiddle
                        color: parent.modelData.header ? tab.text.secondary : tab.text.primary
                        font.pixelSize: parent.modelData.header ? 10 : 12
                        font.weight: parent.modelData.header ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        id: jumpArea
                        anchors.fill: parent
                        enabled: !parent.modelData.header
                        hoverEnabled: true
                        onClicked: {
                            contextMenu.visible = false
                            Windows.openJump(parent.modelData.index)
                            tab.activated()
                        }
                    }
                }
            }
            Rectangle {
                visible: contextMenu.jumpRows.length > 0
                width: menuColumn.width - 16
                x: 8
                height: 1
                color: Qt.alpha(tab.text.primary, 0.1)
            }

            Repeater {
                model: contextMenu.actions
                delegate: Rectangle {
                    required property var modelData
                    width: menuColumn.width
                    height: 30
                    radius: 8
                    color: itemArea.containsMouse
                           ? (modelData.what === "close" ? Qt.alpha(tab.text.danger, 0.25) : Qt.alpha(tab.text.accent, 0.16))
                           : "transparent"
                    Text {
                        id: itemIcon
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.glyph
                        font.family: "Segoe Fluent Icons"
                        font.pixelSize: 12
                        color: tab.text.secondary
                    }
                    Text {
                        x: 34
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.label
                        color: tab.text.primary
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: itemArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: contextMenu.run(parent.modelData.what)
                    }
                }
            }
        }
    }

    // Rolagem: pontinhos ao lado dizendo onde está.
    Column {
        visible: tab.rolling && tab.lastRow > 0
        anchors.left: grid.right
        anchors.leftMargin: 6
        anchors.verticalCenter: grid.verticalCenter
        spacing: 4
        Repeater {
            model: tab.lastRow + 1
            delegate: Rectangle {
                required property int index
                readonly property bool here: index === tab.currentRow
                width: 4
                height: here ? 12 : 4
                radius: 2
                color: here ? tab.text.accent : Qt.alpha(tab.text.primary, 0.25)
                Behavior on height { NumberAnimation { duration: 150 } }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    onClicked: tab.showRow(parent.index)
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: grid.count === 0
        text: qsTr("Nenhuma janela aberta")
        color: tab.text.secondary
        font.pixelSize: 14
    }
}
