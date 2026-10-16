import QtQuick
import Tamashi

// Botão em pílula da Config: rótulo, destaque quando ligado (on) ou como
// ação principal (accent).
Rectangle {
    id: pill
    required property string label
    property bool on: false
    property bool accent: false
    signal clicked()
    readonly property var text: Config.tokens.text
    readonly property bool hovered: area.containsMouse
    width: pillLabel.implicitWidth + 24
    height: 28
    radius: height / 2
    opacity: enabled ? 1 : 0.5
    color: accent ? Qt.alpha(text.accent, hovered && enabled ? 0.3 : 0.18)
         : on ? Qt.alpha(text.accent, 0.18)
         : hovered ? Qt.alpha(text.primary, 0.07) : Qt.alpha(text.primary, 0.03)
    Text {
        id: pillLabel
        anchors.centerIn: parent
        text: pill.label
        color: pill.on || pill.accent ? pill.text.accent : pill.text.secondary
        font.pixelSize: 12
        font.weight: pill.on ? Font.DemiBold : Font.Normal
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: pill.clicked()
    }
}
