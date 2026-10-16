import QtQuick
import Tamashi

// Som na bolha ao lado da ilha, no estilo linha (AudioLevel): quieta vira
// um traço quase reto, alta sobe a onda. Quem liga o medidor é a janela da
// ilha.
ShaderEffect {
    id: wave

    required property color accent
    property real time: 0
    readonly property real level: AudioLevel.level
    readonly property vector2d size: Qt.vector2d(width, height)

    implicitWidth: 18
    implicitHeight: 10
    width: implicitWidth
    height: implicitHeight
    fragmentShader: "qrc:/shaders/wave.frag.qsb"

    FrameAnimation {
        running: wave.visible
        onTriggered: wave.time += frameTime
    }
}
