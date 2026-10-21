import QtQuick
import Tamashi

// Claude rodando (ou esperando você, ou com tarefa em segundo plano): o
// asterisco numa bolha ao lado da ilha. Esperando: ponto amarelo com anel
// laranja pulsando. Mais de uma sessão: a contagem no canto.
IslandBubble {
    id: bubble
    z: 1
    maskPad: 6

    // Sessões ativas (não escondidas): working/waiting ou com background.
    property int count: 0
    property bool waiting: false
    property color tint: "#d97757"
    property string glyph: "asterisk"

    Rectangle {
        id: ring
        anchors.centerIn: parent
        width: parent.width + 4
        height: width
        radius: width / 2
        color: Qt.alpha(bubble.tint, 0.16 * opacity)
        border.color: bubble.tint
        border.width: 1.5
        visible: bubble.waiting
        opacity: 0.3
        SequentialAnimation on opacity {
            running: bubble.shown && bubble.waiting && !Shell.fullscreenApp
            loops: Animation.Infinite
            NumberAnimation { to: 0.9; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.3; duration: 900; easing.type: Easing.InOutSine }
        }
    }
    ClaudeGlyph {
        anchors.centerIn: parent
        size: 13
        status: bubble.waiting ? "waiting" : "working"
        tint: bubble.tint
        glyph: bubble.glyph
        spin: false
        active: bubble.visible && !Shell.fullscreenApp
    }
    Rectangle {
        visible: bubble.count > 1
        x: parent.width - width / 2 - 3
        y: -3
        width: Math.max(height, countText.implicitWidth + 6)
        height: 13
        radius: height / 2
        color: bubble.tint
        Text {
            id: countText
            anchors.centerIn: parent
            text: bubble.count > 9 ? "9+" : bubble.count
            color: "white"
            font.pixelSize: 8
            font.weight: Font.Bold
        }
    }
}
