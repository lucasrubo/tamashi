import QtQuick
import Tamashi

Window {
    id: root

    readonly property var t: Config.tokens
    readonly property real scale: t.anim.durationScale

    property bool expanded: false

    // Borda onde a ilha mora: "top" | "bottom" | "left" | "right".
    readonly property string edge: (Config.shell.island || {}).edge || "top"
    readonly property bool vertical: edge === "left" || edge === "right"

    // Caixa aberta: largura fixa, altura pelo conteúdo. Recolhida: uma faixa
    // ao longo da borda, sem profundidade.
    readonly property real openW: t.island.expanded.width
    readonly property real openH: Math.min(islandItem.preferredHeight, t.island.expanded.height)
    readonly property real span: t.island.collapsed.width
    readonly property real targetW: expanded ? openW : (vertical ? 0 : span)
    readonly property real targetH: expanded ? openH : (vertical ? span : 0)
    property real iw: targetW
    property real ih: targetH
    // Quanto a ilha avança para dentro da tela.
    readonly property real depth: vertical ? iw : ih

    Behavior on iw { SpringAnimation { id: springW; spring: root.t.anim.spring.spring; damping: root.t.anim.spring.damping; mass: root.t.anim.spring.mass; epsilon: root.t.anim.spring.epsilon; onRunningChanged: root.settle() } }
    Behavior on ih { SpringAnimation { id: springH; spring: root.t.anim.spring.spring; damping: root.t.anim.spring.damping; mass: root.t.anim.spring.mass; epsilon: root.t.anim.spring.epsilon; onRunningChanged: root.settle() } }

    // Caixa na tela, presa ao centro da borda.
    function boxFor(w, h) {
        switch (edge) {
        case "bottom": return Qt.rect((width - w) / 2, height - h, w, h)
        case "left": return Qt.rect(0, (height - h) / 2, w, h)
        case "right": return Qt.rect(width - w, (height - h) / 2, w, h)
        default: return Qt.rect((width - w) / 2, 0, w, h)
        }
    }

    // Para o shader, a ilha passa da borda da tela para esconder os cantos
    // daquele lado.
    readonly property rect islandRect: {
        const b = boxFor(iw, ih), r = t.island.radius
        switch (edge) {
        case "bottom": return Qt.rect(b.x, b.y, b.width, b.height + r)
        case "left": return Qt.rect(b.x - r, b.y, b.width + r, b.height)
        case "right": return Qt.rect(b.x, b.y, b.width + r, b.height)
        default: return Qt.rect(b.x, b.y - r, b.width, b.height + r)
        }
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
        let w = big ? Math.max(iw, openW, t.island.expanded.width) : iw
        let h = big ? Math.max(ih, openH, t.island.expanded.height) : ih
        // Recolhida ainda precisa da faixa do hover.
        if (vertical) w = Math.max(w, th); else h = Math.max(h, th)
        const b = boxFor(w, h)
        const pad = t.frame.smoothing + 0.05 * Math.max(w, h)
        Shell.setInputRegion(th, t.frame.radius, Qt.rect(b.x - pad, b.y - pad, b.width + 2 * pad, b.height + 2 * pad))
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
    onEdgeChanged: applyMask(expanded)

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
        // Encolhe junto com a ilha: recolhida não sobra relevo na moldura.
        property real smoothing: Math.min(root.t.frame.smoothing, Math.max(0, root.depth))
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
        // Recolhida (profundidade 0) ainda precisa de uma faixa para o hover.
        readonly property rect box: root.boxFor(root.vertical ? Math.max(root.iw, root.t.frame.thickness) : root.iw,
                                                root.vertical ? root.ih : Math.max(root.ih, root.t.frame.thickness))
        x: box.x
        y: box.y
        width: box.width
        height: box.height
        edge: root.edge
        tokens: root.t
        tabs: Config.shell.tabs
        shell: Config.shell
        expanded: root.expanded
        contentT: root.contentT
        onExpandRequested: root.expanded = true
        onCollapseRequested: root.expanded = false
    }
}
