import QtQuick
import Tamashi

// Liga/desliga da Config.
Rectangle {
    id: toggle
    required property bool checked
    signal toggled(bool value)
    readonly property var text: Config.tokens.text
    width: 40
    height: 22
    radius: 11
    color: checked ? Qt.alpha(text.accent, 0.55) : Qt.alpha(text.primary, 0.12)
    Behavior on color { ColorAnimation { duration: 120 } }
    Rectangle {
        width: 16
        height: 16
        radius: 8
        y: 3
        x: toggle.checked ? toggle.width - width - 3 : 3
        color: toggle.text.primary
        Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: toggle.toggled(!toggle.checked)
    }
}
