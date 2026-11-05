pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Tamashi

// Uma dock (Main.qml cria uma por item de Docks.list): janela própria, sem
// moldura, sempre no topo e sem foco, na tela dela, do comprimento da dock
// (mais as curvas de encaixe) e da borda da tela até o lado de dentro dela.
// Mostra os apps dela (DockApps) em blocos. Esconde conforme o behavior,
// some com app em tela cheia na tela dela e se move arrastando o fundo.
Window {
    id: root

    required property string dockId
    // Cópia de uma dock "em todas as telas" (allScreens, Main.qml): a tela
    // desta cópia, que mostra só as janelas dela; "" = a dock normal.
    required property string copyScreen
    // Nome desta janela para a reserva e o trecho da borda (uma por cópia).
    readonly property string instanceKey: copyScreen !== "" ? dockId + "@" + copyScreen : dockId
    // Main.qml: as janelas das ilhas (soltar em cima da ilha, abrir a Config).
    property var family: null

    // Config desta dock (já normalizada pelo Docks); some da lista um pouco
    // antes da janela: até lá, o padrão.
    readonly property var cfg: Docks.list.find(d => d && d.id === dockId) || ({})
    // Arrastando a dock pelo fundo: a borda e o offset vêm do arraste até soltar.
    property bool moving: false
    property string dragEdge: "bottom"
    property real dragOffset: 0.5
    readonly property string edge: moving ? dragEdge : (cfg.edge || "bottom")
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property bool glued: cfg.attach !== "floating"
    readonly property bool floating: !glued
    readonly property string style: cfg.style || "frame"
    readonly property bool full: cfg.shape === "full"
    readonly property int iconSize: cfg.iconSize || 40
    readonly property real offset: moving ? dragOffset : (cfg.offset === undefined ? 0.5 : cfg.offset)
    readonly property string behavior: cfg.behavior || "maximized"
    // Posição travada: arrastar o fundo não move (o menu continua).
    readonly property bool locked: cfg.locked === true

    readonly property var t: Config.tokens
    // RimEffect lê o aro da ilha solta daqui.
    readonly property var islandCfg: Config.shell.island || {}

    // Tela pelo nome gravado; senão a principal; senão a primeira que houver.
    // A lista de telas pode vir com itens null (troca de monitor): pula.
    readonly property var targetScreen: {
        const ss = Qt.application.screens
        const named = n => ss.find(s => s && s.name === n) || null
        if (copyScreen !== "")
            return named(copyScreen)
        return (cfg.screen ? named(cfg.screen) : null) || named(Shell.primaryScreen) || ss.find(s => s) || null
    }
    screen: targetScreen

    // Lados com moldura (Config > Moldura): sem moldura, a faixa é 0.
    readonly property var frameSides: (Config.shell.frame || {}).sides || {}
    function sideOn(side) {
        return frameSides[side] !== false
    }
    function sideT(side) {
        return sideOn(side) ? t.frame.thickness : 0
    }
    readonly property real frameOpacity: t.frame.opacity === undefined ? 1 : t.frame.opacity

    // Cores do estilo: fundo, aro (transparente = sem) e texto/pontos. Cor com alfa no QML é #AARRGGBB.
    readonly property color fill: style === "dark" ? "#141416"
                                : style === "light" ? "#f4f4f6"
                                : style === "glass" ? "#8c1e1e22"
                                : Qt.alpha(t.frame.color, frameOpacity)
    readonly property color rimColor: style === "dark" ? "#1affffff"
                                    : style === "light" ? "#1a000000"
                                    : style === "glass" ? "#26ffffff" : "transparent"
    readonly property color fg: style === "light" ? "#1a1a1a"
                              : style === "frame" ? t.text.primary : "#ececf1"
    readonly property color accent: t.text.accent
    readonly property color danger: t.text.danger

    // Geometria, em px lógicos da tela. "Ao longo" = na direção da borda;
    // "fundo" = da borda para dentro.
    readonly property real depth: iconSize + 2 * 10
    readonly property real cell: iconSize + 12
    readonly property real pad: 10
    readonly property real radius: Math.min(t.island.radius, depth / 2)
    // Presa no estilo frame num lado com moldura: curvas de encaixe nas pontas
    // e, com a moldura opaca, a janela cobre a faixa (sem fresta entre as duas).
    readonly property bool notch: glued && style === "frame" && sideOn(edge)
    readonly property real fillet: notch ? Math.max(0, Math.min(t.frame.smoothing, depth - radius)) : 0
    readonly property real overlap: notch && frameOpacity >= 1 ? sideT(edge) : 0
    // Presa encosta na faixa da moldura; solta fica a frame.thickness + 8 da borda.
    readonly property real gap: glued ? sideT(edge) : t.frame.thickness + 8

    readonly property real screenLong: targetScreen ? (vertical ? targetScreen.height : targetScreen.width) : 0
    readonly property real screenDeep: targetScreen ? (vertical ? targetScreen.width : targetScreen.height) : 0
    // Entre os cantos da moldura.
    readonly property real limitStart: sideT(vertical ? "top" : "left") + t.frame.radius
    readonly property real limitEnd: screenLong - sideT(vertical ? "bottom" : "right") - t.frame.radius
    readonly property real usable: Math.max(depth, limitEnd - limitStart - 2 * fillet)
    // Widgets desta dock, depois dos apps (a mídia só com algo tocando ou
    // pausado), com um separador fino entre os dois quando há os dois.
    readonly property var widgetIds: Array.from(cfg.widgets || []).filter(p => p !== "media" || Media.available)
    // Dock só de widgets (apps: false): sem apps nem separador. A dock das
    // janelas sempre mostra os apps.
    readonly property bool isWindowsDock: Docks.windowsDock === dockId
    readonly property bool showApps: cfg.apps !== false || isWindowsDock
    readonly property int appCount: showApps ? apps.count : 0
    // Só de widgets e sem nenhum na config: um "+" que abre o "Adicionar
    // widget" (a mídia parada some da faixa, mas a dock não está vazia).
    readonly property bool emptyWidgets: !showApps && Array.from(cfg.widgets || []).length === 0
    readonly property real sepLong: appCount > 0 && widgetIds.length > 0 ? 13 : 0
    readonly property real stripLong: widgetIds.length * cell + sepLong
    readonly property real contentLong: Math.max(cell, appCount * cell + stripLong) + 2 * pad
    // Pílula: o tamanho dos apps; cheia: a borda toda.
    readonly property real bodyLong: full ? usable : Math.min(usable, Math.max(depth, contentLong))
    // Centro pelo offset, preso para a dock (e as curvas) caber entre os cantos.
    readonly property real center: {
        const want = limitStart + offset * (limitEnd - limitStart)
        const lo = limitStart + fillet + bodyLong / 2, hi = limitEnd - fillet - bodyLong / 2
        return hi < lo ? (lo + hi) / 2 : Math.max(lo, Math.min(hi, want))
    }

    // Janela: o corpo da dock e as curvas de encaixe dos dois lados, da borda
    // da tela até o lado de dentro do corpo (a faixa de hover da borda e o vão
    // da solta ficam dentro dela; o corpo continua no mesmo lugar).
    readonly property real winLong: bodyLong + 2 * fillet
    readonly property real winDeep: depth + gap
    readonly property real alongPos: Math.round(center - bodyLong / 2 - fillet)
    readonly property real acrossPos: edge === "bottom" || edge === "right" ? Math.round(screenDeep - winDeep) : 0
    readonly property real winX: (targetScreen ? targetScreen.virtualX : 0) + (vertical ? acrossPos : alongPos)
    readonly property real winY: (targetScreen ? targetScreen.virtualY : 0) + (vertical ? alongPos : acrossPos)
    x: winX
    y: winY
    width: Math.max(1, Math.round(vertical ? winDeep : winLong))
    height: Math.max(1, Math.round(vertical ? winLong : winDeep))

    // Corpo da dock dentro da janela (sem as curvas e a faixa): do lado de
    // dentro, a `gap` da borda da tela.
    readonly property real bodyAcross: edge === "top" || edge === "left" ? gap : 0
    readonly property rect bodyRect: vertical
        ? Qt.rect(bodyAcross, fillet, depth, bodyLong)
        : Qt.rect(fillet, bodyAcross, bodyLong, depth)
    // O mesmo na tela (o menu abre do lado de dentro dele).
    readonly property rect bodyGlobal: Qt.rect(winX + bodyRect.x, winY + bodyRect.y, bodyRect.width, bodyRect.height)
    // O que o fundo desenha: corpo, curvas e a faixa coberta (do lado da borda).
    readonly property real bgDeep: depth + overlap
    readonly property rect bgBox: {
        const inner = winDeep - bgDeep
        switch (edge) {
        case "top": return Qt.rect(0, inner, winLong, bgDeep)
        case "left": return Qt.rect(inner, 0, bgDeep, winLong)
        case "right": return Qt.rect(0, 0, bgDeep, winLong)
        default: return Qt.rect(0, 0, winLong, bgDeep)
        }
    }
    // Faixa de hover: o trecho da dock encostado na borda da tela, da
    // espessura da moldura (no mínimo 4 px, lado sem moldura).
    readonly property real stripDeep: Math.min(winDeep, Math.max(sideT(edge), 4))
    readonly property real stripAcross: edge === "bottom" || edge === "right" ? winDeep - stripDeep : 0
    readonly property rect stripRect: vertical
        ? Qt.rect(stripAcross, fillet, stripDeep, bodyLong)
        : Qt.rect(fillet, stripAcross, bodyLong, stripDeep)

    // App em tela cheia nesta tela: a dock sai de cena de vez (como a ilha).
    // Com a ilha por cima do jogo (atalho, Win, Alt+Tab), volta junto: o
    // Alt+Tab com dock de apps é sempre dela, em tela cheia também.
    readonly property bool fullscreenHere: targetScreen !== null && Shell.fullscreenScreen !== ""
                                           && Shell.fullscreenScreen === targetScreen.name && !Shell.overGame
    visible: targetScreen !== null && !fullscreenHere
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    title: "Tamashi Dock"

    // Comportamento: always fica à mostra; autohide esconde sempre;
    // maximized esconde com janela maximizada nesta tela. Escondida, o mouse
    // na faixa da borda traz de volta (após hoverDelayMs) e sair dela e da
    // dock esconde de novo (após collapseDelayMs).
    readonly property bool maximizedHere: targetScreen !== null && Docks.maximizedScreens.indexOf(targetScreen.name) >= 0
    readonly property bool hides: behavior === "autohide" || (behavior === "maximized" && maximizedHere)
    // Aberta pelo mouse (enquanto hides).
    property bool revealed: false
    // Mouse na dock: o hover da janela (na faixa, quando escondida) ou, já
    // aberta pelo mouse, o cursor dentro da janela (o vão da solta e a faixa
    // contam).
    property bool near: false
    // Escondida: o cursor na faixa, conferido pela posição. A faixa fica na
    // moldura, que a janela da ilha também pega; com a ilha por cima (abriu
    // pelo teclado, saiu de tela cheia) o hover da janela nunca chegava e a
    // dock só voltava pelo Win.
    property bool edgeNear: false
    readonly property bool hovered: hoverZone.hovered || near || edgeNear
    // A ilha desta tela aberta pelo teclado (Win, atalho, Win+Tab/Alt+Tab):
    // a dock escondida aparece junto até a ilha recolher. O count das janelas
    // refaz a busca quando uma ilha entra ou sai.
    readonly property bool islandKeyboard: {
        void (family && family.windows ? family.windows.count : 0)
        const here = targetScreen ? targetScreen.name : ""
        const w = (family ? family.windowList() : []).find(x => x && x.hasIsland && x.homeScreen === here)
        return !!w && w.keyboardOpen === true
    }
    // Segura à mostra: menus e popover abertos, arraste da dock ou de um
    // bloco, a ilha aberta pelo teclado, o Alt+Tab/Win+Tab nas docks.
    readonly property bool held: menuOpen || moving || dragItem !== null || popoverPanel !== "" || islandKeyboard || taskHeld
                                 || flashHeld
    // App desta dock começou a piscar: a dock escondida aparece uns segundos
    // com o bloco dele piscando, como a barra do Windows; depois volta a
    // esconder e o traço segue vermelho, pulsando devagar (alerting).
    property bool flashHeld: false
    Timer {
        id: flashHold
        interval: 4000
        onTriggered: root.flashHeld = false
    }
    Connections {
        target: root.apps
        property int last: 0
        function onFlashingChanged() {
            const grew = root.apps.flashingCount > last
            last = root.apps.flashingCount
            if (grew && root.showApps && root.hides && root.visible) {
                root.flashHeld = true
                flashHold.restart()
            }
        }
    }
    readonly property bool shown: !fleeing && (!hides || revealed || held)

    // Alt segurado com o mouse sobre a dock: ela some e deixa clicar no que
    // está atrás, como a ilha (IslandWindow). Soltar o Alt (ou tirar o mouse
    // da área onde estava) traz de volta. Menu, arraste e Alt+Tab seguram.
    property bool altHeld: false
    property bool fleeing: false
    property rect fleeArea
    readonly property bool canFlee: !menuOpen && !moving && dragItem === null && !taskHeld
    onFleeingChanged: if (fleeing) revealed = false
    onCanFleeChanged: if (!canFlee) fleeing = false
    Connections {
        target: Shell
        function onAltHeldChanged(held) {
            root.altHeld = held
            if (!held)
                root.fleeing = false
        }
    }
    Timer {
        interval: 50
        repeat: true
        running: root.altHeld && root.visible && root.canFlee
        onTriggered: {
            // O soltar do Alt se perdeu: solta aqui também (sem ilha nesta tela).
            if (Shell.releaseStuckAlt())
                return
            const c = Shell.cursorIn(root), b = root.bgBox, pad = 8
            const inside = root.shown && c.x >= b.x - pad && c.x <= b.x + b.width + pad
                           && c.y >= b.y - pad && c.y <= b.y + b.height + pad
            if (inside && !root.fleeing)
                root.fleeArea = Qt.rect(b.x - pad, b.y - pad, b.width + 2 * pad, b.height + 2 * pad)
            const a = root.fleeArea
            const inArea = c.x >= a.x && c.x <= a.x + a.width && c.y >= a.y && c.y <= a.y + a.height
            root.fleeing = inside || (root.fleeing && inArea)
        }
    }
    // Pedindo atenção: app desta dock piscando (FlashWindow) ou, com o widget
    // de Notificações nela, notificação não vista. Recolhida, o traço fica
    // vermelho e pulsa devagar; aberta, o bloco do app já pisca.
    readonly property bool alerting: (showApps && apps.flashingCount > 0)
                                     || (widgetIds.indexOf("notifications") >= 0 && Notifications.unread > 0)
    // Passou a esconder com o mouse em cima (maximizou com o mouse na dock): fica.
    onHidesChanged: revealed = hides && hovered
    onRevealedChanged: {
        if (!revealed) {
            near = false
        } else {
            edgeNear = false
            // Trazida pelo mouse: na frente da ilha (e das outras janelas no topo).
            Docks.raiseWindows()
        }
    }
    Timer {
        interval: 100
        repeat: true
        running: root.hides && !root.revealed && root.visible
        onRunningChanged: if (!running) root.edgeNear = false
        onTriggered: {
            const c = Shell.cursorIn(root), s = root.stripRect
            root.edgeNear = c.x >= s.x && c.y >= s.y && c.x < s.x + s.width && c.y < s.y + s.height
        }
    }

    HoverHandler {
        id: hoverZone
    }
    Timer {
        interval: root.t.island.hoverDelayMs
        running: root.hides && root.hovered && !root.revealed && root.visible && !root.fleeing
        onTriggered: root.revealed = true
    }
    Timer {
        interval: root.t.island.collapseDelayMs
        running: root.revealed && !root.hovered && !root.held
        onTriggered: root.revealed = false
    }
    Timer {
        interval: 50
        repeat: true
        triggeredOnStart: true
        running: root.revealed && root.visible
        onTriggered: {
            const c = Shell.cursorIn(root)
            root.near = c.x >= 0 && c.y >= 0 && c.x < root.width && c.y < root.height
        }
    }

    // Aparecer e esconder com a linguagem da ilha (IslandWindow: iw/ih e
    // contentT): o corpo cresce do traço da borda na mesma mola (anim.spring),
    // no comprimento e na profundidade, e os blocos entram depois, com o
    // atraso e o fade da ilha (anim.contentDelayMs/contentFadeMs); ao
    // esconder, os blocos somem rápido e o corpo encolhe de volta ao traço.
    // Mudar o tamanho à mostra (app abriu, ícones) anda na mesma mola.
    readonly property real markLong: Math.min(bodyLong, 28)
    property real liveLong: shown ? bodyLong : markLong
    property real liveDeep: shown ? depth : 0
    // Já fora: mudar a profundidade (ícones, presa/solta, moldura) só
    // acompanha, sem a mola trazer o corpo de volta à tela. O shown entra
    // aqui porque, ao mostrar, este binding pode rodar antes do
    // onShownChanged limpar o contentGone: a mola sempre anima a volta.
    Behavior on liveLong {
        enabled: root.shown || !root.contentGone
        SpringAnimation { id: longSpring; spring: root.t.anim.spring.spring; damping: root.t.anim.spring.damping; mass: root.t.anim.spring.mass; epsilon: root.t.anim.spring.epsilon; onRunningChanged: root.checkGone() }
    }
    Behavior on liveDeep {
        enabled: root.shown || !root.contentGone
        SpringAnimation { id: deepSpring; spring: root.t.anim.spring.spring; damping: root.t.anim.spring.damping; mass: root.t.anim.spring.mass; epsilon: root.t.anim.spring.epsilon; onRunningChanged: root.checkGone() }
    }
    // O corpo agora (na janela): centrado no trecho, crescendo a partir da borda.
    readonly property real liveD: Math.max(0, Math.min(liveDeep, depth + 8))
    readonly property real liveL: Math.max(0, liveLong)
    readonly property rect liveRect: {
        const b = bodyRect, inset = (bodyLong - liveL) / 2
        switch (edge) {
        case "top": return Qt.rect(b.x + inset, b.y, liveL, liveD)
        case "left": return Qt.rect(b.x, b.y + inset, liveD, liveL)
        case "right": return Qt.rect(b.x + depth - liveD, b.y + inset, liveD, liveL)
        default: return Qt.rect(b.x + inset, b.y + depth - liveD, liveL, liveD)
        }
    }
    // Os blocos, como o contentT da ilha: entram depois do atraso, saem rápido.
    property real contentT: shown ? 1 : 0
    Behavior on contentT {
        enabled: root.shown || !root.contentGone
        NumberAnimation {
            id: contentAnim
            duration: (root.shown ? root.t.anim.contentDelayMs + root.t.anim.contentFadeMs : 90) * root.t.anim.durationScale
            onRunningChanged: root.checkGone()
        }
    }
    readonly property real contentFade: {
        const s = t.anim.durationScale
        const total = (t.anim.contentDelayMs + t.anim.contentFadeMs) * s
        const ms = contentT * total
        const f = shown ? Math.max(0, Math.min(1, (ms - t.anim.contentDelayMs * s) / (t.anim.contentFadeMs * s))) : contentT
        // Nunca mais visível que o corpo é fundo: encolhendo, os blocos não
        // ficam soltos fora dele.
        return Math.min(f, depth > 0 ? liveD / depth : 1)
    }
    // Conteúdo fora da tela: liga quando a saída termina, desliga ao mostrar.
    // Guardado (e não calculado de slide/fade) para não piscar quando a
    // profundidade muda com a dock escondida.
    property bool contentGone: false
    function checkGone() {
        if (!shown && !longSpring.running && !deepSpring.running && !contentAnim.running)
            contentGone = true
    }
    onShownChanged: {
        if (shown)
            contentGone = false
        else
            Qt.callLater(checkGone)
        applyMask()
    }
    // Corpo no recorte (à mostra ou ainda saindo); senão só a faixa.
    readonly property bool solid: shown || !contentGone
    onSolidChanged: {
        applyMask()
        syncMark()
    }

    // Área de clique. À mostra: o desenho (corpo, curvas e faixa coberta; o
    // recorte também corta o desenho, então não pode ser menor que ele) e,
    // saindo, a faixa da borda. À mostra (sempre ou trazida pelo mouse) a
    // faixa da moldura sob ela fica livre para o resto; o mouse nela ainda
    // conta pelo near. Escondida: só a faixa.
    function applyMask() {
        if (!solid)
            Shell.setInputRegion(root, Qt.rect(0, 0, 0, 0), 0, stripRect, [])
        else
            Shell.setInputRegion(root, Qt.rect(0, 0, 0, 0), 0, bgBox, shown ? [] : [stripRect])
    }
    onWidthChanged: applyMask()
    onHeightChanged: applyMask()
    onBodyRectChanged: applyMask()
    onBgBoxChanged: applyMask()
    onStripRectChanged: applyMask()
    onStyleChanged: applyMask()
    onVisibleChanged: {
        if (visible) {
            applyMask()
        } else {
            // Saiu de cena (tela cheia): menus, popover e arraste junto.
            itemMenu.visible = false
            dockMenu.visible = false
            closePopover()
            moving = false
        }
    }
    Component.onCompleted: {
        contentGone = !shown
        applyMask()
        syncMark()
        SystemStats.hold(root, needsStats)
        applyReserve()
        reportSpan()
        Docks.registerWindow(root, true)
    }
    Component.onDestruction: {
        // A dock que vigiava o clique fora do seletor saiu: o seletor termina e solta a vigia.
        if (family && family.dockTaskView && family.dockTaskView.watched === root)
            family.dockTaskView.end()
        Docks.setReserve(instanceKey, "", "", 0)
        Docks.setSpan(instanceKey, "", "", 0, 0, 0)
        Docks.registerWindow(root, false)
    }
    // O Shell subiu as ilhas e depois as docks: menus e popover abertos ficam por cima da dock.
    Connections {
        target: Docks
        function onWindowsRaised() {
            if (dockMenu.visible)
                dockMenu.raise()
            if (itemMenu.visible)
                itemMenu.raise()
            if (popover.visible)
                popover.raise()
        }
    }

    // Reserva da área (AppBar da borda, no Shell): só a "sempre aberta" colada segura a faixa
    // dela (também com app em tela cheia na tela: soltar e pegar de novo redimensionaria as
    // maximizadas duas vezes); as janelas maximizadas terminam antes da dock.
    // Borda e tela gravadas (não as do arraste); uma reserva por dock, então trocar de borda
    // ou de tela já zera a anterior.
    readonly property string reserveScreen: targetScreen ? targetScreen.name : ""
    readonly property string reserveEdge: cfg.edge || "bottom"
    readonly property real reservePx: behavior === "always" && glued && targetScreen !== null && reserveScreen !== "" ? depth : 0
    readonly property string reserveKey: reserveScreen + "|" + reserveEdge + "|" + reservePx
    onReserveKeyChanged: applyReserve()
    function applyReserve() {
        Docks.setReserve(instanceKey, reserveScreen, reserveEdge, reservePx)
    }

    // Trecho do corpo ao longo da borda (o gravado, não o do arraste): os
    // lugares da borda que ele cobre ficam bloqueados para painéis, e os
    // painéis que já estavam lá entram nesta dock (Docks).
    readonly property real spanStart: center - bodyLong / 2
    readonly property real spanEnd: center + bodyLong / 2
    readonly property string spanKey: [reserveScreen, reserveEdge, Math.round(spanStart), Math.round(spanEnd), Math.round(screenLong)].join("|")
    onSpanKeyChanged: reportSpan()
    onMovingChanged: if (!moving) reportSpan()
    function reportSpan() {
        if (!moving)
            Docks.setSpan(instanceKey, reserveScreen, reserveEdge, spanStart, spanEnd, screenLong)
    }

    // Apps desta dock (janelas dela e os fixados dela).
    // Cópia por tela: só as janelas desta tela, a não ser que a dock peça todas.
    property DockApps apps: DockApps { dock: root.dockId; screen: root.cfg.screenApps === "all" ? "" : root.copyScreen }

    // Alt+Tab/Win+Tab nas docks (DockTaskView, no Main.qml): esta dock entra
    // se mostra apps e está na tela; as linhas com janela aberta são as que
    // dá para selecionar. taskHwnd: a janela selecionada aqui (0 nenhuma; a
    // janela e não o índice, que muda quando outra abre ou fecha no meio);
    // taskHeld: segura a dock à mostra enquanto a seleção anda.
    readonly property bool taskCapable: showApps && visible
    property var taskHwnd: 0
    property bool taskHeld: false
    function taskRows() {
        const out = []
        if (!showApps)
            return out
        for (let i = 0; i < apps.count; ++i)
            if (apps.isRunning(i))
                out.push(i)
        return out
    }
    // A selecionada fora da faixa visível da lista (dock comprida demais): rola até ela.
    onTaskHwndChanged: {
        const r = taskHwnd ? apps.rowOfWindow(taskHwnd) : -1
        if (r >= 0 && r < list.count)
            list.positionViewAtIndex(r, ListView.Contain)
    }
    // Menus e popover fecham (o seletor começa e fica com o clique fora).
    function closeMenus() {
        itemMenu.visible = false
        dockMenu.visible = false
        closePopover()
    }
    // Clique na dock (qualquer botão) no meio da seleção: a seleção sai (o clique faz o dele).
    PointHandler {
        acceptedButtons: Qt.AllButtons
        onActiveChanged: if (active && root.family && root.family.dockTaskView) root.family.dockTaskView.end()
    }

    // Arraste de um bloco (reordenar) e menu: o DockTile usa daqui.
    property Item dragItem: null
    property bool justDragged: false
    readonly property ListView listItem: list
    readonly property bool menuOpen: itemMenu.visible || dockMenu.visible
    // Botão direito num atalho da dock: o menu da dock com "Tirar este atalho".
    function openShortcutMenu(point, shortcutId) {
        itemMenu.visible = false
        dockMenu.openAt(point, shortcutId)
    }
    function openMenu(tile, windowsOnly) {
        dockMenu.visible = false
        closePopover()
        itemMenu.openFor(tile, windowsOnly)
    }
    // Casa da lista sob o ponto (coordenadas do conteúdo da lista), ou -1.
    function slotAt(x, y) {
        const i = Math.floor((vertical ? y : x) / cell)
        return i >= 0 && i < list.count ? i : -1
    }

    // Arrastar a dock pelo fundo (fora dos blocos): ela segue o mouse grudada
    // na borda mais perto dele, e a posição grava ao soltar.
    // Cursor em px lógicos da tela da dock (a origem da tela no Qt é a física).
    function cursorOnScreen() {
        const s = targetScreen, p = Shell.cursorPos(), k = s.devicePixelRatio || 1
        return Qt.point((p.x - s.virtualX) / k, (p.y - s.virtualY) / k)
    }
    // Ponto do cursor ao longo da borda menos o centro da dock na hora de
    // pegar: a dock não pula para o cursor.
    property real grab: 0
    function startMove() {
        const c = cursorOnScreen()
        dragEdge = edge
        dragOffset = offset
        // Pelo centro pedido (offset), não pelo preso: na cheia e na pílula
        // parada numa ponta o offset gravado não pula ao pegar.
        grab = (vertical ? c.y : c.x) - (limitStart + offset * (limitEnd - limitStart))
        moving = true
    }
    // A borda mais perto do cursor; trocar pede 24 px a mais de folga (sem
    // vaivém na diagonal dos cantos).
    function nearestEdge(c, current) {
        const s = targetScreen
        const d = { top: c.y, bottom: s.height - c.y, left: c.x, right: s.width - c.x }
        let best = current
        for (const e of ["bottom", "top", "left", "right"])
            if (d[e] < d[best])
                best = e
        return d[best] < d[current] - 24 ? best : current
    }
    function dragTo() {
        const s = targetScreen
        if (!s)
            return
        const c0 = cursorOnScreen()
        const c = Qt.point(Math.max(0, Math.min(s.width, c0.x)), Math.max(0, Math.min(s.height, c0.y)))
        const e = nearestEdge(c, dragEdge)
        const vert = e === "left" || e === "right"
        // Virou de lado (de horizontal para vertical): o ponto pego não vale mais.
        if (vert !== (dragEdge === "left" || dragEdge === "right"))
            grab = 0
        // O offset pelo cursor entre os cantos da moldura daquela borda.
        const ls = sideT(vert ? "top" : "left") + t.frame.radius
        const le = (vert ? s.height : s.width) - sideT(vert ? "bottom" : "right") - t.frame.radius
        const a = (vert ? c.y : c.x) - grab
        dragEdge = e
        dragOffset = le > ls ? Math.max(0, Math.min(1, (a - ls) / (le - ls))) : 0.5
    }
    function endMove() {
        dragOffset = clearOfIsland(dragOffset)
        Docks.set(dockId, "edge", dragEdge)
        Docks.set(dockId, "offset", dragOffset)
        moving = false
    }
    // Soltou em cima da ilha desta tela: o offset escorrega para o lado mais
    // perto dela, fora dela (se couber; senão fica onde soltou).
    function clearOfIsland(o) {
        const s = targetScreen
        if (!s || !family)
            return o
        const b = bodyGlobal
        const margin = fillet + 8
        const lo = limitStart + fillet + bodyLong / 2, hi = limitEnd - fillet - bodyLong / 2
        const fits = c => c >= lo && c <= hi
        for (const w of family.windowList()) {
            if (!w || !w.hasIsland || w.homeScreen !== s.name)
                continue
            const r = w.islandRect
            const ix = w.x + r.x, iy = w.y + r.y
            if (r.width <= 0 || r.height <= 0 || b.x >= ix + r.width || ix >= b.x + b.width
                    || b.y >= iy + r.height || iy >= b.y + b.height)
                continue
            // A ilha ao longo da borda, em px lógicos da tela.
            const start = vertical ? iy - s.virtualY : ix - s.virtualX
            const end = start + (vertical ? r.height : r.width)
            const before = start - margin - bodyLong / 2, after = end + margin + bodyLong / 2
            let c
            if (fits(before) && fits(after))
                c = Math.abs(before - center) <= Math.abs(after - center) ? before : after
            else if (fits(before))
                c = before
            else if (fits(after))
                c = after
            else
                return o
            return limitEnd > limitStart ? Math.max(0, Math.min(1, (c - limitStart) / (limitEnd - limitStart))) : o
        }
        return o
    }

    // A janela da ilha desta tela, senão a da principal, senão qualquer uma.
    function islandWindow() {
        const ws = family ? family.windowList() : []
        const here = targetScreen ? targetScreen.name : ""
        return ws.find(x => x && x.hasIsland && x.homeScreen === here)
               || ws.find(x => x && x.hasIsland && x.isPrimary)
               || ws.find(x => x && x.hasIsland) || null
    }
    // Abre a Config; sem seção, na das docks (o "Config de docks…" do menu).
    function openConfig(section) {
        const w = islandWindow()
        if (w)
            w.showConfig(section === undefined ? "Funcionalidades · Docks" : section)
    }
    // Notas em tela cheia (do popover): minimizar devolve para a ilha.
    function openNotesWindow(path) {
        const w = islandWindow()
        if (w)
            w.openNotesWindow(path, "")
    }

    // Popover dos widgets: o painel aberto e o botão que abriu (a bateria
    // abre a Energia). Só estado: abrir e fechar não chama nada de fora.
    property string popoverPanel: ""
    property string popoverButton: ""
    // Botão de widget sob o mouse (o clique nele não conta como fora do popover).
    property Item hoveredWidget: null
    function togglePopover(panel, button) {
        if (popoverPanel !== "" && popoverButton === button) {
            closePopover()
        } else {
            itemMenu.visible = false
            dockMenu.visible = false
            popoverButton = button
            popoverPanel = panel
        }
    }
    // Pela ilha (openDocked): o painel no botão dele.
    function openPopover(panel) {
        itemMenu.visible = false
        dockMenu.visible = false
        popoverButton = panel
        popoverPanel = panel
    }
    function closePopover() {
        popoverPanel = ""
        popoverButton = ""
    }
    // O botão saiu da dock (Config, outra dock, mídia que parou): o popover dele fecha.
    onWidgetIdsChanged: if (popoverButton !== "" && widgetIds.indexOf(popoverButton) < 0) closePopover()
    // Centro do botão do widget na tela (px lógicos); sem o botão, o do corpo.
    function widgetCenter(id) {
        const i = widgetIds.indexOf(id)
        const b = bodyGlobal
        if (i < 0)
            return Qt.point(b.x + b.width / 2, b.y + b.height / 2)
        const along = sepLong + i * cell + cell / 2
        return vertical ? Qt.point(winX + strip.x + depth / 2, winY + strip.y + along)
                        : Qt.point(winX + strip.x + along, winY + strip.y + depth / 2)
    }
    // CPU, memória e bateria na dock: o SystemStats lê enquanto ela está na tela.
    readonly property bool needsStats: visible && widgetIds.some(p => p === "cpu" || p === "ram" || p === "battery")
    onNeedsStatsChanged: SystemStats.hold(root, needsStats)

    // Fundo da dock: arrastar move, botão direito abre o menu da dock. Os
    // blocos ficam por cima e pegam o clique deles.
    MouseArea {
        id: bgArea
        anchors.fill: parent
        enabled: root.solid
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property point pressAt
        onPressed: mouse => pressAt = Qt.point(mouse.x, mouse.y)
        onPositionChanged: mouse => {
            if (!(pressedButtons & Qt.LeftButton) || (root.locked && !root.moving))
                return
            if (!root.moving) {
                if (Math.hypot(mouse.x - pressAt.x, mouse.y - pressAt.y) <= 6)
                    return
                root.startMove()
            }
            // A janela anda sob o cursor: a posição vem do cursor na tela.
            root.dragTo()
        }
        onReleased: if (root.moving) root.endMove()
        onCanceled: root.moving = false
        onClicked: mouse => {
            if (mouse.button !== Qt.RightButton)
                return
            itemMenu.visible = false
            root.closePopover()
            const g = mapToGlobal(mouse.x, mouse.y)
            dockMenu.openAt(Qt.point(g.x, g.y))
        }
    }

    // Tudo que a dock desenha; escondida, o corpo encolhe de volta ao traço
    // da borda (liveRect) e os blocos somem antes (contentFade).
    Item {
        id: content
        width: root.width
        height: root.height
        visible: root.solid

        // Fundo: desenhado como se a dock estivesse embaixo (a faixa da moldura
        // abaixo dela) e girado para a borda dela.
        Item {
            id: bg
            width: root.winLong
            height: root.bgDeep
            x: root.bgBox.x + (root.bgBox.width - width) / 2
            y: root.bgBox.y + (root.bgBox.height - height) / 2
            rotation: root.edge === "top" ? 180 : root.edge === "left" ? 90 : root.edge === "right" ? -90 : 0

            // Corpo de 0 a D; com a faixa coberta, de D a D + faixa.
            // Presa: cantos de dentro redondos, os da borda retos, e as
            // curvas côncavas de encaixe nas pontas. Solta: quatro cantos.
            readonly property string outline: {
            // O corpo vivo (liveL x liveD), centrado no trecho e crescendo a
            // partir da borda (y = D); cantos e curvas encolhem junto.
            const D = root.depth, ov = root.overlap, L = root.liveL, H = root.liveD
            if (L <= 0 || H <= 0)
                return ""
            const r = Math.min(root.radius, H / 2, L / 2)
            const f = Math.min(root.fillet, H - r)
            const x0 = root.fillet + (root.bodyLong - L) / 2, x1 = x0 + L, top = D - H
            let p
            if (root.floating) {
                p = `M ${x0} ${D - r}`
            } else {
                p = `M ${x0 - f} ${D + ov}`
                p += f > 0 ? ` L ${x0 - f} ${D} A ${f} ${f} 0 0 0 ${x0} ${D - f}` : ` L ${x0} ${D}`
            }
            p += ` L ${x0} ${top + r} A ${r} ${r} 0 0 1 ${x0 + r} ${top}`
            p += ` L ${x1 - r} ${top} A ${r} ${r} 0 0 1 ${x1} ${top + r}`
            if (root.floating) {
                p += ` L ${x1} ${D - r} A ${r} ${r} 0 0 1 ${x1 - r} ${D}`
                p += ` L ${x0 + r} ${D} A ${r} ${r} 0 0 1 ${x0} ${D - r} Z`
            } else if (f > 0) {
                p += ` L ${x1} ${D - f} A ${f} ${f} 0 0 0 ${x1 + f} ${D} L ${x1 + f} ${D + ov} Z`
            } else {
                p += ` L ${x1} ${D + ov} Z`
            }
            return p
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: root.fill
                    strokeColor: root.rimColor
                    strokeWidth: 1
                    PathSvg { path: bg.outline }
                }
            }
            // Vidro: véu mais claro do lado de dentro, sumindo para a borda (sem desfoque).
            Shape {
                anchors.fill: parent
                visible: root.style === "glass"
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: LinearGradient {
                        x1: 0; y1: 0
                        x2: 0; y2: root.depth
                        GradientStop { position: 0; color: "#14ffffff" }
                        GradientStop { position: 1; color: "#00ffffff" }
                    }
                    PathSvg { path: bg.outline }
                }
            }
        }

        // Aro da ilha solta (Config > Aparência) na dock solta do estilo frame.
        RimEffect {
            host: root
            shape: root.liveRect
            withBubbles: false
            islandRadius: root.radius
            visible: root.floating && root.style === "frame" && root.liveRect.width > 1 && root.liveRect.height > 1
        }

        // Os apps: em linha nas bordas de cima e de baixo, em coluna nas laterais.
        // Na cheia, o conteúdo fica centrado no offset dentro do corpo.
        ListView {
            id: list
            // Os widgets vêm logo depois (strip): centra os dois juntos.
            readonly property real span: Math.min(count * root.cell, Math.max(0, root.bodyLong - 2 * root.pad - root.stripLong))
            readonly property real lead: {
                const total = span + root.stripLong
                const room = root.bodyLong - 2 * root.pad - total
                return root.pad + (root.full ? Math.max(0, Math.min(room, root.offset * root.bodyLong - root.pad - total / 2)) : room / 2)
            }
            x: root.vertical ? root.bodyRect.x : root.bodyRect.x + lead
            y: root.vertical ? root.bodyRect.y + lead : root.bodyRect.y
            width: root.vertical ? root.depth : span
            height: root.vertical ? span : root.depth
            orientation: root.vertical ? ListView.Vertical : ListView.Horizontal
            interactive: false
            clip: true
            opacity: root.contentFade
            model: root.showApps ? root.apps : null

            // Reordenar, abrir e fechar: os blocos deslizam para o lugar novo;
            // quem chega cresce do centro, quem sai encolhe e some.
            move: Transition {
                NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic }
            }
            moveDisplaced: Transition {
                NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic }
            }
            displaced: Transition {
                NumberAnimation { properties: "x,y"; duration: 280; easing.type: Easing.OutCubic }
                NumberAnimation { properties: "opacity,scale"; to: 1; duration: 200 }
            }
            add: Transition {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 220; easing.type: Easing.OutCubic }
                NumberAnimation { property: "scale"; from: 0.7; to: 1; duration: 260; easing.type: Easing.OutBack }
            }
            remove: Transition {
                NumberAnimation { property: "opacity"; to: 0; duration: 180 }
                NumberAnimation { property: "scale"; to: 0.7; duration: 180; easing.type: Easing.InCubic }
            }

            delegate: DockTile {
                dock: root
            }
        }

        // Os widgets: separador fino (com apps antes) e um botão por widget.
        Item {
            id: strip
            visible: root.widgetIds.length > 0
            opacity: root.contentFade
            x: root.vertical ? root.bodyRect.x : list.x + list.width
            y: root.vertical ? list.y + list.height : root.bodyRect.y
            width: root.vertical ? root.depth : root.stripLong
            height: root.vertical ? root.stripLong : root.depth

            Rectangle {
                visible: root.sepLong > 0
                width: root.vertical ? Math.round(root.iconSize * 0.6) : 1
                height: root.vertical ? 1 : Math.round(root.iconSize * 0.6)
                x: Math.round(root.vertical ? (root.depth - width) / 2 : (root.sepLong - width) / 2)
                y: Math.round(root.vertical ? (root.sepLong - height) / 2 : (root.depth - height) / 2)
                color: Qt.alpha(root.fg, 0.2)
            }
            Repeater {
                model: root.widgetIds
                delegate: DockWidgetButton {
                    required property string modelData
                    required property int index
                    panel: modelData
                    dock: root
                    x: root.vertical ? 0 : root.sepLong + index * root.cell
                    y: root.vertical ? root.sepLong + index * root.cell : 0
                }
            }
        }

        // Dock só de widgets ainda vazia: um "+" no meio abre o "Adicionar widget".
        Rectangle {
            id: addHint
            visible: root.emptyWidgets
            opacity: root.contentFade
            readonly property real size: Math.round(root.iconSize * 0.8)
            width: size
            height: size
            radius: size / 2
            x: Math.round(root.bodyRect.x + (root.bodyRect.width - width) / 2)
            y: Math.round(root.bodyRect.y + (root.bodyRect.height - height) / 2)
            color: addArea.containsMouse ? Qt.alpha(root.fg, 0.16) : Qt.alpha(root.fg, 0.07)
            border.width: 1
            border.color: Qt.alpha(root.fg, 0.18)
            Text {
                anchors.centerIn: parent
                text: ""
                font.family: "Segoe Fluent Icons"
                font.pixelSize: Math.round(addHint.size * 0.4)
                color: Qt.alpha(root.fg, addArea.containsMouse ? 0.9 : 0.6)
            }
            MouseArea {
                id: addArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    itemMenu.visible = false
                    root.closePopover()
                    const g = mapToGlobal(width / 2, height / 2)
                    dockMenu.openAddWidget(Qt.point(g.x, g.y))
                }
            }
            IconTip {
                anchors.fill: parent
                hovered: addArea.containsMouse
                text: qsTr("Adicionar widget")
                tokens: root.t
            }
        }
    }

    // Escondida: um traço curto no meio do trecho da dock, dentro da faixa
    // de hover na borda (como o traço do painel recolhido da borda). Só com
    // o conteúdo fora; à mostra, nada.
    Rectangle {
        id: hiddenMark
        readonly property real thick: Math.max(2, Math.min(3, root.t.frame.thickness * 0.3))
        property real len: hoverZone.hovered ? 40 : 28
        Behavior on len { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        readonly property real cx: root.stripRect.x + root.stripRect.width / 2
        readonly property real cy: root.stripRect.y + root.stripRect.height / 2
        width: root.vertical ? thick : Math.min(len, root.stripRect.width)
        height: root.vertical ? Math.min(len, root.stripRect.height) : thick
        x: Math.round(cx - width / 2)
        y: Math.round(cy - height / 2)
        radius: thick / 2
        color: root.alerting ? root.danger : Qt.alpha(root.t.text.primary, hoverZone.hovered ? 0.55 : 0.22)
        Behavior on color { ColorAnimation { duration: 160 } }
        SequentialAnimation on scale {
            running: root.alerting && hiddenMark.visible
            loops: Animation.Infinite
            onRunningChanged: if (!running) hiddenMark.scale = 1
            NumberAnimation { to: 1.35; duration: 1400; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 1400; easing.type: Easing.InOutSine }
        }
        // Aparece devagar quando a dock termina de sair; some na hora quando
        // ela volta (syncMark, no onSolidChanged: sem Behavior que, na volta,
        // ainda pudesse animar a saída).
        opacity: 0
        visible: opacity > 0
        NumberAnimation {
            id: markIn
            target: hiddenMark
            property: "opacity"
            to: 1
            duration: 140
        }
    }
    function syncMark() {
        if (solid) {
            markIn.stop()
            hiddenMark.opacity = 0
        } else {
            markIn.restart()
            // A ilha pode ter subido por cima enquanto a dock estava à mostra:
            // a moldura dela cobriria o traço até o próximo hover.
            Docks.raiseWindows()
        }
    }

    DockMenu {
        id: dockMenu
        dock: root
    }

    DockItemMenu {
        id: itemMenu
        dock: root
    }

    DockPopover {
        id: popover
        dock: root
    }
}
