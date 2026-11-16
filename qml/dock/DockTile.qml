pragma ComponentBehavior: Bound

import QtQuick
import Tamashi

// Bloco de um app na dock: o ícone, pontos do lado da borda (uma janela
// aberta = um ponto, até 3), realce quando está em foco e pulso vermelho
// quando pede atenção. Clique abre/foca, meio fecha, direito abre o menu.
// Arrastar reordena ao vivo (como na aba Apps).
Item {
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
    required property bool flashing
    required property int pinIndex
    // Agrupado por programa: quantas janelas o bloco junta.
    required property int windows

    // A DockWindow: modelo, cores, borda, arraste e menu.
    required property var dock

    readonly property var apps: dock.apps
    readonly property bool dragged: dock.dragItem === tile
    readonly property bool hovered: area.containsMouse
    // Selecionado no Alt+Tab/Win+Tab das docks: aro, um pouco maior e a dica.
    readonly property bool picked: !launcher && !!dock.taskHwnd && Number(hwnd) === Number(dock.taskHwnd)
    // Pontos: um por janela aberta (fixado parado não tem nenhum).
    readonly property int dots: launcher ? 0 : Math.max(1, Math.min(3, windows))

    width: dock.vertical ? dock.depth : dock.cell
    height: dock.vertical ? dock.cell : dock.depth

    // Escala por transform (as transições da lista animam o `scale`).
    transform: Scale {
        origin.x: tile.width / 2
        origin.y: tile.height / 2
        xScale: tile.picked ? 1.08 : 1
        yScale: xScale
        Behavior on xScale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }

    // Bolha do bloco (como na Pesquisa e nos widgets da dock): sempre de
    // leve, realçada no foco, no mouse e no arraste.
    readonly property real disc: dock.iconSize + 4
    Rectangle {
        anchors.centerIn: parent
        width: tile.disc
        height: width
        radius: width / 2
        color: tile.active ? Qt.alpha(tile.dock.accent, 0.22)
             : area.containsMouse ? Qt.alpha(tile.dock.fg, 0.14) : Qt.alpha(tile.dock.fg, 0.06)
        border.width: tile.dragged ? 1 : 0
        border.color: Qt.alpha(tile.dock.accent, 0.8)
        Behavior on color { ColorAnimation { duration: 120 } }
    }
    // Aro da seleção do Alt+Tab/Win+Tab.
    Rectangle {
        anchors.centerIn: parent
        width: tile.disc
        height: width
        radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: tile.dock.accent
        opacity: tile.picked ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 140 } }
    }
    // Pedindo atenção: pisca em vermelho até ganhar o foco.
    Rectangle {
        anchors.centerIn: parent
        width: tile.disc
        height: width
        radius: width / 2
        visible: tile.flashing
        color: Qt.alpha(tile.dock.danger, 0.25)
        border.width: 1
        border.color: Qt.alpha(tile.dock.danger, 0.85)
        SequentialAnimation on opacity {
            running: tile.flashing
            loops: Animation.Infinite
            NumberAnimation { from: 1; to: 0.25; duration: 650; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.25; to: 1; duration: 650; easing.type: Easing.InOutSine }
        }
    }

    // Menor que a bolha, com folga em volta, como na Pesquisa.
    AppIcon {
        anchors.centerIn: parent
        width: Math.round(tile.dock.iconSize * 0.66)
        height: width
        icon: tile.icon
        // Fonte grande (o dobro dos px físicos, no mínimo 96) e uma redução só,
        // com mipmap: ícone pequeno esticado sai borrado.
        readonly property int px: Math.max(96, Math.round(tile.dock.iconSize * Screen.devicePixelRatio * 2))
        sourceSize: Qt.size(px, px)
        asynchronous: true
        smooth: true
        mipmap: true
        // Arrastado: o bloco anda junto com o cursor (moveRow ao vivo).
        opacity: tile.dragged ? 0.8 : tile.minimized ? 0.7 : 1
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    // Pontos das janelas, entre o ícone e a borda da tela.
    Grid {
        readonly property real gap: (tile.dock.depth - tile.dock.iconSize) / 4
        rows: tile.dock.vertical ? tile.dots : 1
        columns: tile.dock.vertical ? 1 : tile.dots
        spacing: 3
        x: tile.dock.edge === "left" ? gap - width / 2
         : tile.dock.edge === "right" ? tile.width - gap - width / 2
         : (tile.width - width) / 2
        y: tile.dock.edge === "top" ? gap - height / 2
         : tile.dock.edge === "bottom" ? tile.height - gap - height / 2
         : (tile.height - height) / 2
        Repeater {
            model: tile.dots
            delegate: Rectangle {
                width: 4
                height: 4
                radius: 2
                color: tile.active ? tile.dock.accent : Qt.alpha(tile.dock.fg, 0.6)
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        property point pressAt
        onPressed: mouse => {
            pressAt = Qt.point(mouse.x, mouse.y)
            tile.dock.justDragged = false
        }
        onPositionChanged: mouse => {
            if (!(pressedButtons & Qt.LeftButton))
                return
            if (tile.dock.dragItem === null) {
                if (Math.abs(mouse.x - pressAt.x) + Math.abs(mouse.y - pressAt.y) < 10)
                    return
                tile.dock.dragItem = tile
            }
            // A casa sob o cursor pela geometria (não pelo bloco que está lá,
            // que pode estar no meio da animação): sem vaivém. Fixados só
            // entre fixados, janelas só entre janelas.
            const p = mapToItem(tile.dock.listItem.contentItem, mouse.x, mouse.y)
            const slot = tile.dock.slotAt(p.x, p.y)
            const other = slot >= 0 ? tile.dock.listItem.itemAtIndex(slot) : null
            if (other && slot !== tile.index && other.pinned === tile.pinned)
                tile.apps.moveRow(tile.index, slot)
        }
        onReleased: {
            if (tile.dock.dragItem === tile) {
                tile.apps.commitOrder()
                tile.dock.dragItem = null
                tile.dock.justDragged = true
            }
        }
        onCanceled: tile.dock.dragItem = null
        // Nada depois das chamadas ao modelo: elas podem refazer as linhas
        // (e apagar este bloco) na hora.
        onClicked: mouse => {
            if (tile.dock.justDragged) {
                tile.dock.justDragged = false
                return
            }
            if (mouse.button === Qt.RightButton) {
                tile.dock.openMenu(tile, false)
            } else if (mouse.button === Qt.MiddleButton) {
                if (!tile.launcher)
                    tile.apps.close(tile.hwnd)
            } else if (tile.launcher) {
                tile.apps.launchPin(tile.pinIndex)
            } else if (tile.windows > 1) {
                // Várias janelas do app: a lista delas, junto do bloco.
                tile.dock.openMenu(tile, true)
            } else {
                tile.apps.activateRow(tile.index)
            }
        }
    }

    // Arquivo arrastado de fora (Explorer) e segurado em cima do bloco: traz a
    // janela pra frente, como a barra do Windows, pra soltar nela.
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
            onTriggered: tile.apps.activateRow(tile.index)
        }
    }

    // Nome do app (o título da janela) com o mouse em cima.
    IconTip {
        text: tile.title
        hovered: tile.picked || (area.containsMouse && tile.dock.dragItem === null && !tile.dock.menuOpen)
        delay: tile.picked ? 80 : 450
        above: tile.dock.edge === "bottom"
        tokens: tile.dock.t
    }
}
