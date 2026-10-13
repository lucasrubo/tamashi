import QtQuick

// A Alma (Tama-chan). Cada animação é um WebP pré-renderizado do Lottie
// (tools/mascot). Parada em repouso: tocar sem parar faria a janela inteira
// redesenhar a 30 quadros por segundo.
AnimatedImage {
    id: alma

    // "respira" ou "soneca": para onde volta depois de cada animação.
    property string restName: "respira"
    // Intervalo da respiração ocasional em repouso; 0 desliga.
    property int idleBreathMs: 20000

    property string current: restName
    property bool oneShot: false

    function play(name) {
        current = name
        oneShot = true
        currentFrame = 0
        playing = true
    }

    source: "qrc:/qt/qml/Tamashi/assets/alma/" + current + ".webp"
    cache: false
    playing: false
    smooth: true
    mipmap: true
    fillMode: Image.PreserveAspectFit

    onCurrentFrameChanged: {
        if (oneShot && frameCount > 0 && currentFrame === frameCount - 1) {
            oneShot = false
            playing = false
            current = restName
            currentFrame = 0
        }
    }
    onRestNameChanged: if (!oneShot) current = restName

    Timer {
        interval: Math.max(1000, alma.idleBreathMs)
        running: alma.idleBreathMs > 0 && !alma.playing && alma.visible
        repeat: true
        onTriggered: alma.play(alma.restName)
    }
}
