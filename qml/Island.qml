import QtQuick

// Conteúdo e gatilhos da ilha. A forma é desenhada pelo shader em Main.qml;
// este item só ocupa o mesmo retângulo.
Item {
    id: island

    required property var tokens
    required property var tabs
    required property bool expanded
    required property bool hoverOnly
    required property real contentT

    signal expandRequested()
    signal collapseRequested()

    readonly property var anim: tokens.anim

    // Altura que o conteúdo da aba atual pede; Main.qml usa como alvo da mola.
    readonly property real layoutWidth: tokens.island.expanded.width - 36
    readonly property real preferredHeight: tokens.frame.thickness + 10 + 30 + 12
                                            + (tabLoader.item ? tabLoader.item.implicitHeight : 0) + 18
    readonly property var text: tokens.text
    property int currentTab: 0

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
    onExpandedChanged: hoverArmed = expanded && hover.hovered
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
        running: !hover.hovered && island.expanded && island.hoverArmed
        onTriggered: island.collapseRequested()
    }

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            if (event.angleDelta.y < 0) island.expandRequested()
            else if (event.angleDelta.y > 0) island.collapseRequested()
        }
    }

    DragHandler {
        target: null
        yAxis.enabled: true
        xAxis.enabled: false
        onActiveTranslationChanged: {
            const th = island.tokens.island.dragThreshold
            if (activeTranslation.y > th) island.expandRequested()
            else if (activeTranslation.y < -th) island.collapseRequested()
        }
    }

    // Recolhida: relógio no centro da parte visível (abaixo da moldura).
    Text {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
        y: island.tokens.frame.thickness / 2 + (island.tokens.island.collapsed.height - height) / 2
        opacity: 1 - Math.min(1, island.contentT / (60 * island.anim.durationScale))
        visible: opacity > 0 && !island.hoverOnly
        color: island.text.primary
        font.pixelSize: 13
        font.weight: Font.DemiBold
        text: Qt.formatTime(now.date, "HH:mm")

        QtObject { id: now; property date date: new Date() }
        Timer {
            interval: 1000; running: true; repeat: true
            onTriggered: now.date = new Date()
        }
    }

    // Aberta: abas no topo e o painel da aba atual (conteúdo real na fase 2).
    Item {
        anchors.fill: parent
        anchors.topMargin: island.tokens.frame.thickness + 10
        anchors.margins: 18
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
            sourceComponent: island.tabs[island.currentTab] === "Apps" ? appsTab : placeholder
        }
    }

    Component {
        id: appsTab
        AppsTab {
            tokens: island.tokens
            layoutWidth: island.layoutWidth
            onActivated: {
                island.hoverSuppressed = true
                island.collapseRequested()
            }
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
}
