import QtQuick
import Tamashi

// Um lugar da borda da tela (os 4 cantos ou o meio de cada lateral) com um
// painel da ilha desacoplado (Mídia, Claude,
// Notificações, Bandeja, Calendário, Energia, Controles): uma mini-ilha que
// sai da moldura. Recolhida, um dente com o ícone do painel; com o mouse em
// cima (ou clique), cresce na mesma mola da ilha e mostra o painel. Botão
// direito: mover para outro canto ou voltar para a ilha. A forma é desenhada
// pelo shader da moldura (shape); este item põe o conteúdo e pega o mouse.
Item {
    id: widget

    required property var host
    // Um canto ("top-left"...) ou o meio de uma lateral ("top", "left"...).
    required property string corner
    // Painel neste canto ("" = nenhum).
    property string panel: ""
    readonly property bool active: panel !== "" && host.visible && !host.fleeing
                                   && (panel !== "media" || Media.available)

    readonly property var t: host.t
    readonly property var text: t.text
    // Alinhamento em cada eixo: -1 início, 0 meio, 1 fim (como a ilha).
    readonly property int ax: corner.endsWith("left") ? -1 : corner.endsWith("right") ? 1 : 0
    readonly property int ay: corner.startsWith("top") ? -1 : corner.startsWith("bottom") ? 1 : 0
    // Faixa da moldura em cada eixo (só dos lados que toca).
    readonly property real bandX: ax !== 0 ? frameT : 0
    readonly property real bandY: ay !== 0 ? frameT : 0
    readonly property real frameT: t.frame.thickness

    // Aberto com o mouse em cima (mesmo atraso da ilha); fica aberto enquanto
    // o painel estiver ocupado (menu da bandeja aberto...).
    property bool open: false
    readonly property bool busy: content.item !== null && content.item.busy === true
    Timer {
        interval: widget.t.island.hoverDelayMs
        running: hover.hovered && !widget.open && widget.active
        onTriggered: widget.open = true
    }
    Timer {
        interval: widget.t.island.collapseDelayMs
        running: !hover.hovered && widget.open && !widget.busy && !widget.host.sendMenuOpen
        onTriggered: widget.open = false
    }
    onActiveChanged: if (!active) open = false
    onPanelChanged: open = false

    // Tamanho que a forma quer: nada, o dente, ou o painel.
    readonly property real nub: frameT + 36
    readonly property real pad: 14
    readonly property real layoutWidth: 440
    readonly property real contentW: content.item ? Math.max(200, content.item.implicitWidth > 0 ? content.item.implicitWidth : 300) : 300
    readonly property real contentH: content.item ? Math.max(60, content.item.implicitHeight) : 120
    readonly property real cardW: Math.min(host.width * 0.5, contentW + bandX + 2 * pad)
    readonly property real cardH: Math.min(host.height * 0.7, contentH + bandY + 2 * pad)
    readonly property real targetW: !active ? 0 : open ? cardW : nub
    readonly property real targetH: !active ? 0 : open ? cardH : nub
    property real sw: targetW
    property real sh: targetH
    Behavior on sw { SpringAnimation { spring: widget.t.anim.spring.spring; damping: widget.t.anim.spring.damping; mass: widget.t.anim.spring.mass; epsilon: widget.t.anim.spring.epsilon } }
    Behavior on sh { SpringAnimation { spring: widget.t.anim.spring.spring; damping: widget.t.anim.spring.damping; mass: widget.t.anim.spring.mass; epsilon: widget.t.anim.spring.epsilon } }

    // Caixa no canto, na janela.
    function boxFor(w, h) {
        return Qt.rect(ax < 0 ? 0 : ax > 0 ? host.width - w : (host.width - w) / 2,
                       ay < 0 ? 0 : ay > 0 ? host.height - h : (host.height - h) / 2, w, h)
    }
    readonly property rect box: boxFor(sw, sh)
    // Para o shader: passa das duas bordas que toca, escondendo os cantos.
    readonly property vector4d shape: {
        if (!visible)
            return Qt.vector4d(0, 0, 0, 0)
        const b = box, r = t.island.radius
        // Passa só das bordas que toca, escondendo os cantos daquele lado.
        return Qt.vector4d(b.x - (ax < 0 ? r : 0), b.y - (ay < 0 ? r : 0),
                           b.width + (ax !== 0 ? r : 0), b.height + (ay !== 0 ? r : 0))
    }
    // Curva de encaixe que encolhe junto (pequeno, não incha a moldura).
    readonly property real smoothing: Math.min(t.frame.smoothing, Math.max(0, Math.min(sw, sh) - frameT))
    // Área de clique: onde a forma vai parar, com folga para a curva.
    readonly property rect maskRect: {
        if (!active && !visible)
            return Qt.rect(0, 0, 0, 0)
        const b = boxFor(Math.max(sw, targetW), Math.max(sh, targetH))
        const p = t.frame.smoothing
        return Qt.rect(b.x - p, b.y - p, b.width + 2 * p, b.height + 2 * p)
    }

    x: box.x
    y: box.y
    width: box.width
    height: box.height
    visible: sw > 1 && sh > 1
    clip: true

    HoverHandler { id: hover }
    // Clique no dente abre; botão direito em qualquer lugar: mover / voltar.
    TapHandler {
        acceptedButtons: Qt.LeftButton
        enabled: !widget.open
        onTapped: widget.open = true
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: (point) => {
            const g = widget.mapToGlobal(point.position.x, point.position.y)
            widget.host.openSendMenu(widget.panel, g.x, g.y)
        }
    }

    // Parte de dentro, fora da faixa da moldura.
    Item {
        id: inner
        x: widget.ax < 0 ? widget.frameT : 0
        y: widget.ay < 0 ? widget.frameT : 0
        width: parent.width - widget.bandX
        height: parent.height - widget.bandY

        // Recolhido: o ícone do painel no meio do dente.
        Item {
            anchors.centerIn: parent
            width: 22
            height: 22
            opacity: widget.open ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 140 } }

            // Mídia: a capa; sem capa, a nota.
            Image {
                anchors.fill: parent
                visible: widget.panel === "media" && Media.cover !== ""
                source: visible ? Media.cover : ""
                fillMode: Image.PreserveAspectCrop
                smooth: true
                mipmap: true
            }
            // Calendário: o dia do mês.
            Text {
                anchors.centerIn: parent
                visible: widget.panel === "calendar"
                text: Qt.formatDate(new Date(), "d")
                color: widget.text.primary
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }
            Text {
                anchors.centerIn: parent
                visible: !(widget.panel === "media" && Media.cover !== "") && widget.panel !== "calendar"
                text: widget.panel === "claude" ? "✻" : (widget.host.panelGlyphs[widget.panel] || "")
                font.family: widget.panel === "claude" ? undefined : "Segoe Fluent Icons"
                font.pixelSize: widget.panel === "claude" ? 15 : 14
                color: widget.panel === "claude" ? "#d97757"
                     : widget.panel === "media" ? widget.host.soundColor : widget.text.secondary
            }
            // Notificações não vistas: o ponto vermelho.
            Rectangle {
                visible: widget.panel === "notifications" && Notifications.unread > 0
                x: parent.width - 6
                y: -1
                width: 7
                height: 7
                radius: 3.5
                color: "#ff4730"
            }
        }

        // Aberto: o painel, preso ao canto de dentro. Só existe aberto.
        Loader {
            id: content
            active: widget.open || widget.sw > widget.nub + 4
            x: widget.ax < 0 ? widget.pad : widget.ax > 0 ? parent.width - width - widget.pad : (parent.width - width) / 2
            y: widget.ay < 0 ? widget.pad : widget.ay > 0 ? parent.height - height - widget.pad : (parent.height - height) / 2
            width: widget.contentW
            height: widget.contentH
            opacity: widget.open && widget.sw > widget.cardW * 0.85 ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            sourceComponent: widget.panel === "media" ? mediaPanel
                           : widget.panel === "claude" ? claudePanel
                           : widget.panel === "notifications" ? notificationsPanel
                           : widget.panel === "tray" ? trayPanel
                           : widget.panel === "calendar" ? calendarPanel
                           : widget.panel === "power" ? powerPanel
                           : widget.panel === "controls" ? controlsPanel : null
        }
    }

    Component { id: mediaPanel; MediaCard { tokens: widget.t; width: 300; color: "transparent" } }
    Component { id: claudePanel; ClaudeTab { tokens: widget.t; layoutWidth: widget.layoutWidth; onDone: widget.open = false } }
    Component {
        id: notificationsPanel
        NotificationsTab { tokens: widget.t; layoutWidth: widget.layoutWidth; maxHeight: widget.host.height * 0.6; onDone: widget.open = false }
    }
    Component { id: trayPanel; TrayTab { tokens: widget.t; layoutWidth: widget.layoutWidth; onDone: widget.open = false } }
    Component { id: calendarPanel; CalendarTab { tokens: widget.t; layoutWidth: widget.layoutWidth } }
    Component { id: powerPanel; PowerTab { tokens: widget.t; layoutWidth: widget.layoutWidth; onDone: widget.open = false } }
    Component { id: controlsPanel; ControlsTab { tokens: widget.t; layoutWidth: widget.layoutWidth; onDone: widget.open = false } }
}
