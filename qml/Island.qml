import QtQuick
import Tamashi

// Conteúdo e gatilhos da ilha. A forma é desenhada pelo shader em Main.qml;
// este item só ocupa o mesmo retângulo.
Item {
    id: island

    required property var tokens
    required property var tabs
    required property var shell
    required property bool expanded
    required property real contentT
    // Borda onde a ilha mora; a moldura ocupa a faixa daquele lado.
    required property string edge

    signal expandRequested()
    signal collapseRequested()

    readonly property var anim: tokens.anim

    readonly property real frameT: tokens.frame.thickness
    readonly property real insetTop: edge === "top" ? frameT : 0
    readonly property real insetBottom: edge === "bottom" ? frameT : 0
    readonly property real insetLeft: edge === "left" ? frameT : 0
    readonly property real insetRight: edge === "right" ? frameT : 0

    // Altura que o conteúdo da aba atual pede; Main.qml usa como alvo da mola.
    // Margem dos dois lados para a Alma no canto não cobrir os apps.
    readonly property real layoutWidth: tokens.island.expanded.width - 36 - 2 * 72
    readonly property real preferredHeight: insetTop + insetBottom + 10 + 30 + 12
                                            + (tabLoader.item ? tabLoader.item.implicitHeight : 0) + 18
    readonly property var text: tokens.text
    property int currentTab: 0
    readonly property string currentName: tabs[currentTab] ?? ""

    // A Pesquisa precisa de teclado: só então a janela aceita foco.
    readonly property bool searchActive: expanded && currentName === "Pesquisa"
    onSearchActiveChanged: {
        Shell.setInteractive(searchActive)
        if (searchActive)
            Qt.callLater(() => { if (tabLoader.item && tabLoader.item.focusInput) tabLoader.item.focusInput() })
    }

    // Win+K: abre direto na Pesquisa; de novo, fecha.
    function toggleSearch() {
        const i = tabs.indexOf("Pesquisa")
        if (i < 0)
            return
        if (searchActive) {
            collapseRequested()
            return
        }
        currentTab = i
        expandRequested()
    }

    clip: true

    function fade(delayMs) {
        const s = anim.durationScale
        return Math.max(0, Math.min(1, (contentT - delayMs * s) / (anim.contentFadeMs * s)))
    }

    // Hover de 80 ms abre; sair da ilha fecha depois de um respiro. Aberta
    // pelo atalho, só fecha sozinha depois que o mouse passou por ela.
    property bool hoverArmed: false
    // Depois de abrir um app a ilha encolhe ainda sob o mouse; sem isto o
    // hover a reabriria. Libera quando o mouse sai.
    property bool hoverSuppressed: false
    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (hovered && island.expanded) island.hoverArmed = true
            if (!hovered) island.hoverSuppressed = false
        }
    }
    Timer {
        interval: island.tokens.island.hoverDelayMs
        running: hover.hovered && !island.expanded && !island.hoverSuppressed
        onTriggered: island.expandRequested()
    }
    Timer {
        interval: island.tokens.island.collapseDelayMs
        running: !hover.hovered && island.expanded && island.hoverArmed && !island.searchActive
        onTriggered: island.collapseRequested()
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (event.angleDelta.y < 0) island.expandRequested()
            else if (event.angleDelta.y > 0) island.collapseRequested()
        }
    }

    // Arrastar para longe da borda abre; de volta para a borda fecha.
    DragHandler {
        target: null
        onActiveTranslationChanged: {
            const th = island.tokens.island.dragThreshold
            const t = activeTranslation
            const away = island.edge === "bottom" ? -t.y : island.edge === "left" ? t.x
                       : island.edge === "right" ? -t.x : t.y
            if (away > th) island.expandRequested()
            else if (away < -th) island.collapseRequested()
        }
    }

    // Recolhida: só um ponto na cor do tema, no meio da faixa da moldura.
    Rectangle {
        id: dot
        readonly property real size: Math.max(4, island.frameT * 0.6)
        x: island.edge === "left" ? (island.frameT - size) / 2
         : island.edge === "right" ? island.width - (island.frameT + size) / 2
         : (island.width - size) / 2
        y: island.edge === "top" ? (island.frameT - size) / 2
         : island.edge === "bottom" ? island.height - (island.frameT + size) / 2
         : (island.height - size) / 2
        width: size
        height: size
        radius: size / 2
        color: island.text.accent
        opacity: (1 - Math.min(1, island.contentT / (60 * island.anim.durationScale))) * (hover.hovered ? 1 : 0.85)
        visible: opacity > 0
        scale: hover.hovered && !island.expanded ? 1.35 : 1
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }

    // Aberta: abas no topo e o painel da aba atual (conteúdo real na fase 2).
    Item {
        anchors.fill: parent
        anchors.topMargin: island.insetTop + 10
        anchors.bottomMargin: island.insetBottom + 18
        anchors.leftMargin: island.insetLeft + 18
        anchors.rightMargin: island.insetRight + 18
        visible: island.contentT > 0

        Row {
            id: tabRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6

            Repeater {
                model: island.tabs
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    readonly property bool current: index === island.currentTab

                    width: label.implicitWidth + 24
                    height: 30
                    radius: height / 2
                    color: current ? Qt.alpha(island.text.accent, 0.18) : (tabHover.hovered ? Qt.alpha(island.text.primary, 0.06) : "transparent")
                    opacity: island.fade(island.anim.contentDelayMs + index * island.anim.contentStaggerMs)
                    transform: Translate { y: (1 - opacity) * -6 }

                    Text {
                        id: label
                        anchors.centerIn: parent
                        text: modelData
                        color: current ? island.text.accent : island.text.secondary
                        font.pixelSize: 13
                        font.weight: current ? Font.DemiBold : Font.Normal
                    }
                    HoverHandler { id: tabHover }
                    TapHandler { onTapped: island.currentTab = index }
                }
            }
        }

        Loader {
            id: tabLoader
            anchors.top: tabRow.bottom
            anchors.topMargin: 12
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            opacity: island.fade(island.anim.contentDelayMs + island.tabs.length * island.anim.contentStaggerMs)
            sourceComponent: island.currentName === "Apps" ? appsTab
                           : island.currentName === "Pesquisa" ? searchTab
                           : island.currentName === "Config" ? configTab
                           : island.currentName === "Calendário" ? calendarTab : placeholder
        }
    }

    Component {
        id: appsTab
        AppsTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            onActivated: {
                alma.play("pulo")
                island.hoverSuppressed = true
                island.collapseRequested()
            }
        }
    }

    Component {
        id: searchTab
        SearchTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            onDone: island.collapseRequested()
        }
    }

    Component {
        id: configTab
        ConfigTab {
            tokens: island.tokens
            shell: island.shell
            layoutWidth: island.layoutWidth
        }
    }

    Component {
        id: calendarTab
        CalendarTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
        }
    }

    Component {
        id: placeholder
        Item {
            implicitHeight: 96
            Text {
                anchors.centerIn: parent
                color: island.text.secondary
                font.pixelSize: 14
                text: (island.tabs[island.currentTab] ?? "") + " · em breve"
            }
        }
    }

    // Alma: só com a ilha aberta, no canto esquerdo.
    readonly property bool mascotOn: (island.shell.mascot || {}).enabled !== false
    Mascot {
        id: alma
        visible: island.mascotOn && island.contentT > 0
        opacity: island.fade(0)
        height: 96
        width: height * 166 / 272
        x: island.insetLeft + 18
        y: island.insetTop
        z: 1
        theme: (island.shell.mascot || {}).theme || "vermelho"

        // O estado acompanha a aba: curiosa (com a interrogação) na Pesquisa.
        restName: island.searchActive ? "curioso" : idle.sleepy ? "soneca" : "respira"
    }

    // Cinco minutos sem abrir a ilha: a Alma cochila. Ao abrir, dá oi.
    QtObject { id: idle; property bool sleepy: false }
    Timer {
        interval: 5 * 60 * 1000
        running: !island.expanded
        onTriggered: idle.sleepy = true
    }
    onExpandedChanged: {
        hoverArmed = expanded && hover.hovered
        if (expanded) {
            idle.sleepy = false
            alma.play("oi")
        }
    }
}
