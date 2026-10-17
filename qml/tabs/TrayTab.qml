import QtQuick
import Tamashi

// Aba Bandeja: ícones dos apps em segundo plano (Discord, Steam...).
// Clique e clique direito fazem o mesmo que na barra do Windows.
Item {
    id: tab

    required property var tokens
    required property real layoutWidth
    signal done()

    readonly property var text: tokens.text
    readonly property real cell: 34
    // Uma coluna fica para o botão das Configurações rápidas, no fim.
    readonly property int columns: Math.max(1, Math.floor(layoutWidth / cell) - 1)
    property string hoveredTip: ""

    implicitHeight: row.implicitHeight
    implicitWidth: row.implicitWidth

    // Menu de app aberto ou arrastando um ícone: a ilha não fecha sozinha.
    property bool dragging: false
    readonly property bool busy: Tray.menuOpen || dragging

    // Os ícones e, no fim, as Configurações rápidas do Windows num botão
    // pequeno. A dica de cada ícone (nome do app) vem no mouse.
    Row {
        id: row
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4

        Grid {
            id: grid
            columns: tab.columns

            Repeater {
                model: Tray
                delegate: Item {
                    id: slot
                    required property int index
                    required property string key
                    required property string tip
                    required property string icon
                    required property bool hidden
                    // O Grid pula itens invisíveis: escondidos pelo app somem.
                    visible: !hidden
                    width: tab.cell
                    height: tab.cell

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: 12
                        color: area.moving ? Qt.alpha(tab.text.accent, 0.22)
                             : area.containsMouse ? Qt.alpha(tab.text.primary, 0.09) : "transparent"
                        border.width: area.moving ? 1 : 0
                        border.color: Qt.alpha(tab.text.accent, 0.6)
                    }
                    IconTip { text: slot.tip; hovered: area.containsMouse && !area.moving; tokens: tab.tokens }
                    Image {
                        anchors.centerIn: parent
                        width: 18
                        height: 18
                        source: slot.icon
                        smooth: true
                        mipmap: true
                    }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        // Arrastar com o botão esquerdo reorganiza; o ícone troca de
                        // lugar com o que estiver sob o cursor.
                        property point pressAt
                        property bool moving: false
                        // Passando de um ícone ao vizinho, o "entrou" do novo chega antes do
                        // "saiu" do antigo: só limpa se a dica ainda for a deste.
                        onContainsMouseChanged: {
                            if (containsMouse)
                                tab.hoveredTip = slot.tip
                            else if (tab.hoveredTip === slot.tip)
                                tab.hoveredTip = ""
                        }
                        onPressed: mouse => {
                            pressAt = Qt.point(mouse.x, mouse.y)
                            moving = false
                        }
                        onPositionChanged: mouse => {
                            if (!(pressedButtons & Qt.LeftButton)) {
                                tab.hoveredTip = slot.tip
                                return
                            }
                            if (!moving && Math.abs(mouse.x - pressAt.x) + Math.abs(mouse.y - pressAt.y) < 8)
                                return
                            moving = true
                            tab.dragging = true
                            const p = mapToItem(grid, mouse.x, mouse.y)
                            const target = grid.childAt(p.x, p.y)
                            if (target && target !== slot && target.index !== undefined)
                                Tray.move(slot.index, target.index)
                        }
                        onReleased: {
                            if (moving) {
                                Tray.saveOrder()
                                tab.dragging = false
                            }
                        }
                        onCanceled: tab.dragging = false
                        onClicked: mouse => {
                            if (moving)
                                return
                            if (mouse.button === Qt.RightButton) {
                                // O menu do app abre no cursor, por cima da ilha.
                                Tray.click(slot.key, "right")
                            } else {
                                Tray.click(slot.key, "left")
                                tab.done()
                            }
                        }
                        onDoubleClicked: {
                            Tray.click(slot.key, "double")
                            tab.done()
                        }
                    }
                }
            }
        }

        Rectangle {
            id: actions
            width: tab.cell
            height: tab.cell
            radius: 12
            color: actionArea.containsMouse ? Qt.alpha(tab.text.primary, 0.09) : "transparent"
            Text {
                anchors.centerIn: parent
                text: "\uE9E9"
                font.family: "Segoe Fluent Icons"
                font.pixelSize: 14
                color: actionArea.containsMouse ? tab.text.accent : tab.text.secondary
            }
            MouseArea {
                id: actionArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    tab.done()
                    Tray.openQuickSettings()
                }
            }
            IconTip { text: "Configurações rápidas do Windows"; hovered: actionArea.containsMouse; tokens: tab.tokens }
        }
    }
}
