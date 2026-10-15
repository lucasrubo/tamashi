import QtQuick
import QtQuick.Window

// Dica com o nome de um botão só de ícone: aparece depois de um tempo com o
// mouse em cima, centrada abaixo do botão (ou acima, com `above`). Vai como
// filho do botão e ocupa o mesmo retângulo; quem decide quando mostrar é
// `hovered`. Desenhada numa janela própria (como o menu do clique direito):
// dentro da ilha ela era cortada pela borda e pela região de clique.
Item {
    id: tip

    required property string text
    required property bool hovered
    property bool above: false
    property var tokens

    property bool shown: false
    Timer {
        interval: 450
        running: tip.hovered && tip.text !== ""
        onTriggered: tip.shown = true
    }
    onHoveredChanged: if (!hovered) shown = false
    onShownChanged: if (shown) place()
    onTextChanged: if (shown) Qt.callLater(place)

    anchors.fill: parent

    // Tela que contém o ponto (px lógicos); sem nenhuma, a da janela.
    function screenAt(x, y) {
        const ss = Qt.application.screens
        for (let i = 0; i < ss.length; i++) {
            const s = ss[i]
            if (x >= s.virtualX && x < s.virtualX + s.width && y >= s.virtualY && y < s.virtualY + s.height)
                return s
        }
        return popup.screen
    }

    // Posição na tela, presa ao botão (px lógicos, como as janelas do Qt).
    // Sem espaço do lado pedido (ilha embaixo, tela pequena) vai para o
    // outro, e nunca passa das bordas da tela. Quem move o botão com a dica
    // aberta chama de novo.
    function place() {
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
        // Continua aberta enquanto a dica apaga.
        visible: tip.shown || bubble.opacity > 0

        Rectangle {
            id: bubble
            width: label.width + 16
            height: label.implicitHeight + 8
            radius: height / 2
            color: tip.tokens ? Qt.lighter(tip.tokens.frame.color, 1.9) : "#24242c"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.08)
            opacity: tip.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

            Text {
                id: label
                anchors.centerIn: parent
                // Títulos de janela compridos: corta com reticências.
                width: Math.min(implicitWidth, 320)
                elide: Text.ElideRight
                text: tip.text
                color: tip.tokens ? tip.tokens.text.primary : "#ececf1"
                font.pixelSize: 11
            }
        }
    }
}
