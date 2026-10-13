import QtQuick
import Tamashi

// Aba Apps: janelas abertas. Clique foca (ou minimiza a que já está em foco),
// botão do meio ou o × fecha. Aberta pelo Win+Tab, navega pelo teclado:
// setas/Tab movem, Enter abre, Delete fecha a janela, Esc fecha a ilha.
FocusScope {
    id: tab

    required property var tokens
    // Largura final da ilha aberta: as colunas não mudam durante a mola.
    required property real layoutWidth
    // Nas laterais: lista de cima para baixo, ícone e título lado a lado.
    property bool vertical: false
    signal activated()
    signal done()

    readonly property var text: tokens.text
    readonly property int columns: vertical ? 1 : Math.max(1, Math.floor(layoutWidth / 96))
    readonly property int maxRows: vertical ? 9 : 3
    readonly property int rows: Math.max(1, Math.min(maxRows, Math.ceil(grid.count / columns)))
    implicitHeight: rows * grid.cellHeight

    // -1 = sem seleção de teclado (uso só com o mouse).
    property int selected: -1

    // Win+Tab: começa na janela seguinte à que está em foco.
    function focusInput() {
        let current = -1
        for (let i = 0; i < grid.count; ++i) {
            const item = grid.itemAtIndex(i)
            if (item && item.active) { current = i; break }
        }
        selected = grid.count === 0 ? -1 : (current + 1) % grid.count
        forceActiveFocus()
    }
    function move(delta) {
        if (grid.count === 0)
            return
        selected = ((selected < 0 ? 0 : selected) + delta + grid.count) % grid.count
        grid.positionViewAtIndex(selected, GridView.Contain)
    }
    function open(i) {
        const item = grid.itemAtIndex(i)
        if (!item)
            return
        Windows.activate(item.hwnd)
        tab.activated()
    }

    onActiveFocusChanged: if (!activeFocus) selected = -1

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
        case Qt.Key_Escape: tab.done(); break
        default: return
        }
        event.accepted = true
    }

    GridView {
        id: grid
        // Só a largura dos itens, centralizada: poucos apps ficam no meio.
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: tab.vertical ? tab.layoutWidth : Math.max(1, Math.min(count, tab.columns)) * cellWidth
        clip: true
        model: Windows
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: tab.vertical ? tab.layoutWidth : 96
        cellHeight: tab.vertical ? 44 : 84

        delegate: Item {
            id: tile
            required property int index
            required property var hwnd
            required property string title
            required property string app
            required property string icon
            required property bool active
            required property bool minimized
            readonly property bool picked: index === tab.selected

            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: tab.vertical ? 2 : 4
                radius: tab.vertical ? 12 : 14
                color: tile.picked ? Qt.alpha(tab.text.accent, 0.28)
                     : tile.active ? Qt.alpha(tab.text.accent, 0.16)
                     : (area.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : "transparent")
                border.width: tile.active || tile.picked ? 1 : 0
                border.color: Qt.alpha(tab.text.accent, tile.picked ? 0.8 : 0.45)
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            Image {
                id: iconImage
                x: tab.vertical ? 12 : (parent.width - width) / 2
                y: tab.vertical ? (parent.height - height) / 2 : 12
                width: tab.vertical ? 24 : 28
                height: width
                source: tile.icon
                sourceSize: Qt.size(64, 64)
                asynchronous: true
                smooth: true
                mipmap: true
                opacity: tile.minimized ? 0.5 : 1
            }

            Text {
                x: tab.vertical ? iconImage.x + iconImage.width + 10 : 7
                y: tab.vertical ? (parent.height - height) / 2 : iconImage.y + iconImage.height + 6
                width: tab.vertical ? parent.width - x - 34 : parent.width - 14
                horizontalAlignment: tab.vertical ? Text.AlignLeft : Text.AlignHCenter
                text: tile.title
                color: tile.minimized ? tab.text.secondary : tab.text.primary
                font.pixelSize: tab.vertical ? 12 : 11
                wrapMode: tab.vertical ? Text.NoWrap : Text.Wrap
                maximumLineCount: tab.vertical ? 1 : 2
                elide: Text.ElideRight
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: mouse => {
                    if (mouse.button === Qt.MiddleButton) {
                        Windows.close(tile.hwnd)
                    } else {
                        Windows.activate(tile.hwnd)
                        tab.activated()
                    }
                }
            }

            // Fechar: aparece no hover, por cima da área do bloco.
            Rectangle {
                anchors.top: tab.vertical ? undefined : parent.top
                anchors.verticalCenter: tab.vertical ? parent.verticalCenter : undefined
                anchors.right: parent.right
                anchors.margins: 7
                width: 18
                height: 18
                radius: 9
                visible: area.containsMouse || closeArea.containsMouse
                color: closeArea.containsMouse ? Qt.alpha("#ff6b6b", 0.85) : Qt.alpha(tab.text.primary, 0.12)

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

    Text {
        anchors.centerIn: parent
        visible: grid.count === 0
        text: "Nenhuma janela aberta"
        color: tab.text.secondary
        font.pixelSize: 14
    }
}
