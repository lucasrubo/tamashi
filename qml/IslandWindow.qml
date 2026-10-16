import QtQuick
import Tamashi

// Moldura e ilha de um monitor (Main.qml cria uma por tela).
Window {
    id: root

    required property var targetScreen
    screen: targetScreen

    readonly property var t: Config.tokens
    readonly property real scale: t.anim.durationScale

    property bool expanded: false

    // Onde a ilha mora: uma borda ("top", "bottom", "left", "right") ou um
    // canto ("top-left", "top-right", "bottom-left", "bottom-right").
    readonly property string position: (Config.shell.island || {}).position || (Config.shell.island || {}).edge || "top"
    readonly property bool vertical: position === "left" || position === "right"
    readonly property bool corner: position.indexOf("-") > 0
    // Alinhamento em cada eixo: -1 início, 0 centro, 1 fim.
    readonly property int ax: position.endsWith("left") ? -1 : position.endsWith("right") ? 1 : 0
    readonly property int ay: position.startsWith("top") ? -1 : position.startsWith("bottom") ? 1 : 0

    // Recolhida: "dot" (só o ponto na moldura) ou "clock" (pílula com a hora).
    readonly property bool clockPill: (Config.shell.island || {}).collapsed === "clock"
    // Segundos no relógio (Config > Ilha).
    readonly property bool clockSeconds: (Config.shell.clock || {}).seconds === true
    // Notificação nova: a borda da ilha acende em vermelho (o traço abre do
    // centro para os lados), toca o som e fica pulsando até a lista ser
    // vista; de tempos em tempos acende forte de novo.
    readonly property bool notifyOn: (Config.shell.notifications || {}).enabled !== false
    // Também com app pedindo atenção (piscando na barra), até ele ganhar o foco.
    readonly property bool alerting: notifyOn && (Notifications.unread > 0 || Windows.flashingCount > 0) && !expanded
    // Música tocando com a pílula da hora: a bolha que reage ao som vem ao
    // lado da hora. A pílula cresce dos dois lados para a hora seguir no meio.
    readonly property bool orbShown: clockPill && Media.playing
    // Pílula da hora: largura ao longo da borda e profundidade (com a moldura).
    readonly property string soundStyle: (Config.shell.clock || {}).sound === "line" ? "line" : "orb"
    // A linha vai na faixa da moldura; com moldura fina, a pílula aprofunda.
    readonly property bool lineShown: orbShown && soundStyle === "line"
    readonly property real pillLong: (clockSeconds ? 124 : 104) + (orbShown && !lineShown ? 16 : 0)
    readonly property real pillDeep: t.frame.thickness + 24 + (lineShown && t.frame.thickness < 8 ? 10 : 0)
    // Nas laterais a hora vem em pé (hora, minutos e segundos empilhados).
    readonly property real pillTall: (clockSeconds ? 80 : 62) + (orbShown ? 44 : 0)

    // Caixa aberta: tamanho pelo conteúdo. Recolhida com o ponto: nas bordas,
    // uma faixa ao longo da borda sem profundidade; nos cantos, nada.
    readonly property real openW: vertical ? islandItem.preferredWidth
                                           : Math.min(t.island.expanded.width, islandItem.preferredWidthH)
    readonly property real openH: Math.min(islandItem.preferredHeight, vertical ? height - 120 : t.island.expanded.height)
    readonly property real span: t.island.collapsed.width
    // Fugindo (Alt): a ilha encolhe até sumir na moldura, com a mesma mola.
    readonly property real targetW: fleeing ? 0 : expanded ? openW
                                  : clockPill ? (vertical ? pillDeep : pillLong)
                                  : (vertical || corner ? 0 : span)
    readonly property real targetH: fleeing ? 0 : expanded ? openH
                                  : clockPill ? (vertical ? pillTall : pillDeep)
                                  : (vertical ? span : 0)
    property real iw: targetW
    property real ih: targetH
    // Quanto a ilha avança para dentro da tela.
    readonly property real depth: corner ? Math.min(iw, ih) : vertical ? iw : ih
    // Recolhida ainda precisa de uma área para o hover.
    readonly property real hoverMin: corner ? Math.max(28, t.frame.thickness * 2.5) : t.frame.thickness

    Behavior on iw { SpringAnimation { id: springW; spring: root.t.anim.spring.spring; damping: root.t.anim.spring.damping; mass: root.t.anim.spring.mass; epsilon: root.t.anim.spring.epsilon; onRunningChanged: root.settle() } }
    Behavior on ih { SpringAnimation { id: springH; spring: root.t.anim.spring.spring; damping: root.t.anim.spring.damping; mass: root.t.anim.spring.mass; epsilon: root.t.anim.spring.epsilon; onRunningChanged: root.settle() } }

    // Caixa na tela, presa à borda ou ao canto.
    function boxFor(w, h) {
        const x = ax < 0 ? 0 : ax > 0 ? width - w : (width - w) / 2
        const y = ay < 0 ? 0 : ay > 0 ? height - h : (height - h) / 2
        return Qt.rect(x, y, w, h)
    }

    // Janelas minimizadas encolhem para a ilha (e voltam dela): a caixa da
    // ilha como está, com um mínimo para a animação não sumir num ponto.
    readonly property rect minimizeTarget: boxFor(Math.max(iw, 48), Math.max(ih, t.frame.thickness + 8))
    onMinimizeTargetChanged: Shell.setMinimizeTarget(root, minimizeTarget)

    // Para o shader, a ilha passa das bordas que toca, escondendo os cantos
    // daquele lado.
    readonly property rect islandRect: {
        const b = boxFor(iw, ih), r = t.island.radius
        const left = ax < 0 ? r : 0, right = ax > 0 ? r : 0
        const up = ay < 0 ? r : 0, down = ay > 0 ? r : 0
        return Qt.rect(b.x - left, b.y - up, b.width + left + right, b.height + up + down)
    }

    // Progresso do conteúdo em ms: cada aba aparece com atraso escalonado.
    property real contentT: 0
    readonly property real contentTotal: (t.anim.contentDelayMs + Config.shell.tabs.length * t.anim.contentStaggerMs + t.anim.contentFadeMs) * scale
    NumberAnimation { id: contentAnim; target: root; property: "contentT" }

    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    title: "Tamashi"

    onExpandedChanged: {
        if (!expanded) {
            openedByKeyboard = false
            Shell.islandCollapsed()
        }
        contentAnim.stop()
        contentAnim.to = expanded ? contentTotal : 0
        contentAnim.duration = expanded ? contentTotal : 90 * scale
        contentAnim.start()
        if (expanded)
            applyMask(true)
    }

    // A área de clique cresce na hora de abrir (com folga para o overshoot)
    // e só encolhe depois que a mola assenta.
    function applyMask(big) {
        const th = t.frame.thickness
        // Fugiu (Alt): só a moldura pega clique. Espera a ilha encolher antes,
        // porque o recorte também corta o desenho e ela sumiria seca.
        if (fleeMasked) {
            Shell.setInputRegion(root, th, t.frame.radius, Qt.rect(0, 0, 0, 0))
            return
        }
        let w = big ? Math.max(iw, openW) : iw
        let h = big ? Math.max(ih, openH) : ih
        // Recolhida ainda precisa da área do hover.
        if (vertical || corner) w = Math.max(w, hoverMin)
        if (!vertical || corner) h = Math.max(h, hoverMin)
        const b = boxFor(w, h)
        const pad = t.frame.smoothing + 0.05 * Math.max(w, h)
        const r = Qt.rect(b.x - pad, b.y - pad, b.width + 2 * pad, b.height + 2 * pad)
        Shell.setInputRegion(root, th, t.frame.radius, r)
    }

    // Assentou: a área de clique volta ao tamanho exato da ilha (aberta ou
    // recolhida), sem sobra bloqueando cliques nos apps embaixo.
    function settle() {
        if (!springW.running && !springH.running)
            applyMask(expanded)
    }

    // Trocar de aba muda o tamanho da ilha aberta. A área de clique também
    // recorta o desenho (SetWindowRgn), então precisa crescer antes da mola.
    onOpenWChanged: if (expanded) applyMask(true)
    onOpenHChanged: if (expanded) applyMask(true)

    Component.onCompleted: {
        Shell.attach(root)
        Shell.setMinimizeTarget(root, minimizeTarget)
        applyMask(false)
        // Cria a Pesquisa já: ela monta a lista de apps em segundo plano.
        Search.count
    }
    // Clicou em outro app com a Pesquisa aberta: fecha a ilha.
    onActiveChanged: {
        if (!active && islandItem.interactive) expanded = false
    }
    onWidthChanged: applyMask(expanded)
    onHeightChanged: applyMask(expanded)
    onPositionChanged: applyMask(expanded)

    Connections {
        target: Config
        function onChanged() { root.applyMask(root.expanded) }
    }

    // Alt segurado com o mouse sobre a ilha: ela some e deixa clicar no que
    // está atrás. Soltar o Alt (ou tirar o mouse dali) traz de volta, recolhida.
    // Aberta pelo teclado (Win, atalho) e ainda sem foco: digitar vai para a
    // Pesquisa. Aberta pelo mouse, não: a pessoa pode estar digitando em
    // outro app com o mouse parado sobre a ilha.
    property bool openedByKeyboard: false
    // Ilha aberta (pelo teclado ou pelo mouse) e ainda sem foco: digitar vai
    // para a Pesquisa. Aberta pelo mouse ela fecha quando o mouse sai, então
    // só pega o que é digitado com ela aberta na frente.
    readonly property bool typeToSearch: expanded && !islandItem.interactive
    onTypeToSearchChanged: Shell.setTypeToSearch(root, typeToSearch)

    property bool altHeld: false
    property bool fleeing: false
    property bool fleeMasked: false
    onFleeingChanged: {
        if (fleeing) {
            expanded = false
            fleeMaskTimer.restart()
        } else {
            fleeMaskTimer.stop()
            fleeMasked = false
            applyMask(true)
        }
    }
    Timer {
        id: fleeMaskTimer
        interval: 280
        onTriggered: {
            root.fleeMasked = true
            root.applyMask(false)
        }
    }
    Timer {
        interval: 50
        repeat: true
        running: root.altHeld
        onTriggered: {
            // O soltar do Alt se perdeu (Alt+Tab em notebook): sem isso a
            // ilha fugia do mouse até apertar o Alt de novo.
            if (Shell.releaseStuckAlt())
                return
            // Cursor nas coordenadas desta janela (cada monitor com a sua escala).
            const c = Shell.cursorIn(root)
            const x = c.x, y = c.y
            const b = root.islandRect
            const pad = 8
            const inside = x >= b.x - pad && x <= b.x + b.width + pad && y >= b.y - pad && y <= b.y + b.height + pad
            // Ao fugir, guarda a área da ilha aberta: depois de recolhida, ela
            // continua valendo enquanto o Alt estiver segurado.
            if (inside && !root.fleeing)
                root.fleeArea = Qt.rect(b.x - pad, b.y - pad, b.width + 2 * pad, b.height + 2 * pad)
            const a = root.fleeArea
            const inArea = x >= a.x && x <= a.x + a.width && y >= a.y && y <= a.y + a.height
            root.fleeing = inside || (root.fleeing && inArea)
        }
    }
    property rect fleeArea
    onAltHeldChanged: {
        if (!altHeld)
            fleeing = false
    }
    Connections {
        target: Shell
        // Atalhos abrem a ilha do monitor onde está o mouse; a que já está
        // aberta pelo atalho (ou no Win+Tab) continua recebendo os seguintes.
        function onToggleIslandRequested() {
            if (!root.expanded && !Shell.isTargetWindow(root))
                return
            root.openedByKeyboard = !root.expanded
            root.expanded = !root.expanded
        }
        function onTypedToSearch(text) {
            if (root.typeToSearch)
                islandItem.typeToSearch(text)
        }
        function onSearchRequested() {
            if (islandItem.searchActive || Shell.isTargetWindow(root))
                islandItem.toggleSearch()
        }
        function onTaskViewStep(delta) {
            if ((root.expanded && islandItem.taskView) || Shell.isTargetWindow(root))
                islandItem.taskViewStep(delta)
        }
        function onTaskViewArrow(dx, dy) { islandItem.taskViewArrow(dx, dy) }
        function onTaskViewCommit() { islandItem.taskViewCommit() }
        function onAltHeldChanged(held) { root.altHeld = held }
    }
    Connections {
        target: Windows
        property int last: 0
        // App novo pedindo atenção: a borda acende como numa notificação.
        function onFlashingChanged() {
            const grew = Windows.flashingCount > last
            last = Windows.flashingCount
            if (grew && root.notifyOn && root.visible && !root.expanded && !root.fleeing)
                root.explode()
        }
    }
    Connections {
        target: Notifications
        // Recolhida e na tela: a borda acende (o som o NotificationService
        // toca uma vez só, não por monitor). Aberta, só conta como não lida.
        function onArrived() {
            if (!root.notifyOn)
                return
            if (root.visible && !root.expanded && !root.fleeing)
                root.explode()
        }
    }

    // Brilho da borda: glow é a intensidade, glowSpread o quanto do
    // contorno já acendeu (a explosão abre do centro para os lados).
    property real glow: 0
    property real glowSpread: 0
    function explode() {
        pulse.stop()
        fade.stop()
        explosion.restart()
    }
    SequentialAnimation {
        id: explosion
        ParallelAnimation {
            NumberAnimation { target: root; property: "glowSpread"; from: 0; to: 1; duration: 380; easing.type: Easing.OutCubic }
            NumberAnimation { target: root; property: "glow"; from: 0; to: 1.6; duration: 160; easing.type: Easing.OutQuad }
        }
        NumberAnimation { target: root; property: "glow"; to: 0.55; duration: 700; easing.type: Easing.InOutSine }
        ScriptAction { script: if (root.alerting) pulse.start(); else fade.restart() }
    }
    // Pulsando enquanto houver notificação não vista.
    SequentialAnimation {
        id: pulse
        loops: Animation.Infinite
        NumberAnimation { target: root; property: "glow"; to: 1.0; duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "glow"; to: 0.35; duration: 900; easing.type: Easing.InOutSine }
    }
    NumberAnimation { id: fade; target: root; property: "glow"; to: 0; duration: 260; easing.type: Easing.OutCubic }
    onAlertingChanged: {
        if (alerting) {
            // Voltou a ficar recolhida com notificação esperando: pulsa.
            if (!explosion.running) {
                glowSpread = 1
                pulse.start()
            }
        } else if (!explosion.running) {
            pulse.stop()
            fade.restart()
        }
    }
    // De tempos em tempos a borda pulsante acende forte de novo.
    Timer {
        interval: 25000
        repeat: true
        running: root.alerting && root.visible && !Shell.fullscreenApp
        onTriggered: if (!root.fleeing) root.explode()
    }
    // Escondida por um app em tela cheia neste monitor: volta recolhida.
    onVisibleChanged: {
        if (!visible)
            expanded = false
    }

    // Entrada suave: a moldura aparece num fade curto em vez de surgir seca.
    Item {
        id: stage
        anchors.fill: parent
        opacity: 0
        NumberAnimation on opacity { to: 1; duration: 220; easing.type: Easing.OutCubic }

        ShaderEffect {
            anchors.fill: parent
            property vector2d size: Qt.vector2d(width, height)
            property real thickness: root.t.frame.thickness
            property real radius: root.t.frame.radius
            // Encolhe junto com a ilha: recolhida não sobra relevo na moldura.
            property real smoothing: Math.min(root.t.frame.smoothing, Math.max(0, root.depth))
            property vector4d island: Qt.vector4d(root.islandRect.x, root.islandRect.y, root.islandRect.width, root.islandRect.height)
            property real islandRadius: root.t.island.radius
            // Transparência da moldura e da ilha (Config > Moldura).
            property color color: Qt.alpha(root.t.frame.color, root.t.frame.opacity === undefined ? 1 : root.t.frame.opacity)
            // Borda vermelha da notificação (acende e pulsa).
            property color glowColor: "#ff4730"
            property real glow: root.glow
            property real glowSpread: root.glowSpread
            property real glowReach: 26
            fragmentShader: "qrc:/shaders/frame.frag.qsb"
            // Guarda o resultado numa textura: com a Alma animando, cada quadro
            // só recompõe a textura em vez de recalcular o SDF na tela inteira.
            layer.enabled: true
        }

        Island {
            id: islandItem
            // Fugindo: o conteúdo some antes da forma terminar de encolher.
            opacity: root.fleeing ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            // Recolhida (profundidade 0) ainda precisa de uma faixa para o hover.
            readonly property rect box: root.boxFor(root.vertical || root.corner ? Math.max(root.iw, root.hoverMin) : root.iw,
                                                    root.vertical && !root.corner ? root.ih : Math.max(root.ih, root.hoverMin))
            x: box.x
            y: box.y
            width: box.width
            height: box.height
            ax: root.ax
            ay: root.ay
            tokens: root.t
            // Mídia virou parte dos Controles; Controles, Bandeja, Config e
            // Energia abrem pelos botões da ilha. Configs antigas ainda as listam.
            tabs: Config.shell.tabs.filter(t => ["Mídia", "Controles", "Bandeja", "Config", "Energia"].indexOf(t) < 0)
            shell: Config.shell
            expanded: root.expanded
            contentT: root.contentT
            onExpandRequested: root.expanded = true
            onCollapseRequested: root.expanded = false
            clockPill: root.clockPill
            clockSeconds: root.clockSeconds
            showOrb: root.orbShown
            soundStyle: root.soundStyle
            notifyOn: root.notifyOn
        }
    }
}
