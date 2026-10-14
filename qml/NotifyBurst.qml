import QtQuick

// Faíscas da notificação: soltam-se da borda da ilha (o traço vermelho é
// do shader da moldura) e caem para dentro da tela, apagando. Coordenadas
// da janela: a borda vai de `from` a `to` e as faíscas saem na direção
// `normal`. fire() dispara.
Item {
    id: burst

    property point from
    property point to
    property point normal: Qt.point(0, 1)
    property real reach: 46
    readonly property point tangent: {
        const dx = to.x - from.x, dy = to.y - from.y, l = Math.max(1, Math.hypot(dx, dy))
        return Qt.point(dx / l, dy / l)
    }
    readonly property int sparks: 34
    readonly property var palette: ["#ffdbb8", "#ff4730", "#ff4730", "#ff4730", "#8c0a14"]
    property real p: 0
    readonly property bool running: anim.running
    // Onde as faíscas podem chegar (para a região da janela não cortá-las).
    readonly property rect area: {
        const x0 = Math.min(from.x, to.x, from.x + normal.x * reach, to.x + normal.x * reach)
        const y0 = Math.min(from.y, to.y, from.y + normal.y * reach, to.y + normal.y * reach)
        const x1 = Math.max(from.x, to.x, from.x + normal.x * reach, to.x + normal.x * reach)
        const y1 = Math.max(from.y, to.y, from.y + normal.y * reach, to.y + normal.y * reach)
        const pad = 12 + reach * 0.5
        return Qt.rect(x0 - pad, y0 - pad, x1 - x0 + 2 * pad, y1 - y0 + 2 * pad)
    }

    visible: p > 0 && p < 1

    // Cada disparo sorteia de novo onde nascem, para onde vão e o tamanho.
    property var seeds: []
    function fire() {
        const s = []
        for (let i = 0; i < sparks; ++i) {
            // Mais faíscas perto do meio, onde a explosão começa.
            const u = 0.5 + (Math.random() - 0.5) * (0.35 + 0.65 * Math.random())
            s.push({ u: u,
                     side: (Math.random() - 0.5) * 0.9,
                     d: 0.25 + Math.random() * 0.75,
                     r: 0.8 + Math.random() * 1.6,
                     c: palette[Math.floor(Math.random() * palette.length)],
                     lag: Math.abs(u - 0.5) * 0.5 + Math.random() * 0.15 })
        }
        seeds = s
        anim.restart()
    }

    NumberAnimation {
        id: anim
        target: burst
        property: "p"
        from: 0
        to: 1
        duration: 1300
    }

    Repeater {
        model: burst.seeds
        delegate: Rectangle {
            required property var modelData
            readonly property real t: Math.max(0, Math.min(1, (burst.p - modelData.lag) / (1 - modelData.lag)))
            readonly property real e: 1 - Math.pow(1 - t, 2.4)
            // Ponto de partida na borda; sai pela normal com um desvio lateral.
            readonly property real sx: burst.from.x + (burst.to.x - burst.from.x) * modelData.u
            readonly property real sy: burst.from.y + (burst.to.y - burst.from.y) * modelData.u
            readonly property real dist: burst.reach * modelData.d * e
            // Direção: a normal mais um tanto ao longo da borda.
            x: sx + (burst.normal.x + burst.tangent.x * modelData.side) * dist - width / 2
            y: sy + (burst.normal.y + burst.tangent.y * modelData.side) * dist - height / 2
            width: 2 * modelData.r * (1 - 0.5 * t)
            height: width
            radius: width / 2
            color: modelData.c
            opacity: t <= 0 ? 0 : 1 - t * t
        }
    }
}
