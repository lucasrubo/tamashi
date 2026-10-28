pragma ComponentBehavior: Bound

import QtQuick
import Tamashi

// Menu do clique direito num bloco da dock: o mesmo da aba Apps (janelas do
// grupo, Jump List, ações) e "Mover para" com as outras docks. Numa janela
// própria, do lado de dentro da dock. Fecha com um clique fora (hook do
// mouse do Shell) ou o app perder/ganhar foco.
Window {
    id: menu

    // A DockWindow dona do menu.
    required property var dock
    readonly property var apps: dock.apps
    readonly property var tokens: dock.t
    readonly property var text: tokens.text

    property var hwnd: 0
    property bool minimized: false
    property bool pinned: false
    property bool launcher: false
    property int pinIndex: -1
    // Bloco agrupado: a linha e as janelas dela (clicar vai para ela).
    property int row: -1
    property var groupRows: []
    // Aberto pelo clique esquerdo num bloco agrupado: só as janelas.
    property bool windowsOnly: false
    readonly property int groupRowH: 34
    // Jump List do app (recentes, tarefas), já em linhas: cabeçalho por lista
    // e até kMaxJump itens no total.
    property var jumpRows: []
    readonly property int kMaxJump: 8
    // "Mover para" aberto: as outras docks aparecem logo abaixo dele. Só as
    // que mostram apps: numa dock só de widgets a janela sumiria.
    property bool moveOpen: false
    readonly property var otherDocks: Docks.list.filter(d => d.id !== menu.dock.dockId
                                                         && (d.apps !== false || d.id === Docks.windowsDock))

    transientParent: dock
    screen: dock.screen
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    visible: false
    onVisibleChanged: {
        Shell.watchPressOutside(menu, visible)
        if (!visible)
            moveOpen = false
    }
    Component.onDestruction: Shell.watchPressOutside(menu, false)

    Connections {
        target: Qt.application
        function onStateChanged() { menu.visible = false }
    }
    Connections {
        target: Shell
        enabled: menu.visible
        function onPressedOutside() { menu.visible = false }
    }

    width: jumpRows.length > 0 || groupRows.length > 0 ? 280 : 220
    // Altura pelas linhas, já na hora de abrir (a Column só arruma no quadro
    // seguinte): cabeçalho 22, item 26, divisória 1, ação 30.
    height: {
        let h = 8
        if (groupRows.length > 0)
            h += groupRows.length * groupRowH + (windowsOnly ? 0 : 1)
        for (let i = 0; i < jumpRows.length; ++i)
            h += jumpRows[i].header ? 22 : 26
        if (jumpRows.length > 0)
            h += 1
        h += actions.length * 30
        if (moveOpen)
            h += otherDocks.length * 30
        return h
    }
    // A altura muda com "Mover para": continua encostado na dock.
    onHeightChanged: if (visible) place()

    Timer {
        id: activateLater
        property var hwnd: 0
        interval: 50
        onTriggered: menu.apps.activate(hwnd)
    }

    // × (ou clique do meio) numa janela do bloco: fecha só ela. A linha sai
    // no giro seguinte (o delegate que chamou não pode sumir no meio do
    // próprio handler); sem nenhuma, o menu fecha.
    function closeWindow(hwnd) {
        menu.apps.close(hwnd)
        Qt.callLater(() => {
            const rest = groupRows.filter(w => Number(w.hwnd) !== Number(hwnd))
            if (rest.length === 0)
                visible = false
            else
                groupRows = rest
        })
    }

    // Ponto do bloco (centro, px lógicos da tela) de onde o menu sai.
    property point anchorAt
    function openFor(tile, windowsOnly) {
        menu.windowsOnly = windowsOnly === true
        menu.moveOpen = false
        menu.hwnd = tile.hwnd
        menu.minimized = tile.minimized
        menu.pinned = tile.pinned
        menu.launcher = tile.launcher
        menu.pinIndex = tile.pinIndex
        menu.row = tile.index
        menu.groupRows = tile.windows > 1 ? apps.groupWindows(tile.index) : []
        const target = tile.launcher ? apps.pinBubbleTarget(tile.pinIndex) : apps.bubbleTarget(tile.hwnd)
        menu.inBubble = target.target ? Pins.has(target.target) : false
        const rows = []
        let shown = 0, last = ""
        const items = menu.windowsOnly ? []
                    : tile.launcher ? apps.pinJumpList(tile.pinIndex) : apps.jumpList(tile.hwnd)
        for (let i = 0; i < items.length && shown < kMaxJump; ++i) {
            if (items[i].category !== last) {
                last = items[i].category
                rows.push({ header: true, label: last })
            }
            rows.push({ header: false, label: items[i].title, index: i })
            ++shown
        }
        menu.jumpRows = rows
        menu.anchorAt = tile.mapToGlobal(tile.width / 2, tile.height / 2)
        place()
        menu.show()
        menu.raise()
    }

    // Do lado de dentro da dock (acima dela embaixo, à direita dela na
    // esquerda...), centrado no bloco e sem passar das bordas da tela.
    function place() {
        const s = dock.targetScreen
        if (!s)
            return
        const m = 8, gap = 6
        const left = s.virtualX + m, top = s.virtualY + m
        const right = s.virtualX + s.width - m, bottom = s.virtualY + s.height - m
        const b = dock.bodyGlobal
        let x = anchorAt.x - width / 2, y = anchorAt.y - height / 2
        switch (dock.edge) {
        case "bottom": y = b.y - gap - height; break
        case "top": y = b.y + b.height + gap; break
        case "left": x = b.x + b.width + gap; break
        case "right": x = b.x - gap - width; break
        }
        menu.x = Math.round(Math.max(left, Math.min(x, right - width)))
        menu.y = Math.round(Math.max(top, Math.min(y, bottom - height)))
    }

    function run(what) {
        // Pedido para outra dock: abre a lista, o menu fica.
        if (what === "move") {
            moveOpen = !moveOpen
            return
        }
        visible = false
        if (what === "close")
            apps.close(hwnd)
        else if (what === "closeAll")
            apps.closeGroup(row)
        else if (what === "pin")
            apps.pin(hwnd)
        else if (what === "unpin")
            apps.unpin(pinIndex)
        else if (what === "launch")
            apps.launchPin(pinIndex)
        else if (what === "bubble") {
            const t = launcher ? apps.pinBubbleTarget(pinIndex) : apps.bubbleTarget(hwnd)
            Pins.toggleTarget(t.target || "", t.name || "")
        }
        else
            apps.action(hwnd, what)
    }
    function moveTo(dockId) {
        visible = false
        apps.moveToDock(row, dockId)
    }

    // Já está numa bolha da ilha (o menu muda para tirar).
    property bool inBubble: false
    readonly property var bubbleAction: ({ what: "bubble", label: inBubble ? qsTr("Tirar da bolha") : qsTr("Fixar na bolha"),
                                           glyph: inBubble ? "" : "" })
    // Janela aberta pode ir para outra dock (os fixados ficam na lista dela).
    readonly property var moveAction: !launcher && otherDocks.length > 0
                                      ? [{ what: "move", label: qsTr("Mover para"), glyph: "", more: true }] : []
    // Atalho de fixado fechado só abre e desafixa; janela tem as ações dela,
    // fixar/desafixar e mover para outra dock.
    readonly property var actions: windowsOnly ? [] : launcher ? [
        { what: "launch", label: qsTr("Abrir"), glyph: "" },
        { what: "unpin", label: qsTr("Desafixar"), glyph: "" },
        bubbleAction
    ] : [
        { what: "new", label: qsTr("Nova janela"), glyph: "" },
        { what: pinned ? "unpin" : "pin", label: pinned ? qsTr("Desafixar") : qsTr("Fixar na dock"),
          glyph: pinned ? "" : "" },
        bubbleAction
    ].concat(moveAction).concat([
        { what: "location", label: qsTr("Abrir local do arquivo"), glyph: "" },
        { what: "properties", label: qsTr("Propriedades"), glyph: "" },
        { what: minimized ? "restore" : "minimize", label: minimized ? qsTr("Restaurar") : qsTr("Minimizar"),
          glyph: minimized ? "" : "" },
        { what: "close", label: qsTr("Fechar janela"), glyph: "" }
    ]).concat(groupRows.length > 1 ? [{ what: "closeAll", label: qsTr("Fechar todas as janelas"), glyph: "" }] : [])

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: menu.tokens.scheme === "light" ? menu.tokens.surface : Qt.darker(menu.tokens.frame.color, 0.85)
        border.width: 1
        border.color: Qt.alpha(menu.text.primary, 0.1)
    }

    Column {
        id: menuColumn
        x: 4
        y: 4
        width: menu.width - 8

        // Agrupado: as janelas do app, pelo título (clicar vai para ela).
        Repeater {
            model: menu.groupRows
            delegate: Rectangle {
                id: groupRow
                required property var modelData
                width: menuColumn.width
                height: menu.groupRowH
                radius: 8
                color: windowArea.containsMouse ? Qt.alpha(menu.text.accent, 0.16)
                     : modelData.active ? Qt.alpha(menu.text.accent, 0.08) : "transparent"
                Image {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                    source: "image://appicon/" + parent.modelData.hwnd
                    sourceSize: Qt.size(Math.round(36 * Screen.devicePixelRatio), Math.round(36 * Screen.devicePixelRatio))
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
                    color: parent.modelData.minimized ? menu.text.secondary : menu.text.primary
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
                            menu.closeWindow(groupRow.modelData.hwnd)
                            return
                        }
                        // Troca de janela só depois que o menu sumiu (esconder
                        // a janela sem foco devolve a ativação depois do clique).
                        const hwnd = parent.modelData.hwnd
                        menu.visible = false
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
                            color: closeArea.containsMouse ? "white" : menu.text.secondary
                        }
                        MouseArea {
                            id: closeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: menu.closeWindow(groupRow.modelData.hwnd)
                        }
                    }
                }
            }
        }
        Rectangle {
            visible: menu.groupRows.length > 0 && !menu.windowsOnly
            width: menuColumn.width - 16
            x: 8
            height: 1
            color: Qt.alpha(menu.text.primary, 0.1)
        }

        // Jump List: cabeçalho da lista e itens (clicar abre).
        Repeater {
            model: menu.jumpRows
            delegate: Rectangle {
                required property var modelData
                width: menuColumn.width
                height: modelData.header ? 22 : 26
                radius: 8
                color: !modelData.header && jumpArea.containsMouse ? Qt.alpha(menu.text.accent, 0.16) : "transparent"
                Text {
                    x: parent.modelData.header ? 10 : 34
                    width: parent.width - x - 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.label
                    elide: Text.ElideMiddle
                    color: parent.modelData.header ? menu.text.secondary : menu.text.primary
                    font.pixelSize: parent.modelData.header ? 10 : 12
                    font.weight: parent.modelData.header ? Font.DemiBold : Font.Normal
                }
                MouseArea {
                    id: jumpArea
                    anchors.fill: parent
                    enabled: !parent.modelData.header
                    hoverEnabled: true
                    onClicked: {
                        const index = parent.modelData.index
                        menu.visible = false
                        menu.apps.openJump(index)
                    }
                }
            }
        }
        Rectangle {
            visible: menu.jumpRows.length > 0
            width: menuColumn.width - 16
            x: 8
            height: 1
            color: Qt.alpha(menu.text.primary, 0.1)
        }

        Repeater {
            model: menu.actions
            delegate: Column {
                id: actionRow
                required property var modelData
                width: menuColumn.width

                Rectangle {
                    width: actionRow.width
                    height: 30
                    radius: 8
                    color: itemArea.containsMouse
                           ? (actionRow.modelData.what === "close" ? Qt.alpha(menu.text.danger, 0.25) : Qt.alpha(menu.text.accent, 0.16))
                           : actionRow.modelData.more && menu.moveOpen ? Qt.alpha(menu.text.accent, 0.08) : "transparent"
                    Text {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: actionRow.modelData.glyph
                        font.family: "Segoe Fluent Icons"
                        font.pixelSize: 12
                        color: menu.text.secondary
                    }
                    Text {
                        x: 34
                        anchors.verticalCenter: parent.verticalCenter
                        text: actionRow.modelData.label
                        color: menu.text.primary
                        font.pixelSize: 12
                    }
                    // "Mover para ▸": a seta gira quando a lista abre.
                    Text {
                        visible: actionRow.modelData.more === true
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: ""
                        font.family: "Segoe Fluent Icons"
                        font.pixelSize: 10
                        color: menu.text.secondary
                        rotation: menu.moveOpen ? 90 : 0
                        Behavior on rotation { NumberAnimation { duration: 120 } }
                    }
                    MouseArea {
                        id: itemArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: menu.run(actionRow.modelData.what)
                    }
                }

                // As outras docks, pelo nome (só sob "Mover para", aberto).
                Repeater {
                    model: actionRow.modelData.more && menu.moveOpen ? menu.otherDocks : []
                    delegate: Rectangle {
                        required property var modelData
                        width: actionRow.width
                        height: 30
                        radius: 8
                        color: dockArea.containsMouse ? Qt.alpha(menu.text.accent, 0.16) : "transparent"
                        Text {
                            x: 34
                            width: parent.width - x - 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData.name
                            elide: Text.ElideRight
                            color: menu.text.primary
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: dockArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: menu.moveTo(parent.modelData.id)
                        }
                    }
                }
            }
        }
    }
}
