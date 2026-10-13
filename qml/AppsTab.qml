import QtQuick
import Tamashi

// Aba Apps: janelas abertas. Clique foca (ou minimiza a que já está em foco),
// botão do meio ou o × fecha.
Item {
    id: tab

    required property var tokens
    // Largura final da ilha aberta: as colunas não mudam durante a mola.
    required property real layoutWidth
    signal activated()

    readonly property var text: tokens.text
    readonly property int columns: Math.max(1, Math.floor(layoutWidth / 96))
    readonly property int rows: Math.max(1, Math.min(3, Math.ceil(grid.count / columns)))
    implicitHeight: rows * grid.cellHeight

    GridView {
        id: grid
        // Só a largura dos itens, centralizada: poucos apps ficam no meio.
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Math.max(1, Math.min(count, tab.columns)) * cellWidth
        clip: true
        model: Windows
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: 96
        cellHeight: 84

        delegate: Item {
            id: tile
            required property var hwnd
            required property string title
            required property string app
            required property string icon
            required property bool active
            required property bool minimized

            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: 14
                color: tile.active ? Qt.alpha(tab.text.accent, 0.16)
                                   : (area.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : "transparent")
                border.width: tile.active ? 1 : 0
                border.color: Qt.alpha(tab.text.accent, 0.45)
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            Image {
                id: iconImage
                anchors.horizontalCenter: parent.horizontalCenter
                y: 12
                width: 28
                height: 28
                source: tile.icon
                sourceSize: Qt.size(64, 64)
                asynchronous: true
                smooth: true
                mipmap: true
                opacity: tile.minimized ? 0.5 : 1
            }

            Text {
                anchors.top: iconImage.bottom
                anchors.topMargin: 6
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 14
                horizontalAlignment: Text.AlignHCenter
                text: tile.title
                color: tile.minimized ? tab.text.secondary : tab.text.primary
                font.pixelSize: 11
                wrapMode: Text.Wrap
                maximumLineCount: 2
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
                anchors.top: parent.top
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
