pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Tamashi

// Uma dock (Main.qml cria uma por item de Docks.list): janela própria, sem
// moldura, sempre no topo e sem foco, na tela dela, do tamanho da dock (mais
// as curvas de encaixe). Mostra os apps dela (DockApps) em blocos.
Window {
    id: root

    required property string dockId

    // Config desta dock (já normalizada pelo Docks); some da lista um pouco
    // antes da janela: até lá, o padrão.
    readonly property var cfg: Docks.list.find(d => d && d.id === dockId) || ({})
    readonly property string edge: cfg.edge || "bottom"
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property bool glued: cfg.attach !== "floating"
    readonly property bool floating: !glued
    readonly property string style: cfg.style || "frame"
    readonly property bool full: cfg.shape === "full"
    readonly property int iconSize: cfg.iconSize || 40
    readonly property real offset: cfg.offset === undefined ? 0.5 : cfg.offset

    // Gancho para os comportamentos (autohide, maximizada): por ora sempre à mostra.
    property bool shown: true

    readonly property var t: Config.tokens
    // RimEffect lê o aro da ilha solta daqui.
    readonly property var islandCfg: Config.shell.island || {}

    // Tela pelo nome gravado; senão a principal; senão a primeira que houver.
    // A lista de telas pode vir com itens null (troca de monitor): pula.
    readonly property var targetScreen: {
        const ss = Qt.application.screens
        const named = n => ss.find(s => s && s.name === n) || null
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

    // Cores do estilo: fundo, aro (transparente = sem) e texto/pontos.
    readonly property bool glassOn: style === "glass" && glassApplied
    property bool glassApplied: false
    readonly property color fill: style === "dark" ? "#141416"
                                : style === "light" ? "#f4f4f6"
                                // Com o desfoque do DWM a cor já vem dele (0x99202020).
                                : style === "glass" ? (glassApplied ? Qt.rgba(1, 1, 1, 0.02) : "#20202299")
                                : Qt.alpha(t.frame.color, frameOpacity)
    readonly property color rimColor: style === "dark" ? "#ffffff1a"
                                    : style === "light" ? "#0000001a"
                                    : style === "glass" ? "#ffffff26" : "transparent"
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
    readonly property real contentLong: Math.max(1, apps.count) * cell + 2 * pad
    // Pílula: o tamanho dos apps; cheia: a borda toda.
    readonly property real bodyLong: full ? usable : Math.min(usable, Math.max(depth, contentLong))
    // Centro pelo offset, preso para a dock (e as curvas) caber entre os cantos.
    readonly property real center: {
        const want = limitStart + offset * (limitEnd - limitStart)
        const lo = limitStart + fillet + bodyLong / 2, hi = limitEnd - fillet - bodyLong / 2
        return hi < lo ? (lo + hi) / 2 : Math.max(lo, Math.min(hi, want))
    }

    // Janela: o corpo da dock, as curvas de encaixe dos dois lados e a faixa coberta.
    readonly property real winLong: bodyLong + 2 * fillet
    readonly property real winDeep: depth + overlap
    readonly property real alongPos: Math.round(center - bodyLong / 2 - fillet)
    readonly property real acrossPos: edge === "bottom" || edge === "right" ? Math.round(screenDeep - gap - depth)
                                                                          : Math.round(gap - overlap)
    readonly property real winX: (targetScreen ? targetScreen.virtualX : 0) + (vertical ? acrossPos : alongPos)
    readonly property real winY: (targetScreen ? targetScreen.virtualY : 0) + (vertical ? alongPos : acrossPos)
    x: winX
    y: winY
    width: Math.max(1, Math.round(vertical ? winDeep : winLong))
    height: Math.max(1, Math.round(vertical ? winLong : winDeep))

    // Corpo da dock dentro da janela (sem as curvas e a faixa).
    readonly property rect bodyRect: vertical
        ? Qt.rect(edge === "left" ? overlap : 0, fillet, depth, bodyLong)
        : Qt.rect(fillet, edge === "top" ? overlap : 0, bodyLong, depth)
    // O mesmo na tela (o menu abre do lado de dentro dele).
    readonly property rect bodyGlobal: Qt.rect(winX + bodyRect.x, winY + bodyRect.y, bodyRect.width, bodyRect.height)

    visible: shown && targetScreen !== null
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    title: "Tamashi Dock"

    // Área de clique: a caixa da janela (corpo e curvas; o recorte também
    // corta o desenho, então não pode ser menor que ele).
    // Vidro: o desfoque do DWM cobre a região inteira da janela, então a
    // região tem o formato da dock (sem curvas de encaixe nem faixa no vidro,
    // o recorte não corta nada do desenho): cantos de dentro redondos na
    // presa, os quatro na solta.
    readonly property int roundCorners: floating ? 15
                                      : edge === "bottom" ? 1 | 2 : edge === "top" ? 4 | 8
                                      : edge === "left" ? 2 | 8 : 1 | 4
    function applyMask() {
        if (style === "glass")
            Docks.setGlassRegion(root, bodyRect, radius, roundCorners)
        else
            Shell.setInputRegion(root, Qt.rect(0, 0, 0, 0), 0, Qt.rect(0, 0, width, height), [])
    }
    onWidthChanged: applyMask()
    onHeightChanged: applyMask()
    onBodyRectChanged: applyMask()
    onRadiusChanged: applyMask()
    onRoundCornersChanged: applyMask()

    // Vidro: o desfoque do DWM atrás da janela; sem ele, só a cor translúcida.
    function applyGlass() {
        if (style === "glass")
            glassApplied = Docks.setGlass(root, true)
        else if (glassApplied)
            glassApplied = Docks.setGlass(root, false)
    }
    onStyleChanged: { applyMask(); applyGlass() }
    onVisibleChanged: if (visible) { applyMask(); applyGlass() }
    Component.onCompleted: { applyMask(); applyGlass() }

    // Apps desta dock (janelas dela e os fixados dela).
    property DockApps apps: DockApps { dock: root.dockId }

    // Arraste de um bloco (reordenar) e menu: o DockTile usa daqui.
    property Item dragItem: null
    property bool justDragged: false
    readonly property ListView listItem: list
    readonly property bool menuOpen: itemMenu.visible
    function openMenu(tile, windowsOnly) {
        itemMenu.openFor(tile, windowsOnly)
    }
    // Casa da lista sob o ponto (coordenadas do conteúdo da lista), ou -1.
    function slotAt(x, y) {
        const i = Math.floor((vertical ? y : x) / cell)
        return i >= 0 && i < list.count ? i : -1
    }

    // Fundo: desenhado como se a dock estivesse embaixo (a faixa da moldura
    // abaixo dela) e girado para a borda dela.
    Item {
        id: bg
        width: root.winLong
        height: root.winDeep
        x: (root.width - width) / 2
        y: (root.height - height) / 2
        rotation: root.edge === "top" ? 180 : root.edge === "left" ? 90 : root.edge === "right" ? -90 : 0

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: root.fill
                strokeColor: root.rimColor
                strokeWidth: 1
                // Corpo de 0 a D; com a faixa coberta, de D a D + faixa.
                // Presa: cantos de dentro redondos, os da borda retos, e as
                // curvas côncavas de encaixe nas pontas. Solta: quatro cantos.
                PathSvg {
                    path: {
                        const f = root.fillet, D = root.depth, ov = root.overlap, r = root.radius
                        const x0 = f, x1 = f + root.bodyLong
                        let p
                        if (root.floating) {
                            p = `M ${x0} ${D - r}`
                        } else {
                            p = `M 0 ${D + ov}`
                            p += f > 0 ? ` L 0 ${D} A ${f} ${f} 0 0 0 ${x0} ${D - f}` : ` L ${x0} ${D}`
                        }
                        p += ` L ${x0} ${r} A ${r} ${r} 0 0 1 ${x0 + r} 0`
                        p += ` L ${x1 - r} 0 A ${r} ${r} 0 0 1 ${x1} ${r}`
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
                }
            }
        }
    }

    // Aro da ilha solta (Config > Aparência) na dock solta do estilo frame.
    RimEffect {
        host: root
        shape: root.bodyRect
        withBubbles: false
        islandRadius: root.radius
        visible: root.floating && root.style === "frame" && root.bodyRect.width > 1
    }

    // Os apps: em linha nas bordas de cima e de baixo, em coluna nas laterais.
    // Na cheia, o conteúdo fica centrado no offset dentro do corpo.
    ListView {
        id: list
        readonly property real span: Math.min(count * root.cell, root.bodyLong - 2 * root.pad)
        readonly property real lead: {
            const room = root.bodyLong - 2 * root.pad - span
            return root.pad + (root.full ? Math.max(0, Math.min(room, root.offset * root.bodyLong - root.pad - span / 2)) : room / 2)
        }
        x: root.vertical ? root.bodyRect.x : root.bodyRect.x + lead
        y: root.vertical ? root.bodyRect.y + lead : root.bodyRect.y
        width: root.vertical ? root.depth : span
        height: root.vertical ? span : root.depth
        orientation: root.vertical ? ListView.Vertical : ListView.Horizontal
        interactive: false
        clip: true
        model: root.apps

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

    DockItemMenu {
        id: itemMenu
        dock: root
    }
}
