import QtQuick
import Tamashi

// A Alma (Tama-chan). Cada animação é um WebP pré-renderizado do Lottie
// (tools/mascot). Sempre em loop: volta para a animação de repouso depois
// de cada reação. Duas camadas se cruzam na troca, porque as poses de fim
// e começo de cada trecho não batem.
Item {
    id: alma

    // "respira" ou "soneca": o loop para onde volta depois de cada reação.
    property string restName: "respira"
    property int crossfadeMs: 200

    property bool oneShot: false
    property bool frontIsA: true

    // vermelho | azul | roxo | verde | branco (assets/alma/<tema>/ ao lado do exe)
    property string theme: "vermelho"
    onThemeChanged: show(restName, false)

    function urlFor(name) { return Config.assetsUrl + "alma/" + theme + "/" + name + ".webp" }

    function show(name, once) {
        oneShot = once
        const next = frontIsA ? layerB : layerA
        next.source = urlFor(name)
        next.currentFrame = 0
        frontIsA = !frontIsA
    }

    function play(name) { show(name, true) }

    onRestNameChanged: if (!oneShot) show(restName, false)
    Component.onCompleted: layerA.source = urlFor(restName)

    component Layer: AnimatedImage {
        required property bool front
        anchors.fill: parent
        cache: false
        smooth: true
        mipmap: true
        fillMode: Image.PreserveAspectFit
        opacity: front ? 1 : 0
        playing: alma.visible && opacity > 0
        Behavior on opacity { NumberAnimation { duration: alma.crossfadeMs } }

        onCurrentFrameChanged: {
            if (front && alma.oneShot && frameCount > 0 && currentFrame === frameCount - 1)
                alma.show(alma.restName, false)
        }
    }

    Layer { id: layerA; front: alma.frontIsA }
    Layer { id: layerB; front: !alma.frontIsA }
}
