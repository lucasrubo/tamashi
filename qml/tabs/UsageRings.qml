import QtQuick
import Tamashi

// Uso do Claude em dois anéis: o de fora é a sessão de 5 h, o de dentro a
// semana. Perto do limite (90%) o anel fica vermelho.
Canvas {
    id: rings

    property real session: 0
    property real week: 0
    property color tint: "#d97757"
    property color track: "#33ffffff"
    readonly property color danger: "#ff4730"

    implicitWidth: 20
    implicitHeight: 20

    onSessionChanged: requestPaint()
    onWeekChanged: requestPaint()
    onTintChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const c = width / 2
        const lw = Math.max(1.5, width * 0.11)
        ctx.lineCap = "round"
        ctx.lineWidth = lw
        function ring(r, value) {
            ctx.strokeStyle = rings.track
            ctx.beginPath()
            ctx.arc(c, c, r, 0, 2 * Math.PI)
            ctx.stroke()
            const v = Math.max(0, Math.min(1, value))
            if (v <= 0)
                return
            ctx.strokeStyle = v >= 0.9 ? rings.danger : rings.tint
            ctx.beginPath()
            // Começa no alto e anda no sentido do relógio.
            ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + v * 2 * Math.PI)
            ctx.stroke()
        }
        ring(c - lw / 2, session)
        ring(c - lw * 2.1, week)
    }
}
