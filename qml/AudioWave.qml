import QtQuick
import Tamashi

// Linha da pílula que ondula com o som (AudioLevel): quieta vira um traço
// quase reto, alta sobe a onda. Quem liga o medidor é a ilha.
ShaderEffect {
    id: wave

    required property color accent
    property real time: 0
    readonly property real level: AudioLevel.level
    readonly property vector2d size: Qt.vector2d(width, height)

    implicitWidth: 24
    implicitHeight: 14
    width: implicitWidth
    height: implicitHeight
    fragmentShader: "qrc:/shaders/wave.frag.qsb"

    FrameAnimation {
        running: wave.visible
        onTriggered: wave.time += frameTime
    }
}
