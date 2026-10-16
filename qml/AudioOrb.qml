import QtQuick
import Tamashi

// Bolha da pílula que reage ao som (AudioLevel): formas girando dentro de
// um disco na cor de destaque, mais rápidas e acesas quanto mais alto.
// Quem liga o medidor é a ilha.
ShaderEffect {
    id: orb

    required property color accent
    property real time: 0
    readonly property real level: AudioLevel.level

    implicitWidth: 16
    implicitHeight: 16
    width: implicitWidth
    height: implicitHeight
    scale: 0.94 + 0.12 * level
    fragmentShader: "qrc:/shaders/orb.frag.qsb"

    FrameAnimation {
        running: orb.visible
        onTriggered: orb.time += frameTime
    }
}
