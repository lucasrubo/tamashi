import QtQuick
import Tamashi

// Botão redondo com um símbolo (− + ▶).
Rectangle {
    id: button
    required property string glyph
    signal pressed()
    readonly property var text: Config.tokens.text
    width: 26
    height: 26
    radius: 13
    color: stepArea.containsMouse ? Qt.alpha(text.primary, 0.12) : Qt.alpha(text.primary, 0.05)
    Text { anchors.centerIn: parent; text: button.glyph; color: button.text.primary; font.pixelSize: 14 }
    MouseArea { id: stepArea; anchors.fill: parent; hoverEnabled: true; onClicked: button.pressed() }
}
