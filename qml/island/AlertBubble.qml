import QtQuick
import Tamashi

// Notificação não vista (ou app pedindo atenção): a Tama vermelha numa
// bolha ao lado da ilha, com um anel pulsando e a contagem. burst(): chegou
// uma agora.
IslandBubble {
    id: bubble
    // Por cima da vizinha: a contagem não some atrás dela.
    z: 2
    maskPad: 8

    function burst() {
        burstRing.restart()
        tama.flare()
    }

    Rectangle {
        id: ring
        anchors.centerIn: parent
        width: parent.width + 4
        height: width
        radius: width / 2
        color: Qt.alpha("#ff4730", 0.18 * opacity)
        border.color: "#ff4730"
        border.width: 1.5
        opacity: 0.3
        SequentialAnimation on opacity {
            running: bubble.shown
            loops: Animation.Infinite
            NumberAnimation { to: 0.9; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.3; duration: 900; easing.type: Easing.InOutSine }
        }
    }
    // Chegou agora: um anel abre para fora e some.
    Rectangle {
        id: burstShape
        anchors.centerIn: parent
        width: parent.width
        height: width
        radius: width / 2
        color: "transparent"
        border.color: "#ff4730"
        border.width: 2
        opacity: 0
        ParallelAnimation {
            id: burstRing
            NumberAnimation { target: burstShape; property: "scale"; from: 1; to: 1.5; duration: 700; easing.type: Easing.OutCubic }
            NumberAnimation { target: burstShape; property: "opacity"; from: 1; to: 0; duration: 700; easing.type: Easing.OutQuad }
        }
    }
    SoulItem {
        id: tama
        anchors.centerIn: parent
        height: 20
        width: height * 5.6 / 11
        state: "alert"
        quality: "tiny"
        running: bubble.visible && !Shell.fullscreenApp
    }
    Rectangle {
        visible: Notifications.unread > 0
        x: parent.width - width / 2 - 3
        y: -3
        width: Math.max(height, count.implicitWidth + 6)
        height: 13
        radius: height / 2
        color: "#ff4730"
        Text {
            id: count
            anchors.centerIn: parent
            text: Notifications.unread > 99 ? "99+" : Notifications.unread
            color: "white"
            font.pixelSize: 8
            font.weight: Font.Bold
        }
    }
}
