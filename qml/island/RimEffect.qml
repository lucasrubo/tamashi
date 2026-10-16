import QtQuick
import Tamashi

// Aro da ilha solta (Config > Aparência): uma faixa por dentro da borda da
// ilha e das bolhas, numa cor, num degradê pronto ou em duas cores próprias,
// que pode girar e brilhar para fora. Desenha numa caixa só em volta da
// ilha: girando, não recalcula a tela inteira.
ShaderEffect {
    id: rim

    required property var host
    readonly property var cfg: rim.host.islandCfg.rim || {}
    readonly property var colors: {
        const c = cfg.color || "hairline"
        if (Array.isArray(c) && c.length > 0)
            return c.slice(0, 4)
        if (c === "gray")
            return ["#6b6b78"]
        const preset = (rim.host.t.rimPresets || {})[c]
        return preset ? preset.slice(0, 4) : [Qt.alpha(rim.host.t.text.primary, 0.16)]
    }
    // Caixa da ilha e das bolhas visíveis, com folga para o brilho.
    readonly property rect box: {
        const b = rim.host.islandRect
        let x0 = b.x, y0 = b.y, x1 = b.x + b.width, y1 = b.y + b.height
        for (const it of rim.host.bubbleItems) {
            if (!it || !it.visible)
                continue
            const c = it.circle
            x0 = Math.min(x0, c.x - c.z); y0 = Math.min(y0, c.y - c.z)
            x1 = Math.max(x1, c.x + c.z); y1 = Math.max(y1, c.y + c.z)
        }
        const pad = 18
        return Qt.rect(x0 - pad, y0 - pad, x1 - x0 + 2 * pad, y1 - y0 + 2 * pad)
    }
    visible: rim.host.floating && rim.host.iw > 1 && rim.host.ih > 1
    x: box.x
    y: box.y
    width: box.width
    height: box.height
    property vector2d size: Qt.vector2d(width, height)
    property vector2d origin: Qt.vector2d(x, y)
    property vector4d island: Qt.vector4d(rim.host.islandRect.x, rim.host.islandRect.y, rim.host.islandRect.width, rim.host.islandRect.height)
    property real islandRadius: rim.host.t.island.radius
    property vector4d bubble0: rim.host.bubbleCircle(0)
    property vector4d bubble1: rim.host.bubbleCircle(1)
    property vector4d bubble2: rim.host.bubbleCircle(2)
    property vector4d bubble3: rim.host.bubbleCircle(3)
    property vector4d bubble4: rim.host.bubbleCircle(4)
    property vector4d bubble5: rim.host.bubbleCircle(5)
    property vector4d bubble6: rim.host.bubbleCircle(6)
    property vector4d bubble7: rim.host.bubbleCircle(7)
    property vector4d bubble8: rim.host.bubbleCircle(8)
    property vector4d bubble9: rim.host.bubbleCircle(9)
    property color color0: colors[0]
    property color color1: colors[Math.min(1, colors.length - 1)]
    property color color2: colors[Math.min(2, colors.length - 1)]
    property color color3: colors[Math.min(3, colors.length - 1)]
    property real stops: colors.length
    property real rimWidth: cfg.width === "thick" ? 3 : cfg.width === "medium" ? 2 : 1
    property real glow: cfg.glow === true ? 1 : 0
    property real time: 0
    // Uma volta a cada ~12 s; com uma cor só, não há o que girar.
    readonly property bool spinning: cfg.animated !== false && colors.length > 1
    property real spin: spinning ? 0.08 : 0
    fragmentShader: "qrc:/shaders/rim.frag.qsb"
    FrameAnimation {
        running: rim.visible && rim.spinning && rim.host.visible && !Shell.fullscreenApp
        onTriggered: rim.time = (rim.time + frameTime) % 1000
    }
}
