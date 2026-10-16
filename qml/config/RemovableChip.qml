import QtQuick
import Tamashi

// Chip com um × (Config > Bolhas): clicar tira. Com canMove, uma seta à
// esquerda traz o item para perto da ilha.
Rectangle {
    id: chip
    required property string label
    property bool canMove: false
    signal removed()
    signal movedUp()
    readonly property var text: Config.tokens.text
    width: chipText.width + 32 + (canMove ? 18 : 0)
    height: 26
    radius: 13
    color: chipArea.containsMouse || moveArea.containsMouse ? Qt.alpha(text.primary, 0.1) : Qt.alpha(text.primary, 0.05)
    Text {
        // Por cima da área do chip (que tira o item).
        z: 2
        visible: chip.canMove
        x: 9
        anchors.verticalCenter: parent.verticalCenter
        text: ""
        font.family: "Segoe Fluent Icons"
        font.pixelSize: 9
        color: moveArea.containsMouse ? chip.text.accent : chip.text.secondary
        MouseArea {
            id: moveArea
            anchors.fill: parent
            anchors.margins: -5
            enabled: chip.canMove
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.movedUp()
        }
    }
    Text {
        id: chipText
        x: chip.canMove ? 27 : 10
        anchors.verticalCenter: parent.verticalCenter
        text: chip.label
        width: Math.min(implicitWidth, 160)
        elide: Text.ElideMiddle
        color: chip.text.primary
        font.pixelSize: 12
    }
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        text: ""
        font.family: "Segoe Fluent Icons"
        font.pixelSize: 9
        color: chipArea.containsMouse ? chip.text.accent : chip.text.secondary
    }
    MouseArea {
        id: chipArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: chip.removed()
    }
}
