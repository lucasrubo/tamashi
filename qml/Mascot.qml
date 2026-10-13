import QtQuick

// A Alma (Tama-chan). Cada animação é um WebP pré-renderizado do Lottie
// (tools/mascot). Sempre em loop: volta para a animação de repouso depois
// de cada reação.
AnimatedImage {
    id: alma

    // "respira" ou "soneca": o loop para onde volta depois de cada reação.
    property string restName: "respira"

    property string current: restName
    property bool oneShot: false

    function play(name) {
        current = name
        oneShot = true
        currentFrame = 0
    }

    source: "qrc:/qt/qml/Tamashi/assets/alma/" + current + ".webp"
    cache: false
    playing: visible
    smooth: true
    mipmap: true
    fillMode: Image.PreserveAspectFit

    onCurrentFrameChanged: {
        if (oneShot && frameCount > 0 && currentFrame === frameCount - 1) {
            oneShot = false
            current = restName
        }
    }
    onRestNameChanged: if (!oneShot) current = restName
}
