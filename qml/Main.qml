import QtQuick
import Tamashi

Window {
    id: root

    readonly property var t: Config.tokens
    readonly property real scale: t.anim.durationScale

    property bool expanded: false
    // "always": a pílula com o relógio fica visível. "hover": recolhida, a
    // ilha some dentro da moldura e só aparece com o mouse no topo.
    readonly property bool hoverOnly: (Config.shell.island || {}).mode === "hover"

    // Tamanho-alvo da ilha; a mola leva iw/ih até ele.
    readonly property real targetW: expanded ? t.island.expanded.width : t.island.collapsed.width
    readonly property real targetH: expanded ? Math.min(islandItem.preferredHeight, t.island.expanded.height)
                                             : hoverOnly ? t.frame.thickness : t.island.collapsed.height
    property real iw: targetW
    property real ih: targetH

    Behavior on iw { SpringAnimation { id: springW; spring: root.t.anim.spring.spring; damping: root.t.anim.spring.damping; mass: root.t.anim.spring.mass; epsilon: root.t.anim.spring.epsilon; onRunningChanged: root.settle() } }
    Behavior on ih { SpringAnimation { id: springH; spring: root.t.anim.spring.spring; damping: root.t.anim.spring.damping; mass: root.t.anim.spring.mass; epsilon: root.t.anim.spring.epsilon; onRunningChanged: root.settle() } }

    // A ilha fica presa ao topo: começa acima da tela para esconder os cantos de cima.
    readonly property rect islandRect: Qt.rect((width - iw) / 2, -t.island.radius, iw, ih + t.island.radius)

    // Progresso do conteúdo em ms: cada aba aparece com atraso escalonado.
    property real contentT: 0
    readonly property real contentTotal: (t.anim.contentDelayMs + Config.shell.tabs.length * t.anim.contentStaggerMs + t.anim.contentFadeMs) * scale
    NumberAnimation { id: contentAnim; target: root; property: "contentT" }

    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    title: "Tamashi"

    onExpandedChanged: {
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
        const w = big ? Math.max(iw, t.island.expanded.width) : iw
        const h = big ? Math.max(ih, t.island.expanded.height) : ih
        const pad = t.frame.smoothing + 0.05 * w
        Shell.setInputRegion(t.frame.thickness, t.frame.radius,
                             Qt.rect((width - w) / 2 - pad, 0, w + 2 * pad, h + t.frame.smoothing + 0.05 * h))
    }

    function settle() {
        if (!springW.running && !springH.running && !expanded)
            applyMask(false)
    }

    Component.onCompleted: {
        Shell.attach(root)
        applyMask(false)
    }
    // Clicou em outro app com a Pesquisa aberta: fecha a ilha.
    onActiveChanged: {
        if (!active && islandItem.searchActive) expanded = false
    }
    onWidthChanged: applyMask(expanded)
    onHeightChanged: applyMask(expanded)

    Connections {
        target: Config
        function onChanged() { root.applyMask(root.expanded) }
    }
    Connections {
        target: Shell
        function onToggleIslandRequested() { root.expanded = !root.expanded }
        function onSearchRequested() { islandItem.toggleSearch() }
    }

    ShaderEffect {
        anchors.fill: parent
        property vector2d size: Qt.vector2d(width, height)
        property real thickness: root.t.frame.thickness
        property real radius: root.t.frame.radius
        property real smoothing: root.t.frame.smoothing
        property vector4d island: Qt.vector4d(root.islandRect.x, root.islandRect.y, root.islandRect.width, root.islandRect.height)
        property real islandRadius: root.t.island.radius
        property color color: root.t.frame.color
        fragmentShader: "qrc:/shaders/frame.frag.qsb"
        // Guarda o resultado numa textura: com a Alma animando, cada quadro
        // só recompõe a textura em vez de recalcular o SDF na tela inteira.
        layer.enabled: true
    }

    Island {
        id: islandItem
        x: (root.width - root.iw) / 2
        y: 0
        width: root.iw
        height: root.ih
        tokens: root.t
        tabs: Config.shell.tabs
        shell: Config.shell
        expanded: root.expanded
        hoverOnly: root.hoverOnly
        contentT: root.contentT
        onExpandRequested: root.expanded = true
        onCollapseRequested: root.expanded = false
    }
}
