import QtQuick
import Tamashi

// Ícone do Claude na pílula: o asterisco do Claude (✻) girando (1 volta / 1,6 s)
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
    // Na bolha o asterisco fica parado; só a pílula gira.
    property bool spin: true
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
        // O asterisco do Claude (✻): 8 pétalas desenhadas a partir do centro
        // exato. O caractere da fonte fica fora do centro e o giro bamboleia.
        Canvas {
            id: petals
            anchors.fill: parent
            antialiasing: true
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                const c = width / 2, r = width / 2
                // Ponta: uma bolinha de raio b no fim de um cabo que afina até o centro.
                const b = r * 0.2, cy = -r + b, a = 0.45
                ctx.fillStyle = g.tint
                for (let k = 0; k < 8; ++k) {
                    ctx.save()
                    ctx.translate(c, c)
                    ctx.rotate(k * Math.PI / 4)
                    ctx.beginPath()
                    // Gota: fina no centro, gordinha e redonda na ponta.
                    ctx.moveTo(0, -r * 0.08)
                    ctx.quadraticCurveTo(b * 0.25, -r * 0.4, b * Math.cos(a), cy + b * Math.sin(a))
                    ctx.arc(0, cy, b, a, Math.PI - a, true)
                    ctx.quadraticCurveTo(-b * 0.25, -r * 0.4, 0, -r * 0.08)
                    ctx.fill()
                    ctx.restore()
                }
            }
            Connections {
                target: g
                function onTintChanged() { petals.requestPaint() }
                function onSizeChanged() { petals.requestPaint() }
            }
        }
        RotationAnimator on rotation {
            from: 0
            to: 360
            duration: 1600
            loops: Animation.Infinite
            running: g.spin && g.active && g.status === "working" && star.visible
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
