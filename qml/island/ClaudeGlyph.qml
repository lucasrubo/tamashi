import QtQuick
import Tamashi

// Ícone do Claude na pílula: asterisco de 8 raios girando (1 volta / 1,6 s)
// trabalhando, ponto amarelo esperando, check verde pronto. Troca com
// cross-fade. glyph "tama": a Tama no lugar do asterisco.
Item {
    id: g

    property string status: "working" // working|waiting|done|idle
    property color tint: "#d97757"
    property real size: 14
    property string glyph: "asterisk"
    // Na tela e sem app em tela cheia: só então gira (ou a Tama anima).
    property bool active: true
    property int fadeMs: 160

    implicitWidth: size
    implicitHeight: size

    readonly property bool starOn: status === "working" || status === "idle"

    Item {
        id: star
        anchors.centerIn: parent
        width: g.size
        height: g.size
        visible: g.glyph !== "tama" && opacity > 0
        opacity: g.starOn ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: g.fadeMs; easing.type: Easing.OutCubic } }
        Repeater {
            model: 4
            Rectangle {
                required property int index
                anchors.centerIn: parent
                width: Math.max(2, g.size * 0.17)
                height: g.size
                radius: width / 2
                rotation: index * 45
                color: g.tint
                antialiasing: true
            }
        }
        // NumberAnimation, não RotationAnimator: o Animator roda na thread
        // de render e não andava dentro da bolha (desenhada junto do shader).
        NumberAnimation on rotation {
            from: 0
            to: 360
            duration: 1600
            loops: Animation.Infinite
            running: g.active && g.status === "working" && star.visible
        }
    }

    SoulItem {
        anchors.centerIn: parent
        height: g.size * 1.35
        width: height * 5.6 / 11
        visible: g.glyph === "tama" && opacity > 0
        opacity: g.starOn ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: g.fadeMs; easing.type: Easing.OutCubic } }
        state: "claude"
        quality: "tiny"
        running: visible && g.active && g.status === "working"
    }

    Rectangle {
        anchors.centerIn: parent
        width: g.size * 0.6
        height: width
        radius: width / 2
        color: "#f5c84b"
        visible: opacity > 0
        opacity: g.status === "waiting" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: g.fadeMs; easing.type: Easing.OutCubic } }
    }

    Rectangle {
        anchors.centerIn: parent
        width: g.size
        height: width
        radius: width / 2
        color: "#3ccf6e"
        visible: opacity > 0
        opacity: g.status === "done" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: g.fadeMs; easing.type: Easing.OutCubic } }
        Text {
            anchors.centerIn: parent
            text: ""
            font.family: "Segoe Fluent Icons"
            font.pixelSize: Math.round(g.size * 0.62)
            font.bold: true
            color: "#0e0e12"
        }
    }
}
