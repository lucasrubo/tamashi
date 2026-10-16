import QtQuick
import Tamashi

// Bolha ao lado da ilha recolhida (som, notificação...). O disco em si é
// desenhado pelo shader da moldura (circle), que o une à ilha como gota;
// este item só põe o conteúdo por cima e pega o clique.
Item {
    id: bubble

    // A janela da ilha (IslandWindow): diz onde fica cada vaga.
    required property var host
    // Lado da pílula: -1 antes (esquerda/cima), 1 depois (direita/baixo).
    property int side: 1
    // Vaga na fila do lado (0 = colada na pílula); -1 = escondida.
    property int slot: -1
    // Folga da área de clique (e de desenho) em volta do disco.
    property real maskPad: 4
    readonly property bool shown: slot >= 0 && host.bubblesOn

    signal clicked()
    // Botão direito (x, y na tela): o menu de enviar para um lugar da borda.
    signal rightClicked(real x, real y)
    // Arrastar ao longo da borda e soltar: quantas vagas andou (+ = para
    // fora, longe da pílula). Só com draggable.
    signal moved(int steps)
    property bool draggable: false
    readonly property bool hovered: area.containsMouse
    // Deslocamento do arraste, ao longo da borda (px).
    property real dragShift: 0
    readonly property bool dragging: area.dragging
    // Para que lado "para fora" anda na tela (o mesmo do bubbleCenter).
    readonly property int outward: host.corner ? -host.ax : side
    // Dica no hover (nome do item, saída do script), fora da moldura.
    property string tip: ""
    readonly property bool tipShown: hovered && shown && tip !== ""
    // Onde a dica fica, na janela: para dentro da tela a partir da bolha.
    readonly property rect tipRect: {
        const w = tipText.implicitWidth + 16, h = 22
        const gap = host.bubbleD / 2 + 6
        if (host.vertical)
            return Qt.rect(host.ax < 0 ? c.x + gap : c.x - gap - w, c.y - h / 2, w, h)
        return Qt.rect(c.x - w / 2, host.ay < 0 ? c.y + gap : c.y - gap - h, w, h)
    }

    // Ao sair, fica na última vaga enquanto encolhe; ao trocar de vaga, desliza.
    property int lastSlot: 0
    onSlotChanged: if (slot >= 0) lastSlot = slot
    property real n: lastSlot
    Behavior on n { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    // Diâmetro desenhado: cresce com a mola da ilha ao entrar, some ao sair.
    property real d: shown ? host.bubbleD : 0
    Behavior on d { SpringAnimation { spring: bubble.host.t.anim.spring.spring; damping: bubble.host.t.anim.spring.damping; mass: bubble.host.t.anim.spring.mass; epsilon: 0.05 } }

    readonly property point c: {
        const p = host.bubbleCenter(side, n, host.iw, host.ih)
        return host.vertical ? Qt.point(p.x, p.y + dragShift) : Qt.point(p.x + dragShift, p.y)
    }
    // Soltou: volta deslizando para a vaga (a nova, se andou).
    Behavior on dragShift { enabled: !area.dragging; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
    z: dragging ? 5 : 0
    // Para o shader: centro e raio. O disco é 1,5 px menor que a vaga: um
    // respiro fino até a borda da moldura, sem sair da linha da pílula.
    readonly property vector4d circle: Qt.vector4d(c.x, c.y, Math.max(0, d / 2 - 1.5), host.bubbleJoin(n))

    x: c.x - width / 2
    y: c.y - height / 2
    width: host.bubbleD
    height: width
    visible: d > 0.5

    default property alias content: inner.data
    Item {
        id: inner
        anchors.fill: parent
        scale: Math.max(0, bubble.d / bubble.host.bubbleD)
        opacity: Math.max(0, Math.min(1, (bubble.d / bubble.host.bubbleD - 0.4) / 0.5))
    }

    Rectangle {
        x: bubble.tipRect.x - bubble.x
        y: bubble.tipRect.y - bubble.y
        width: bubble.tipRect.width
        height: bubble.tipRect.height
        radius: height / 2
        color: bubble.host.t.frame.color
        border.width: 1
        border.color: Qt.alpha(bubble.host.t.text.primary, 0.08)
        opacity: bubble.tipShown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Text {
            id: tipText
            anchors.centerIn: parent
            text: bubble.tip
            color: bubble.host.t.text.primary
            font.pixelSize: 11
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: bubble.shown
        hoverEnabled: true
        cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property bool dragging: false
        property real startAt: 0
        // Posição do cursor ao longo da borda, na janela (o item anda junto).
        function along(mouse) {
            const p = mapToItem(null, mouse.x, mouse.y)
            return bubble.host.vertical ? p.y : p.x
        }
        onPressed: mouse => { startAt = along(mouse); dragging = false }
        onPositionChanged: mouse => {
            if (!pressed || !bubble.draggable || (pressedButtons & Qt.RightButton))
                return
            const d = along(mouse) - startAt
            if (!dragging && Math.abs(d) > 5)
                dragging = true
            if (dragging)
                bubble.dragShift = d
        }
        onReleased: {
            if (!dragging)
                return
            const steps = Math.round(bubble.dragShift * bubble.outward / bubble.host.bubbleStep)
            dragging = false
            bubble.dragShift = 0
            if (steps !== 0)
                bubble.moved(steps)
        }
        onCanceled: { dragging = false; bubble.dragShift = 0 }
        onClicked: mouse => {
            if (dragging)
                return
            if (mouse.button === Qt.RightButton) {
                const g = mapToGlobal(mouse.x, mouse.y)
                bubble.rightClicked(g.x, g.y)
            } else {
                bubble.clicked()
            }
        }
    }
}
