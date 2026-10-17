import QtQuick
import Tamashi

// Um lugar da borda da tela (os 4 cantos ou o meio de cada lateral) com um
// painel da ilha desacoplado (Mídia, Claude, Notificações, Bandeja,
// Calendário, Energia, Controles). Recolhido não ocupa nada: só um traço
// curto dentro da faixa da moldura, que acende com o mouse (vermelho com
// notificação não vista, na cor do som com música). Mouse naquele trecho da
// borda (ou clique) e o painel cresce de dentro da moldura, na mesma mola da
// ilha. Botão direito: mover ou voltar para a ilha. A forma é desenhada pelo
// shader da moldura (shape); este item põe o conteúdo e pega o mouse.
Item {
    id: widget

    required property var host
    // Um canto ("top-left"...) ou o meio de uma lateral ("top", "left"...).
    required property string corner
    // Painel neste lugar ("" = nenhum).
    // Painéis neste lugar, empilhados (um embaixo do outro ao abrir).
    property var panels: []
    // Os que aparecem agora (a mídia só com algo tocando ou pausado).
    readonly property var shown: panels.filter(p => p !== "media" || Media.available)
    readonly property string panel: shown.length > 0 ? shown[0] : ""
    function has(p) {
        return shown.indexOf(p) >= 0
    }
    readonly property bool active: shown.length > 0 && host.visible && !host.fleeing && !Account.locked

    readonly property var t: host.t
    readonly property var text: t.text
    // Alinhamento em cada eixo: -1 início, 0 meio, 1 fim (como a ilha).
    readonly property int ax: corner.endsWith("left") ? -1 : corner.endsWith("right") ? 1 : 0
    readonly property int ay: corner.startsWith("top") ? -1 : corner.startsWith("bottom") ? 1 : 0
    readonly property real frameT: t.frame.thickness
    // Faixa da moldura em cada eixo (só dos lados que toca, e se aquele lado
    // tem moldura: Config > Moldura).
    readonly property real bandX: floating ? 0 : ax < 0 ? host.sideT("left") : ax > 0 ? host.sideT("right") : 0
    readonly property real bandY: floating ? 0 : ay < 0 ? host.sideT("top") : ay > 0 ? host.sideT("bottom") : 0
    // Ilha solta (Config > Aparência > Estilo): o painel também fica solto,
    // no mesmo vão da moldura que a ilha, com os quatro cantos redondos e
    // sem a curva de encaixe; presa, ele cresce de dentro da moldura.
    readonly property bool floating: host.floating
    readonly property real floatGap: host.floatGap

    // Aberto com o mouse no trecho da borda (mesmo atraso da ilha); fica
    // aberto enquanto o painel estiver ocupado (menu da bandeja aberto...).
    property bool open: false
    readonly property bool hovered: hover.hovered
    // Algum painel ocupado (menu da bandeja aberto...): não recolhe.
    readonly property bool busy: {
        for (let i = 0; i < stack.count; ++i) {
            const l = stack.itemAt(i)
            if (l && l.item && l.item.busy === true)
                return true
        }
        return false
    }
    // Algum painel digitando (Notas): a janela precisa do teclado.
    readonly property bool wantsKeyboard: {
        for (let i = 0; i < stack.count; ++i) {
            const l = stack.itemAt(i)
            if (l && l.item && l.item.wantsKeyboard === true)
                return true
        }
        return false
    }
    function focusInput() {
        for (let i = 0; i < stack.count; ++i) {
            const l = stack.itemAt(i)
            if (l && l.item && l.item.wantsKeyboard === true && l.item.focusInput)
                l.item.focusInput()
        }
    }
    // Mostra o painel (a janela de tela cheia minimizou de volta para cá).
    function show() {
        if (!active)
            return
        open = true
        held = true
    }
    Timer {
        interval: widget.t.island.hoverDelayMs
        running: widget.hovered && !widget.open && widget.active
        onTriggered: widget.open = true
    }
    Timer {
        interval: widget.t.island.collapseDelayMs
        running: !widget.hovered && widget.open && !widget.busy && !widget.host.sendMenuOpen && !revealHold.running && !widget.held
        onTriggered: widget.open = false
    }
    // Aberto por clique fora daqui (a bolha do som, a Tama vermelha): o
    // mouse ainda está longe, então não fecha por "saiu" até ele passar pelo
    // painel; se não vier, fecha sozinho depois de um tempo.
    property bool held: false
    onHoveredChanged: if (hovered) held = false
    Timer { id: heldTimeout; interval: 8000; running: widget.held; onTriggered: widget.held = false }
    // Clique numa bolha: abre (e segura) ou, já aberto, fecha.
    function toggleFromOutside() {
        if (!active)
            return
        if (open) {
            open = false
            held = false
            return
        }
        open = true
        held = true
    }
    // Acabou de chegar aqui: abre um pouco para mostrar onde ficou.
    function reveal() {
        if (!active)
            return
        open = true
        revealHold.restart()
    }
    Timer { id: revealHold; interval: 2200 }
    onActiveChanged: if (!active) { open = false; held = false }


    // Tamanho que a forma quer: nada (recolhido) ou o painel.
    readonly property real pad: 14
    readonly property real layoutWidth: 440
    // Empilhados: a largura do mais largo, a altura de todos com o respiro.
    readonly property real gap: 16
    // Pelo tamanho da coluna dos painéis (cada um no tamanho que pede).
    readonly property real contentW: Math.max(200, column.implicitWidth)
    readonly property real contentH: column.implicitHeight > 0 ? column.implicitHeight : 120
    readonly property real cardW: Math.min(host.width * 0.5, contentW + bandX + 2 * pad)
    readonly property real cardH: Math.min(host.height * 0.7, contentH + bandY + 2 * pad)
    readonly property real targetW: active && open ? cardW : 0
    readonly property real targetH: active && open ? cardH : 0
    property real sw: targetW
    property real sh: targetH
    Behavior on sw { SpringAnimation { spring: widget.t.anim.spring.spring; damping: widget.t.anim.spring.damping; mass: widget.t.anim.spring.mass; epsilon: widget.t.anim.spring.epsilon } }
    Behavior on sh { SpringAnimation { spring: widget.t.anim.spring.spring; damping: widget.t.anim.spring.damping; mass: widget.t.anim.spring.mass; epsilon: widget.t.anim.spring.epsilon } }

    function boxFor(w, h, gap) {
        const g = gap === undefined ? 0 : gap
        return Qt.rect(ax < 0 ? g : ax > 0 ? host.width - w - g : (host.width - w) / 2,
                       ay < 0 ? g : ay > 0 ? host.height - h - g : (host.height - h) / 2, w, h)
    }
    // Caixa do painel, na janela.
    readonly property rect box: boxFor(sw, sh, floating ? floatGap : 0)
    // Trecho da borda que abre: no canto, um quadradinho; no meio de uma
    // lateral, um pedaço da faixa. Pouco além da faixa, para não roubar clique.
    readonly property real hotLong: 96
    readonly property real hotDeep: frameT + 6
    readonly property rect hot: corner.indexOf("-") > 0
        ? boxFor(frameT + 26, frameT + 26)
        : boxFor(ax !== 0 ? hotDeep : hotLong, ay !== 0 ? hotDeep : hotLong)
    // Para o shader: passa só das bordas que toca, escondendo os cantos.
    readonly property vector4d shape: {
        if (sw < 1 || sh < 1)
            return Qt.vector4d(0, 0, 0, 0)
        const b = box, r = t.island.radius
        if (floating)
            return Qt.vector4d(b.x, b.y, b.width, b.height)
        return Qt.vector4d(b.x - (ax < 0 ? r : 0), b.y - (ay < 0 ? r : 0),
                           b.width + (ax !== 0 ? r : 0), b.height + (ay !== 0 ? r : 0))
    }
    // Curva de encaixe que encolhe junto (pequeno, não incha a moldura).
    readonly property real smoothing: floating ? 0 : Math.min(t.frame.smoothing, Math.max(0, Math.min(sw, sh) - frameT))

    function union(a, b) {
        if (b.width <= 0 || b.height <= 0)
            return a
        const x0 = Math.min(a.x, b.x), y0 = Math.min(a.y, b.y)
        return Qt.rect(x0, y0, Math.max(a.x + a.width, b.x + b.width) - x0, Math.max(a.y + a.height, b.y + b.height) - y0)
    }
    // Área de clique: o trecho da borda e, aberto, onde o painel vai parar.
    readonly property rect maskRect: {
        if (!active)
            return Qt.rect(0, 0, 0, 0)
        const b = boxFor(Math.max(sw, targetW), Math.max(sh, targetH), floating ? floatGap : 0), p = t.frame.smoothing
        return union(hot, b.width > 0 ? Qt.rect(b.x - p, b.y - p, b.width + 2 * p, b.height + 2 * p) : Qt.rect(0, 0, 0, 0))
    }

    // O item cobre o trecho da borda e o painel (o mouse passa de um ao outro).
    readonly property rect area: union(hot, box)
    x: area.x
    y: area.y
    width: area.width
    height: area.height
    visible: active || sw > 1

    HoverHandler { id: hover }
    // Clique na borda abre; botão direito: mover / voltar.
    TapHandler {
        acceptedButtons: Qt.LeftButton
        enabled: !widget.open
        onTapped: widget.open = true
    }
    // Fechado: o menu do primeiro painel; aberto, cada painel tem o seu.
    TapHandler {
        acceptedButtons: Qt.RightButton
        enabled: !widget.open
        onTapped: (point) => {
            const g = widget.mapToGlobal(point.position.x, point.position.y)
            widget.host.openSendMenu(widget.panel, g.x, g.y)
        }
    }

    // Recolhido: um traço curto no meio da faixa da moldura. No meio de uma
    // lateral, reto; nos cantos, um arco que segue a curva da moldura.
    readonly property bool isCorner: corner.indexOf("-") > 0
    readonly property color markColor: has("notifications") && Notifications.unread > 0 ? "#ff4730"
        : has("media") && Media.playing ? host.soundColor
        : Qt.alpha(text.primary, hovered ? 0.55 : 0.22)
    readonly property real markThick: Math.max(2, Math.min(3, frameT * 0.3))
    readonly property real markOpacity: active && sw < 2 ? 1 : 0
    Rectangle {
        visible: !widget.isCorner && opacity > 0
        readonly property bool alongX: widget.ay !== 0
        property real len: widget.hovered ? 30 : 18
        Behavior on len { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        // Centro do traço na janela.
        readonly property real cx: widget.ax < 0 ? Math.max(3, widget.bandX / 2) : widget.ax > 0 ? widget.host.width - Math.max(3, widget.bandX / 2) : widget.host.width / 2
        readonly property real cy: widget.ay < 0 ? Math.max(3, widget.bandY / 2) : widget.ay > 0 ? widget.host.height - Math.max(3, widget.bandY / 2) : widget.host.height / 2
        x: cx - width / 2 - widget.x
        y: cy - height / 2 - widget.y
        width: alongX ? len : widget.markThick
        height: alongX ? widget.markThick : len
        radius: widget.markThick / 2
        color: widget.markColor
        opacity: widget.markOpacity
        Behavior on opacity { NumberAnimation { duration: 140 } }
        Behavior on color { ColorAnimation { duration: 160 } }
    }
    Canvas {
        id: arc
        visible: widget.isCorner && opacity > 0
        // Centro da curva da moldura naquele canto e raio no meio da faixa.
        readonly property real cr: widget.t.frame.radius
        readonly property real r: cr + widget.frameT / 2
        property real ext: widget.hovered ? 12 : 2
        Behavior on ext { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        readonly property real size: widget.frameT + cr + 16
        readonly property real wx: widget.ax < 0 ? 0 : widget.host.width - size
        readonly property real wy: widget.ay < 0 ? 0 : widget.host.height - size
        x: wx - widget.x
        y: wy - widget.y
        width: size
        height: size
        opacity: widget.markOpacity
        Behavior on opacity { NumberAnimation { duration: 140 } }
        property color stroke: widget.markColor
        Behavior on stroke { ColorAnimation { duration: 160 } }
        onStrokeChanged: requestPaint()
        onExtChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            // Centro da curva, em coordenadas do Canvas.
            const cx = widget.ax < 0 ? widget.frameT + cr : size - widget.frameT - cr
            const cy = widget.ay < 0 ? widget.frameT + cr : size - widget.frameT - cr
            // Ângulos (y para baixo): o quarto de volta do canto.
            const start = widget.ax < 0 ? (widget.ay < 0 ? Math.PI : Math.PI / 2) : (widget.ay < 0 ? Math.PI * 1.5 : 0)
            const end = start + Math.PI / 2
            const sx = widget.ax < 0 ? -1 : 1, sy = widget.ay < 0 ? -1 : 1
            ctx.lineWidth = widget.markThick
            ctx.lineCap = "round"
            ctx.strokeStyle = stroke
            ctx.beginPath()
            // Um pouco de reta antes e depois da curva, ao longo das bordas.
            const p0 = { x: cx + r * Math.cos(start), y: cy + r * Math.sin(start) }
            const p1 = { x: cx + r * Math.cos(end), y: cy + r * Math.sin(end) }
            const away0 = Math.abs(p0.x - cx) > Math.abs(p0.y - cy) ? { x: 0, y: -sy } : { x: -sx, y: 0 }
            const away1 = Math.abs(p1.x - cx) > Math.abs(p1.y - cy) ? { x: 0, y: -sy } : { x: -sx, y: 0 }
            ctx.moveTo(p0.x + away0.x * ext, p0.y + away0.y * ext)
            ctx.lineTo(p0.x, p0.y)
            ctx.arc(cx, cy, r, start, end, false)
            ctx.lineTo(p1.x + away1.x * ext, p1.y + away1.y * ext)
            ctx.stroke()
        }
    }

    // Aberto: o painel, preso à borda de dentro. Só existe aberto.
    Item {
        id: boxItem
        x: widget.box.x - widget.x
        y: widget.box.y - widget.y
        width: widget.box.width
        height: widget.box.height
        clip: true
        Item {
            id: inner
            x: widget.ax < 0 ? widget.bandX : 0
            y: widget.ay < 0 ? widget.bandY : 0
            // Tamanho final (não o da mola): o painel não se rearruma crescendo.
            width: widget.cardW - widget.bandX
            height: widget.cardH - widget.bandY
            Column {
                id: column
                x: widget.ax < 0 ? widget.pad : widget.ax > 0 ? parent.width - width - widget.pad : (parent.width - width) / 2
                y: widget.ay < 0 ? widget.pad : widget.ay > 0 ? parent.height - height - widget.pad : (parent.height - height) / 2
                spacing: widget.gap
                opacity: widget.open && widget.sw > widget.cardW * 0.85 ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Repeater {
                    id: stack
                    model: widget.shown
                    delegate: Loader {
                        required property string modelData
                        required property int index
                        active: widget.open || widget.sw > 4
                        width: item ? (item.implicitWidth > 0 ? item.implicitWidth : 300) : 0
                        height: item ? Math.max(40, item.implicitHeight) : 0
                        onStatusChanged: if (status === Loader.Error) console.warn("painel da borda não carregou:", modelData)
                        sourceComponent: modelData === "media" ? mediaPanel
                                       : modelData === "claude" ? claudePanel
                                       : modelData === "notifications" ? notificationsPanel
                                       : modelData === "tray" ? trayPanel
                                       : modelData === "calendar" ? calendarPanel
                                       : modelData === "power" ? powerPanel
                                       : modelData === "controls" ? controlsPanel
                                       : modelData === "notes" ? notesPanel : null
                        // Botão direito num painel da pilha: o menu dele.
                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            onTapped: (point) => {
                                const g = parent.mapToGlobal(point.position.x, point.position.y)
                                widget.host.openSendMenu(parent.modelData, g.x, g.y)
                            }
                        }
                        // Entre um painel e o próximo, uma linha fina.
                        Rectangle {
                            visible: parent.index > 0
                            y: -widget.gap / 2
                            width: column.width
                            height: 1
                            color: Qt.alpha(widget.text.primary, 0.08)
                        }
                    }
                }
            }
        }
    }

    Component { id: mediaPanel; MediaCard { tokens: widget.t; implicitWidth: 380; color: "transparent" } }
    Component { id: claudePanel; ClaudeTab { tokens: widget.t; layoutWidth: widget.layoutWidth; onDone: widget.open = false } }
    Component {
        id: notificationsPanel
        NotificationsTab { tokens: widget.t; layoutWidth: widget.layoutWidth; maxHeight: widget.host.height * 0.6; onDone: widget.open = false }
    }
    Component { id: trayPanel; TrayTab { tokens: widget.t; layoutWidth: widget.layoutWidth; onDone: widget.open = false } }
    Component { id: calendarPanel; CalendarTab { tokens: widget.t; layoutWidth: widget.layoutWidth } }
    Component { id: powerPanel; PowerTab { tokens: widget.t; layoutWidth: widget.layoutWidth; onDone: widget.open = false } }
    Component {
        id: notesPanel
        NotesTab {
            tokens: widget.t
            layoutWidth: 400
            mode: "widget"
            maxHeight: widget.host.height * 0.6
            onPopOut: path => {
                widget.open = false
                widget.host.openNotesWindow(path, widget.corner)
            }
        }
    }
    Component { id: controlsPanel; ControlsTab { tokens: widget.t; layoutWidth: widget.layoutWidth; onDone: widget.open = false } }
}
