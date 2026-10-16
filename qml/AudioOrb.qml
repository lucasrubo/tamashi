import QtQuick
import Tamashi

// Som na bolha ao lado da ilha (AudioLevel): formas girando na cor de
// destaque, mais rápidas e soltas quanto mais alto. Quem liga o medidor é
// a janela da ilha.
ShaderEffect {
    id: orb

    required property color accent
    property real time: 0
    readonly property real level: AudioLevel.level

    implicitWidth: 18
    implicitHeight: 18
    width: implicitWidth
    height: implicitHeight
    scale: 0.94 + 0.12 * level
    fragmentShader: "qrc:/shaders/orb.frag.qsb"

    FrameAnimation {
        running: orb.visible
        onTriggered: orb.time += frameTime
    }
}
