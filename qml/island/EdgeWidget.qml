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
    readonly property bool active: shown.length > 0 && host.visible && !host.fleeing && !fleeing && !Account.locked
    // Alt com o mouse em cima (IslandWindow): some e deixa clicar no que está
    // atrás; soltar o Alt traz de volta, recolhido. fleeArea: onde estava aberto.
    property bool fleeing: false
    property rect fleeArea
    // O recorte de clique também corta o desenho: espera encolher antes.
    property bool fleeMasked: false
    onFleeingChanged: { fleeMasked = false; if (fleeing) fleeMaskTimer.restart() }
    Timer { id: fleeMaskTimer; interval: 280; onTriggered: widget.fleeMasked = true }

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
    readonly property bool contentHovered: contentHover.hovered
    property bool contentHoverArmed: false
    property bool hoverOpenSuppressed: false
    property bool trayMenuClosePending: false
    // Arrumação (IslandWindow.arrange): os botões redondos e, o resto, em
    // linhas; na mesma linha, um ao lado do outro.
    readonly property var buttonPanels: shown.filter(p => host.buttonList.indexOf(p) >= 0)
    readonly property var rows: {
        const out = []
        for (const p of shown) {
            if (host.buttonList.indexOf(p) >= 0)
                continue
            if (out.length > 0 && host.besideList.indexOf(p) >= 0)
                out[out.length - 1].push(p)
            else
                out.push([p])
        }
        return out
    }
    // Painel aberto pelo botão (um de cada vez, embaixo dos botões).
    property string openButton: ""
    onOpenChanged: if (!open) { openButton = ""; contentHoverArmed = false; trayMenuClosePending = false }
    onContentHoveredChanged: if (contentHovered) contentHoverArmed = true

    // Os painéis carregados agora (PanelSlot se registra).
    property var slots: []
    // Algum painel ocupado (menu da bandeja aberto...) ou arrastando: não recolhe.
    readonly property bool busy: dragging !== "" || slots.some(l => l.item && l.item.busy === true)
    // Algum painel digitando (Notas): a janela precisa do teclado.
    readonly property bool wantsKeyboard: slots.some(l => l.item && l.item.wantsKeyboard === true)
    function focusInput() {
        for (const l of slots)
            if (l.item && l.item.wantsKeyboard === true && l.item.focusInput)
                l.item.focusInput()
    }

    // Arrastar: o painel (pela alça) ou o botão. drop = { target, zone }:
    // zone "left"/"right" (ao lado de target), "top"/"bottom" (linha nova),
    // "buttons" (vira botão) ou "end" (linha nova no fim).
    property string dragging: ""
    property var drop: null
    property point dragPos: Qt.point(0, 0)
    function dragTo(item, x, y) {
        const p = item.mapToItem(overlay, x, y)
        dragPos = p
        if (buttonBar.visible) {
            const b = buttonBar.mapToItem(overlay, 0, 0)
            if (p.y < b.y + buttonBar.height + widget.gap / 2) {
                drop = { target: "", zone: "buttons" }
                return
            }
        }
        for (const l of slots) {
            if (l.inBar || l.name === dragging)
                continue
            const o = l.mapToItem(overlay, 0, 0)
            const lx = p.x - o.x, ly = p.y - o.y
            if (lx < 0 || ly < 0 || lx > l.width || ly > l.height)
                continue
            const d = { left: lx, right: l.width - lx, top: ly, bottom: l.height - ly }
            let zone = "left"
            for (const k in d)
                if (d[k] < d[zone])
                    zone = k
            drop = { target: l.name, zone: zone }
            return
        }
        drop = p.y > overlay.height - widget.gap ? { target: "", zone: "end" } : null
    }
    function endDrag() {
        const p = dragging, d = drop
        dragging = ""
        drop = null
        if (!p || !d || d.target === p)
            return
        const rows = widget.rows.map(r => r.filter(x => x !== p)).filter(r => r.length > 0)
        const buttons = buttonPanels.filter(x => x !== p)
        if (d.zone === "buttons") {
            buttons.push(p)
        } else if (d.zone === "end") {
            rows.push([p])
        } else {
            const ri = rows.findIndex(r => r.indexOf(d.target) >= 0)
            if (ri < 0)
                return
            const ci = rows[ri].indexOf(d.target)
            if (d.zone === "left")
                rows[ri].splice(ci, 0, p)
            else if (d.zone === "right")
                rows[ri].splice(ci + 1, 0, p)
            else
                rows.splice(d.zone === "top" ? ri : ri + 1, 0, [p])
        }
        if (openButton === p)
            openButton = ""
        host.arrange(corner, rows, buttons)
    }
    // Onde a linha de "vai para aqui" aparece (no overlay).
    readonly property rect dropRect: {
        if (!drop)
            return Qt.rect(0, 0, 0, 0)
        if (drop.zone === "buttons") {
            const b = buttonBar.mapToItem(overlay, 0, 0)
            return Qt.rect(b.x - 4, b.y - 4, buttonBar.width + 8, buttonBar.height + 8)
        }
        if (drop.zone === "end")
            return Qt.rect(0, overlay.height + widget.gap / 2 - 1, overlay.width, 3)
        const l = slots.find(x => !x.inBar && x.name === drop.target)
        if (!l)
            return Qt.rect(0, 0, 0, 0)
        const o = l.mapToItem(overlay, 0, 0), g = widget.gap / 2
        return drop.zone === "left" ? Qt.rect(o.x - g - 1, o.y, 3, l.height)
             : drop.zone === "right" ? Qt.rect(o.x + l.width + g - 2, o.y, 3, l.height)
             : drop.zone === "top" ? Qt.rect(0, o.y - g - 1, overlay.width, 3)
             : Qt.rect(0, o.y + l.height + g - 2, overlay.width, 3)
    }
    // Mostra o painel (a janela de tela cheia minimizou de volta para cá).
    function show() {
        if (!active)
            return
        hoverOpenSuppressed = false
        open = true
        held = true
    }
    // Abrir com clique (Config > Ilha > Abrir com), como a ilha: o mouse
    // na borda só acende o traço; o clique abre.
    readonly property bool openOnHover: (Config.shell.island || {}).mode !== "click"
    // Um pouco mais demorado que a ilha: passar pela borda a caminho de outra
    // coisa (a barra de rolagem, um botão no canto) não abre.
    Timer {
        interval: Math.max(widget.t.island.hoverDelayMs, 220)
        running: widget.openOnHover && widget.hovered && !widget.open && !widget.hoverOpenSuppressed && widget.active
        onTriggered: widget.open = true
    }
    Timer {
        interval: widget.t.island.collapseDelayMs
        running: widget.open && (!widget.hovered || (widget.contentHoverArmed && !widget.contentHovered))
                 && !widget.busy && !widget.host.sendMenuOpen && !revealHold.running && !widget.held
        onTriggered: {
            widget.hoverOpenSuppressed = widget.hovered
            widget.open = false
        }
    }
    Connections {
        target: Tray
        function onMenuOpenChanged() {
            if (Tray.menuOpen) {
                if (widget.open && widget.has("tray"))
                    widget.trayMenuClosePending = true
            } else if (widget.trayMenuClosePending) {
                widget.trayMenuClosePending = false
                widget.held = false
                widget.hoverOpenSuppressed = widget.hovered
                widget.open = false
            }
        }
    }
    // Aberto por clique fora daqui (a bolha do som, a Tama vermelha): o
    // mouse ainda está longe, então não fecha por "saiu" até ele passar pelo
    // painel; se não vier, fecha sozinho depois de um tempo.
    property bool held: false
    onHoveredChanged: {
        if (hovered)
            held = false
        else
            hoverOpenSuppressed = false
    }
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
        hoverOpenSuppressed = false
        open = true
        held = true
    }
    // Acabou de chegar aqui: abre um pouco para mostrar onde ficou.
    function reveal() {
        if (!active)
            return
        hoverOpenSuppressed = false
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
    readonly property real cardW: Math.min(host.width * 0.8, contentW + bandX + 2 * pad)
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
    // Trecho da borda que abre: no canto, um quadradinho que cobre o traço
    // da curva; no meio de uma lateral, um pedaço da faixa. Quase só a
    // faixa: antes ia bem para dentro da tela e abria sem o mouse chegar.
    readonly property real hotLong: 96
    readonly property real hotDeep: frameT + 2
    readonly property rect hot: corner.indexOf("-") > 0
        ? boxFor(frameT + 12, frameT + 12)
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
        if (!active && !(fleeing && !fleeMasked))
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
        onTapped: {
            widget.hoverOpenSuppressed = false
            widget.open = true
        }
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
    // Áreas de trabalho na frente: o número da atual no lugar do traço.
    readonly property bool deskMark: panel === "desktops" && !isCorner && Desktops.current >= 0
    Text {
        visible: widget.deskMark && opacity > 0
        readonly property real cx: widget.ax < 0 ? Math.max(3, widget.bandX / 2) : widget.ax > 0 ? widget.host.width - Math.max(3, widget.bandX / 2) : widget.host.width / 2
        readonly property real cy: widget.ay < 0 ? Math.max(3, widget.bandY / 2) : widget.ay > 0 ? widget.host.height - Math.max(3, widget.bandY / 2) : widget.host.height / 2
        x: cx - width / 2 - widget.x
        y: cy - height / 2 - widget.y
        text: Desktops.current + 1
        color: widget.hovered ? widget.text.accent : Qt.alpha(widget.text.primary, 0.6)
        font.pixelSize: Math.max(8, Math.min(11, widget.frameT))
        font.weight: Font.DemiBold
        opacity: widget.markOpacity
        Behavior on opacity { NumberAnimation { duration: 140 } }
    }
    Rectangle {
        visible: !widget.isCorner && !widget.deskMark && opacity > 0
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
        HoverHandler { id: contentHover }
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
                // Os botões redondos (com um painel solto vira "solte aqui").
                Row {
                    id: buttonBar
                    x: (column.width - width) / 2
                    spacing: 8
                    visible: widget.buttonPanels.length > 0 || (widget.dragging !== "" && widget.buttonPanels.indexOf(widget.dragging) < 0)
                    height: 30
                    Repeater {
                        model: widget.buttonPanels
                        delegate: Rectangle {
                            id: btn
                            required property string modelData
                            readonly property bool current: widget.openButton === modelData
                            width: 30
                            height: 30
                            radius: 15
                            opacity: widget.dragging === modelData ? 0.4 : 1
                            color: current ? Qt.alpha(modelData === "claude" ? "#d97757" : widget.text.accent, 0.18)
                                 : btnArea.containsMouse ? Qt.alpha(widget.text.primary, 0.1) : Qt.alpha(widget.text.primary, 0.05)
                            Text {
                                anchors.centerIn: parent
                                text: btn.modelData === "claude" ? "\u273B" : (widget.host.panelGlyphs[btn.modelData] || "")
                                font.family: btn.modelData === "claude" ? "" : "Segoe Fluent Icons"
                                font.pixelSize: 13
                                color: btn.modelData === "claude" ? "#d97757"
                                     : btn.current || btnArea.containsMouse ? widget.text.accent : widget.text.secondary
                            }
                            // Clique abre o painel embaixo; arrastando, muda de lugar.
                            MouseArea {
                                id: btnArea
                                anchors.fill: parent
                                hoverEnabled: true
                                preventStealing: true
                                cursorShape: widget.dragging === btn.modelData ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                property point start
                                onPressed: mouse => start = Qt.point(mouse.x, mouse.y)
                                onPositionChanged: mouse => {
                                    if (!pressed || mouse.buttons !== Qt.LeftButton)
                                        return
                                    if (widget.dragging === "" && Math.hypot(mouse.x - start.x, mouse.y - start.y) > 6)
                                        widget.dragging = btn.modelData
                                    if (widget.dragging === btn.modelData)
                                        widget.dragTo(btnArea, mouse.x, mouse.y)
                                }
                                onReleased: mouse => {
                                    if (widget.dragging === btn.modelData)
                                        widget.endDrag()
                                    else if (mouse.button === Qt.RightButton) {
                                        const g = btnArea.mapToGlobal(mouse.x, mouse.y)
                                        widget.host.openSendMenu(btn.modelData, g.x, g.y)
                                    } else
                                        widget.openButton = btn.current ? "" : btn.modelData
                                }
                            }
                            IconTip { text: widget.host.panelNames[btn.modelData] || ""; hovered: btnArea.containsMouse && widget.dragging === ""; tokens: widget.t }
                        }
                    }
                    // Lugar para soltar quando ainda não há botões.
                    Rectangle {
                        visible: widget.buttonPanels.length === 0
                        width: dropHint.implicitWidth + 24
                        height: 30
                        radius: 15
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.alpha(widget.text.primary, 0.25)
                        Text {
                            id: dropHint
                            anchors.centerIn: parent
                            text: qsTr("Solte aqui para virar botão")
                            color: widget.text.secondary
                            font.pixelSize: 11
                        }
                    }
                }
                // O painel aberto pelo botão.
                PanelSlot {
                    w: widget
                    x: (column.width - width) / 2
                    visible: widget.openButton !== ""
                    name: widget.openButton
                    inBar: true
                }
                Repeater {
                    model: widget.rows
                    delegate: Item {
                        id: rowItem
                        required property var modelData
                        required property int index
                        // Mais estreita que a coluna (a Bandeja...): no meio.
                        x: (column.width - width) / 2
                        width: rowLine.width
                        height: rowLine.height
                        // Entre uma linha e a próxima, uma linha fina.
                        Rectangle {
                            visible: rowItem.index > 0 || buttonBar.visible || widget.openButton !== ""
                            x: -rowItem.x
                            y: -widget.gap / 2
                            width: column.width
                            height: 1
                            color: Qt.alpha(widget.text.primary, 0.08)
                        }
                        Row {
                            id: rowLine
                            spacing: widget.gap
                            Repeater {
                            model: rowItem.modelData
                            delegate: PanelSlot {
                                required property string modelData
                                required property int index
                                w: widget
                                name: modelData
                                // Entre dois lado a lado, uma linha fina em pé.
                                Rectangle {
                                    visible: parent.index > 0
                                    x: -widget.gap / 2
                                    width: 1
                                    height: rowItem.height
                                    color: Qt.alpha(widget.text.primary, 0.08)
                                }
                            }
                            }
                        }
                    }
                }
            }
            // Por cima da coluna: onde o arrastado vai cair e o nome dele no mouse.
            Item {
                id: overlay
                x: column.x
                y: column.y
                width: column.width
                height: column.height
                visible: widget.dragging !== ""
                Rectangle {
                    readonly property rect r: widget.dropRect
                    x: r.x
                    y: r.y
                    width: r.width
                    height: r.height
                    visible: r.width > 0
                    radius: widget.drop && widget.drop.zone === "buttons" ? 19 : 1.5
                    color: widget.drop && widget.drop.zone === "buttons" ? Qt.alpha(widget.text.accent, 0.12) : widget.text.accent
                    border.width: widget.drop && widget.drop.zone === "buttons" ? 1 : 0
                    border.color: widget.text.accent
                }
                Rectangle {
                    x: widget.dragPos.x + 12
                    y: widget.dragPos.y + 8
                    width: ghost.implicitWidth + 20
                    height: 24
                    radius: 12
                    color: widget.text.accent
                    Text {
                        id: ghost
                        anchors.centerIn: parent
                        text: widget.host.panelNames[widget.dragging] || ""
                        color: widget.text.onAccent
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }

    // Um painel carregado (na linha ou embaixo dos botões). Na linha, uma
    // alça no respiro de cima arrasta ele para outro lugar.
    component PanelSlot: Loader {
        id: slot
        // Componente em linha não enxerga os ids do arquivo: o widget vem por aqui.
        required property var w
        property string name: ""
        // O painel aberto pelo botão (não arrasta por aqui; o botão arrasta).
        property bool inBar: false
        active: name !== "" && (w.open || w.sw > 4)
        width: item ? (item.implicitWidth > 0 ? item.implicitWidth : 300) : 0
        height: item ? Math.max(40, item.implicitHeight) : 0
        opacity: w.dragging === name && !inBar ? 0.35 : 1
        onStatusChanged: if (status === Loader.Error) console.warn("painel da borda não carregou:", name)
        sourceComponent: w.componentFor(name)
        Component.onCompleted: w.slots = w.slots.concat([slot])
        Component.onDestruction: w.slots = w.slots.filter(x => x !== slot)
        HoverHandler { id: slotHover }
        // Botão direito num painel: o menu dele.
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: (point) => {
                const g = slot.mapToGlobal(point.position.x, point.position.y)
                w.host.openSendMenu(slot.name, g.x, g.y)
            }
        }
        // A alça: um tracinho no meio do respiro de cima.
        MouseArea {
            id: grip
            visible: !slot.inBar && slot.item !== null
            x: (slot.width - width) / 2
            y: -w.gap / 2 - height / 2 - 1
            width: 44
            height: 12
            hoverEnabled: true
            preventStealing: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: mouse => w.dragging = slot.name
            onPositionChanged: mouse => { if (pressed) w.dragTo(grip, mouse.x, mouse.y) }
            onReleased: w.endDrag()
            onCanceled: { w.dragging = ""; w.drop = null }
            Rectangle {
                anchors.centerIn: parent
                width: grip.containsMouse || grip.pressed ? 32 : 22
                height: 4
                radius: 2
                color: grip.containsMouse || grip.pressed ? w.text.accent : Qt.alpha(w.text.primary, 0.3)
                opacity: slotHover.hovered || grip.containsMouse || grip.pressed ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 120 } }
                Behavior on width { NumberAnimation { duration: 120 } }
            }
            IconTip { text: qsTr("Arraste para mudar de lugar"); hovered: grip.containsMouse && !grip.pressed; tokens: w.t }
        }
    }
    function componentFor(name) {
        return name === "media" ? mediaPanel
             : name === "claude" ? claudePanel
             : name === "notifications" ? notificationsPanel
             : name === "tray" ? trayPanel
             : name === "calendar" ? calendarPanel
             : name === "power" ? powerPanel
             : name === "controls" ? controlsPanel
             : name === "notes" ? notesPanel
             : name === "desktops" ? desktopsPanel : null
    }

    Component { id: mediaPanel; MediaCard { tokens: widget.t; implicitWidth: 380; color: "transparent" } }
    Component { id: claudePanel; ClaudeTab { tokens: widget.t; layoutWidth: widget.layoutWidth; maxHeight: widget.host.height * 0.6; onDone: widget.open = false } }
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
            // Larga como na ilha (pastas, lista e nota lado a lado) em
            // qualquer lugar da borda; numa tela estreita, uma coluna por vez.
            layoutWidth: Math.min(880, widget.host.width * 0.8 - 2 * widget.pad - widget.bandX)
            mode: "widget"
            maxHeight: widget.host.height * 0.6
            onPopOut: path => {
                widget.open = false
                widget.host.openNotesWindow(path, widget.corner)
            }
        }
    }
    Component { id: desktopsPanel; DesktopsTab { tokens: widget.t; layoutWidth: widget.layoutWidth; onDone: widget.open = false } }
    Component { id: controlsPanel; ControlsTab { tokens: widget.t; layoutWidth: widget.layoutWidth; onDone: widget.open = false } }
}
