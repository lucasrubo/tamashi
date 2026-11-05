import QtQuick
import Tamashi
import QtQuick.Window

// Dica com o nome de um botão só de ícone: aparece depois de um tempo com o
// mouse em cima, centrada abaixo do botão (ou acima, com `above`). Vai como
// filho do botão e ocupa o mesmo retângulo; quem decide quando mostrar é
// `hovered`. Desenhada numa janela própria (como o menu do clique direito):
// dentro da ilha ela era cortada pela borda e pela região de clique.
// A janela só existe enquanto a dica aparece (e apaga): uma janela nativa
// guarda memória de desenho, e com uma por botão e por app a memória do
// Tamashi subia a cada dica vista pela primeira vez.
Item {
    id: tip

    required property string text
    required property bool hovered
    property bool above: false
    property var tokens
    // Espera antes de aparecer (a dock mostra quase na hora o bloco do Alt+Tab).
    property int delay: 450
    // Texto comprido (as dicas "?" da Config): quebra em linhas, sem cortar.
    property bool wrap: false

    property bool shown: false
    Timer {
        interval: tip.delay
        running: tip.hovered && tip.text !== ""
        onTriggered: tip.shown = true
    }
    onHoveredChanged: if (!hovered) shown = false
    onShownChanged: {
        if (shown) {
            linger.stop()
            Qt.callLater(place)
        } else {
            linger.restart()
        }
    }
    onTextChanged: if (shown) Qt.callLater(place)
    // Depois de apagar (120 ms), a janela sai de vez.
    Timer {
        id: linger
        interval: 200
    }
    readonly property var popup: popupLoader.item

    anchors.fill: parent

    // Tela que contém o ponto (px lógicos); sem nenhuma, a da janela.
    function screenAt(x, y) {
        const ss = Qt.application.screens
        for (let i = 0; i < ss.length; i++) {
            const s = ss[i]
            if (s && x >= s.virtualX && x < s.virtualX + s.width && y >= s.virtualY && y < s.virtualY + s.height)
                return s
        }
        return popup ? popup.screen : Qt.application.screens[0]
    }

    // Posição na tela, presa ao botão (px lógicos, como as janelas do Qt).
    // Sem espaço do lado pedido (ilha embaixo, tela pequena) vai para o
    // outro, e nunca passa das bordas da tela. Quem move o botão com a dica
    // aberta chama de novo.
    function place() {
        if (!popup)
            return
        const top = tip.mapToGlobal(tip.width / 2, 0)
        const bottom = tip.mapToGlobal(tip.width / 2, tip.height)
        const s = screenAt(top.x, top.y)
        const m = 4
        const minX = s.virtualX + m, maxX = s.virtualX + s.width - popup.width - m
        const minY = s.virtualY + m, maxY = s.virtualY + s.height - popup.height - m
        const upY = top.y - popup.height - 6
        const downY = bottom.y + 6
        let y = above ? upY : downY
        if (above && y < minY) y = downY
        else if (!above && y > maxY) y = upY
        popup.x = Math.round(Math.max(minX, Math.min(maxX, top.x - popup.width / 2)))
        popup.y = Math.round(Math.max(minY, Math.min(maxY, y)))
    }

    Loader {
        id: popupLoader
        active: tip.shown || linger.running
        sourceComponent: popupComponent
    }
    Component {
        id: popupComponent
    Window {
        id: popup
        transientParent: tip.Window.window
        screen: tip.Window.window ? tip.Window.window.screen : Qt.application.screens[0]
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool
               | Qt.WindowDoesNotAcceptFocus | Qt.WindowTransparentForInput
        color: "transparent"
        width: bubble.width
        height: bubble.height
        onWidthChanged: if (visible) tip.place()
        // Continua aberta enquanto a dica apaga (o Loader segura um pouco).
        visible: true

        Rectangle {
            id: bubble
            width: label.width + (tip.wrap ? 20 : 16)
            height: tip.wrap ? label.contentHeight + 14 : label.implicitHeight + 8
            radius: tip.wrap ? 10 : height / 2
            color: tip.tokens && tip.tokens.surface ? tip.tokens.surface : tip.tokens ? Qt.lighter(tip.tokens.frame.color, 1.9) : "#24242c"
            border.width: 1
            border.color: tip.tokens ? Qt.alpha(tip.tokens.text.primary, 0.1) : Qt.rgba(1, 1, 1, 0.08)
            opacity: tip.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

            Text {
                id: label
                anchors.centerIn: parent
                // Títulos de janela compridos: corta com reticências.
                width: Math.min(implicitWidth, tip.wrap ? 300 : 320)
                elide: tip.wrap ? Text.ElideNone : Text.ElideRight
                wrapMode: tip.wrap ? Text.WordWrap : Text.NoWrap
                lineHeight: tip.wrap ? 1.2 : 1
                text: tip.text
                color: tip.tokens ? tip.tokens.text.primary : "#ececf1"
                font.pixelSize: 11
            }
        }
    }
    }
}
