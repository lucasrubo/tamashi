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
    readonly property real cell: 44
    readonly property int columns: Math.max(1, Math.floor(layoutWidth / cell))
    property string hoveredTip: ""

    implicitHeight: column.implicitHeight

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(tab.layoutWidth, Math.max(grid.width, actions.width))
        spacing: 10

        Grid {
            id: grid
            anchors.horizontalCenter: parent.horizontalCenter
            columns: tab.columns

            Repeater {
                model: Tray
                delegate: Item {
                    id: slot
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
                        color: area.containsMouse ? Qt.alpha(tab.text.primary, 0.09) : "transparent"
                    }
                    Image {
                        anchors.centerIn: parent
                        width: 22
                        height: 22
                        source: slot.icon
                        smooth: true
                        mipmap: true
                    }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onContainsMouseChanged: tab.hoveredTip = containsMouse ? slot.tip : ""
                        onClicked: mouse => {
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

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: tab.hoveredTip !== "" ? tab.hoveredTip
                : Tray.count === 0 ? "Nenhum app na bandeja" : "Clique abre, clique direito mostra o menu"
            color: tab.text.secondary
            font.pixelSize: 12
            elide: Text.ElideRight
        }

        Row {
            id: actions
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8

            Repeater {
                model: [{ label: "Notificações", action: "notifications" },
                        { label: "Configurações rápidas", action: "quick" }]
                delegate: Rectangle {
                    required property var modelData
                    width: actionLabel.implicitWidth + 28
                    height: 30
                    radius: 15
                    color: actionArea.containsMouse ? Qt.alpha(tab.text.accent, 0.18) : Qt.alpha(tab.text.primary, 0.05)
                    border.width: 1
                    border.color: Qt.alpha(tab.text.primary, 0.08)
                    Text {
                        id: actionLabel
                        anchors.centerIn: parent
                        text: parent.modelData.label
                        color: tab.text.primary
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: actionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            tab.done()
                            if (parent.modelData.action === "notifications")
                                Tray.openNotifications()
                            else
                                Tray.openQuickSettings()
                        }
                    }
                }
            }
        }
    }
}
