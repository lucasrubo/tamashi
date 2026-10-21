import QtQuick
import Tamashi

// Áreas de trabalho do Windows: cada uma é uma mini tela com os ícones dos
// apps abertos nela, e o nome embaixo; a atual com a borda de destaque.
// Clicar troca; a mini tela com + cria uma nova (e vai para ela).
Item {
    id: tab

    required property var tokens
    required property real layoutWidth
    signal done()

    readonly property var text: tokens.text
    readonly property string iconFont: "Segoe Fluent Icons"

    readonly property real screenW: 128
    readonly property real screenH: 72
    readonly property real cardH: screenH + 6 + 16

    implicitWidth: Math.min(layoutWidth, Math.max(220, (Desktops.count + 1) * (screenW + flow.spacing) - flow.spacing))
    implicitHeight: title.height + 8 + flow.height

    Text {
        id: title
        width: parent.width
        height: 18
        horizontalAlignment: Text.AlignHCenter
        text: qsTr("Áreas de trabalho")
        color: tab.text.secondary
        font.pixelSize: 11
    }

    Flow {
        id: flow
        y: title.height + 8
        // Quantas cabem por linha, para o bloco ficar no meio.
        readonly property int perRow: Math.max(1, Math.floor((tab.width + spacing) / (tab.screenW + spacing)))
        width: Math.min(Desktops.count + 1, perRow) * (tab.screenW + spacing) - spacing
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 10

        Repeater {
            model: Desktops.list
            delegate: Item {
                id: card
                required property var modelData
                required property int index
                readonly property bool current: index === Desktops.current
                // Até seis lugares em duas fileiras de três: com mais apps,
                // cinco ícones e o "+N" no sexto (numa terceira fileira ele
                // saía da mini tela).
                readonly property int apps: modelData.apps || 0
                readonly property var allIcons: modelData.icons || []
                readonly property var icons: apps > 6 ? allIcons.slice(0, 5) : allIcons.slice(0, 6)
                readonly property int extra: apps - icons.length
                width: tab.screenW
                height: tab.cardH

                // A mini tela.
                Rectangle {
                    id: screen
                    width: parent.width
                    height: tab.screenH
                    radius: 10
                    color: Qt.alpha(tab.text.primary, cardArea.containsMouse && !card.current ? 0.09 : 0.05)
                    border.width: card.current ? 2 : 1
                    border.color: card.current ? tab.text.accent : Qt.alpha(tab.text.primary, cardArea.containsMouse ? 0.25 : 0.1)
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Grid {
                        anchors.centerIn: parent
                        columns: Math.min(3, Math.max(1, card.icons.length + (card.extra > 0 ? 1 : 0)))
                        spacing: 8
                        Repeater {
                            model: card.icons
                            delegate: Image {
                                required property string modelData
                                width: 20
                                height: 20
                                sourceSize: Qt.size(40, 40)
                                source: modelData
                                asynchronous: true
                                smooth: true
                                mipmap: true
                            }
                        }
                        Text {
                            visible: card.extra > 0
                            width: 20
                            height: 20
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "+" + card.extra
                            color: tab.text.secondary
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: card.icons.length === 0
                        text: qsTr("Vazia")
                        color: Qt.alpha(tab.text.secondary, 0.7)
                        font.pixelSize: 11
                    }
                }
                Text {
                    anchors.top: screen.bottom
                    anchors.topMargin: 6
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: card.modelData.name
                    elide: Text.ElideRight
                    color: card.current ? tab.text.primary : tab.text.secondary
                    font.pixelSize: 12
                    font.weight: card.current ? Font.DemiBold : Font.Normal
                }
                MouseArea {
                    id: cardArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: card.current ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: {
                        if (card.current)
                            return
                        tab.done()
                        Desktops.switchTo(card.index)
                    }
                }
                // Fechar a área (os apps dela vão para a vizinha, como no
                // Windows). Só com mais de uma.
                Rectangle {
                    id: closeButton
                    visible: Desktops.count > 1 && (cardArea.containsMouse || closeArea.containsMouse)
                    anchors.top: screen.top
                    anchors.right: screen.right
                    anchors.margins: 4
                    width: 18
                    height: 18
                    radius: 9
                    color: closeArea.containsMouse ? Qt.alpha(tab.text.primary, 0.2) : Qt.alpha(tab.text.primary, 0.1)
                    Text {
                        anchors.centerIn: parent
                        text: ""
                        font.family: tab.iconFont
                        font.pixelSize: 8
                        color: tab.text.primary
                    }
                    MouseArea {
                        id: closeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Desktops.remove(card.index)
                    }
                }
            }
        }

        // Nova área: uma mini tela vazia com o +.
        Item {
            width: tab.screenW
            height: tab.cardH
            Rectangle {
                id: addScreen
                width: parent.width
                height: tab.screenH
                radius: 10
                color: addArea.containsMouse ? Qt.alpha(tab.text.accent, 0.12) : "transparent"
                border.width: 1
                border.color: addArea.containsMouse ? Qt.alpha(tab.text.accent, 0.5) : Qt.alpha(tab.text.primary, 0.12)
                Text {
                    anchors.centerIn: parent
                    text: ""
                    font.family: tab.iconFont
                    font.pixelSize: 16
                    color: addArea.containsMouse ? tab.text.accent : tab.text.secondary
                }
            }
            Text {
                anchors.top: addScreen.bottom
                anchors.topMargin: 6
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("Nova")
                color: tab.text.secondary
                font.pixelSize: 12
            }
            MouseArea {
                id: addArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    tab.done()
                    Desktops.add()
                }
            }
        }
    }
}
