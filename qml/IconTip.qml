import QtQuick

// Dica com o nome de um botão só de ícone: aparece depois de um tempo com o
// mouse em cima, centrada abaixo do botão (ou acima, com `above`). Vai como
// filho do botão; quem decide quando mostrar é `hovered`.
Rectangle {
    id: tip

    required property string text
    required property bool hovered
    property bool above: false
    property var tokens

    property bool shown: false
    Timer {
        interval: 450
        running: tip.hovered && tip.text !== ""
        onTriggered: tip.shown = true
    }
    onHoveredChanged: if (!hovered) shown = false

    z: 100
    anchors.horizontalCenter: parent.horizontalCenter
    y: above ? -height - 6 : parent.height + 6
    width: label.width + 16
    height: label.implicitHeight + 8
    radius: height / 2
    color: tokens ? Qt.lighter(tokens.frame.color, 1.9) : "#24242c"
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.08)
    opacity: shown ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    Text {
        id: label
        anchors.centerIn: parent
        // Títulos de janela compridos: corta com reticências.
        width: Math.min(implicitWidth, 260)
        elide: Text.ElideRight
        text: tip.text
        color: tip.tokens ? tip.tokens.text.primary : "#ececf1"
        font.pixelSize: 11
    }
}
