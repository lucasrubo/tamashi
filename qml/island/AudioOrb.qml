import QtQuick
import Tamashi

// Som na bolha ao lado da ilha (AudioLevel): formas girando na cor de
// destaque, mais rápidas e soltas quanto mais alto. Quem liga o medidor é
// a janela da ilha.
ShaderEffect {
    id: orb

    required property color accent
    property real time: 0
    // O volume chega aos trancos (a cada ~33 ms): aqui ele desliza, no ritmo
    // das animações da ilha.
    property real level: 0

    implicitWidth: 18
    implicitHeight: 18
    width: implicitWidth
    height: implicitHeight
    scale: 0.96 + 0.08 * level
    fragmentShader: "qrc:/shaders/orb.frag.qsb"

    FrameAnimation {
        running: orb.visible
        onTriggered: {
            orb.time += frameTime
            orb.level += (AudioLevel.level - orb.level) * Math.min(1, frameTime * 3)
        }
    }
}
