import QtQuick
import Tamashi

// Widget preso a um canto da tela (Config > Bolhas > Mídia num canto): uma
// mini-ilha que sai da moldura. Recolhida, um dente pequeno com a capa do
// que toca; com o mouse em cima, cresce na mesma mola da ilha e mostra o
// cartão de mídia (capa, controles e progresso). A forma é desenhada pelo
// shader da moldura (shape); este item põe o conteúdo e pega o hover.
Item {
    id: widget

    required property var host
    // "bottom-right", "bottom-left", "top-right" ou "top-left".
    required property string anchor
    property bool active: Media.available

    readonly property var t: host.t
    readonly property int ax: anchor.endsWith("left") ? -1 : 1
    readonly property int ay: anchor.startsWith("top") ? -1 : 1
    readonly property real frameT: t.frame.thickness

    // Aberto enquanto o mouse está em cima (com o mesmo atraso da ilha).
    property bool open: false
    readonly property bool hovered: hover.hovered
    Timer {
        interval: widget.t.island.hoverDelayMs
        running: widget.hovered && !widget.open && widget.active
        onTriggered: widget.open = true
    }
    Timer {
        interval: widget.t.island.collapseDelayMs
        running: !widget.hovered && widget.open
        onTriggered: widget.open = false
    }
    onActiveChanged: if (!active) open = false

    // Tamanho que a forma quer: nada, o dente, ou o cartão.
    readonly property real nub: frameT + 36
    readonly property real cardW: 320
    readonly property real cardH: card.implicitHeight + frameT + 20
    readonly property real targetW: !active || !host.visible ? 0 : open ? cardW : nub
    readonly property real targetH: !active || !host.visible ? 0 : open ? cardH : nub
    property real sw: targetW
    property real sh: targetH
    Behavior on sw { SpringAnimation { spring: widget.t.anim.spring.spring; damping: widget.t.anim.spring.damping; mass: widget.t.anim.spring.mass; epsilon: widget.t.anim.spring.epsilon } }
    Behavior on sh { SpringAnimation { spring: widget.t.anim.spring.spring; damping: widget.t.anim.spring.damping; mass: widget.t.anim.spring.mass; epsilon: widget.t.anim.spring.epsilon } }

    // Caixa no canto, na janela.
    function boxFor(w, h) {
        return Qt.rect(ax < 0 ? 0 : host.width - w, ay < 0 ? 0 : host.height - h, w, h)
    }
    readonly property rect box: boxFor(sw, sh)
    // Para o shader: passa das duas bordas que toca, escondendo os cantos.
    readonly property real radius: t.island.radius
    readonly property vector4d shape: {
        const b = box, r = radius
        return Qt.vector4d(b.x - (ax < 0 ? r : 0), b.y - (ay < 0 ? r : 0), b.width + r, b.height + r)
    }
    // Curva de encaixe que encolhe junto (pequeno, não incha a moldura).
    readonly property real smoothing: Math.min(t.frame.smoothing, Math.max(0, Math.min(sw, sh) - frameT))
    // Área de clique: onde a forma vai parar, com folga para a curva.
    readonly property rect maskRect: {
        const b = boxFor(Math.max(sw, targetW), Math.max(sh, targetH))
        const pad = t.frame.smoothing
        return active ? Qt.rect(b.x - pad, b.y - pad, b.width + 2 * pad, b.height + 2 * pad) : Qt.rect(0, 0, 0, 0)
    }

    x: box.x
    y: box.y
    width: box.width
    height: box.height
    visible: sw > 1 && sh > 1
    clip: true

    HoverHandler { id: hover }

    // Parte de dentro, fora da faixa da moldura.
    Item {
        id: inner
        x: widget.ax < 0 ? widget.frameT : 0
        y: widget.ay < 0 ? widget.frameT : 0
        width: parent.width - widget.frameT
        height: parent.height - widget.frameT

        // Recolhido: a capa (ou a nota) no meio do dente.
        Item {
            anchors.centerIn: parent
            width: 20
            height: 20
            opacity: widget.open ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Image {
                anchors.fill: parent
                visible: Media.cover !== ""
                source: visible ? Media.cover : ""
                fillMode: Image.PreserveAspectCrop
                smooth: true
                mipmap: true
            }
            Text {
                anchors.centerIn: parent
                visible: Media.cover === ""
                text: ""
                font.family: "Segoe Fluent Icons"
                font.pixelSize: 14
                color: widget.host.soundColor
            }
        }

        // Aberto: o cartão de mídia, preso ao canto de dentro.
        MediaCard {
            id: card
            tokens: widget.t
            width: widget.cardW - widget.frameT - 20
            x: widget.ax < 0 ? 10 : parent.width - width - 10
            y: widget.ay < 0 ? 10 : parent.height - height - 10
            color: "transparent"
            opacity: widget.open && widget.sw > widget.cardW * 0.85 ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
    }
}
