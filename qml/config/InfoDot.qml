import QtQuick
import Tamashi

// Um "?" redondo: a explicação aparece no hover (IconTip em várias linhas).
// As notas das seções e o motivo de uma opção apagada usam.
Rectangle {
    id: dot
    required property string tip
    required property var tokens
    width: 18
    height: 18
    radius: 9
    color: area.containsMouse ? Qt.alpha(tokens.text.primary, 0.14) : Qt.alpha(tokens.text.primary, 0.06)
    border.width: 1
    border.color: Qt.alpha(tokens.text.primary, area.containsMouse ? 0.3 : 0.16)
    Behavior on color { ColorAnimation { duration: 120 } }
    Text {
        anchors.centerIn: parent
        text: "?"
        color: area.containsMouse ? dot.tokens.text.primary : dot.tokens.text.secondary
        font.pixelSize: 11
        font.weight: Font.DemiBold
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.WhatsThisCursor
    }
    IconTip {
        text: dot.tip
        hovered: area.containsMouse
        tokens: dot.tokens
        wrap: true
        delay: 150
    }
}
