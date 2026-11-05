import QtQuick
import QtQuick.Effects
import Tamashi

// Botão redondo de um widget na dock, depois dos apps: o glifo do painel (a
// mídia mostra a capa com algo tocando), o número da CPU, memória ou bateria
// (como as bolhas) ou a lupa da Pesquisa. Clique abre o painel no popover
// grudado na dock (de novo, fecha); a Pesquisa abre a da ilha.
Item {
    id: button

    required property string panel
    // A DockWindow: cores, tamanho e o popover.
    required property var dock

    readonly property bool isStat: panel === "cpu" || panel === "ram" || panel === "battery"
    // Atalho (Adicionar widget ▸ Atalho…): {type, target, name, icon}.
    readonly property var shortcut: panel.startsWith("shortcut:") ? Pins.shortcut(panel) : null
    readonly property bool open: dock.popoverButton === panel
    readonly property bool hovered: area.containsMouse
    // Mouse no botão: um clique fora do popover aqui não fecha (o botão decide).
    onHoveredChanged: {
        if (hovered)
            dock.hoveredWidget = button
        else if (dock.hoveredWidget === button)
            dock.hoveredWidget = null
    }
    Component.onDestruction: if (dock.hoveredWidget === button) dock.hoveredWidget = null

    width: dock.vertical ? dock.depth : dock.cell
    height: dock.vertical ? dock.cell : dock.depth

    Rectangle {
        id: disc
        anchors.centerIn: parent
        width: button.dock.iconSize
        height: width
        radius: width / 2
        color: button.open ? Qt.alpha(button.dock.accent, 0.25)
             : area.containsMouse ? Qt.alpha(button.dock.fg, 0.16) : Qt.alpha(button.dock.fg, 0.08)
        border.width: button.open ? 1 : 0
        border.color: Qt.alpha(button.dock.accent, 0.8)
        Behavior on color { ColorAnimation { duration: 120 } }

        // Mídia tocando: a capa ocupa o círculo inteiro, recortada redonda.
        readonly property bool showCover: button.panel === "media" && Media.playing && Media.cover !== ""
        Image {
            id: cover
            anchors.fill: parent
            visible: false
            source: disc.showCover ? Media.cover : ""
            sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(height * Screen.devicePixelRatio))
            fillMode: Image.PreserveAspectCrop
            smooth: true
            mipmap: true
        }
        Rectangle {
            id: coverMask
            anchors.fill: parent
            radius: width / 2
            visible: false
            layer.enabled: true
            layer.smooth: true
        }
        MultiEffect {
            anchors.fill: parent
            visible: disc.showCover
            source: cover
            maskEnabled: true
            maskSource: coverMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
        // Aberto: o anel de destaque por cima da capa (a do disco fica embaixo dela).
        Rectangle {
            anchors.fill: parent
            visible: disc.showCover && button.open
            radius: width / 2
            color: "transparent"
            border.width: 1.5
            border.color: Qt.alpha(button.dock.accent, 0.9)
        }
        // CPU, memória e bateria: o número, na cor de destaque (bateria baixa
        // em vermelho, carregando em verde).
        Text {
            anchors.centerIn: parent
            visible: button.isStat
            readonly property int value: button.panel === "cpu" ? Math.round(SystemStats.cpu * 100)
                                       : button.panel === "ram" ? Math.round(SystemStats.ram * 100)
                                       : SystemStats.battery
            text: value < 0 ? "—" : value
            color: button.panel === "battery" && SystemStats.charging ? "#88e7c0"
                 : button.panel === "battery" && value >= 0 && value <= 15 ? "#ff4730" : button.dock.accent
            font.pixelSize: Math.round(button.dock.iconSize * (value >= 100 ? 0.28 : 0.34))
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }
        // Atalho: o ícone do app.
        AppIcon {
            anchors.centerIn: parent
            visible: button.shortcut !== null
            width: Math.round(disc.width * 0.62)
            height: width
            icon: button.shortcut ? button.shortcut.icon : ""
            sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio), Math.round(width * Screen.devicePixelRatio))
            asynchronous: true
            smooth: true
            mipmap: true
        }
        Text {
            anchors.centerIn: parent
            visible: !disc.showCover && !button.isStat && button.shortcut === null
            text: Panels.glyphs[button.panel] || Panels.dockGlyphs[button.panel] || ""
            font.family: "Segoe Fluent Icons"
            font.pixelSize: Math.round(button.dock.iconSize * 0.42)
            color: button.open ? button.dock.accent : button.dock.fg
        }
    }

    // Notificação não vista: ponto vermelho no botão das Notificações.
    Rectangle {
        visible: button.panel === "notifications" && Notifications.unread > 0
        x: disc.x + disc.width - width + 1
        y: disc.y - 1
        width: 8
        height: 8
        radius: 4
        color: "#ff4730"
    }

    // Só o esquerdo: o direito passa para o fundo (menu da dock). No atalho,
    // o direito abre o mesmo menu com "Tirar este atalho" em cima.
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: button.shortcut !== null ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
        // Nada que abra programa aqui dentro: Pesquisa e Gerenciador de
        // Tarefas saem depois do clique (sinal enfileirado, openLater).
        onClicked: mouse => {
            if (button.shortcut !== null) {
                button.dock.closePopover()
                if (mouse.button === Qt.RightButton) {
                    const g = mapToGlobal(mouse.x, mouse.y)
                    button.dock.openShortcutMenu(Qt.point(g.x, g.y), button.panel)
                } else {
                    Pins.open(button.shortcut)
                }
            } else if (button.panel === "search") {
                button.dock.closePopover()
                Shell.requestSearch()
            } else if (button.panel === "cpu" || button.panel === "ram") {
                button.dock.closePopover()
                Pins.open({ type: "app", target: "taskmgr.exe" })
            } else if (button.panel === "config") {
                button.dock.closePopover()
                button.dock.openConfig("")
            } else if (button.panel === "battery") {
                // Bateria: o painel de Energia.
                button.dock.togglePopover("power", button.panel)
            } else {
                button.dock.togglePopover(button.panel, button.panel)
            }
        }
    }

    IconTip {
        text: button.shortcut !== null ? button.shortcut.name : qsTranslate("Names", Panels.nameOf(button.panel))
        hovered: area.containsMouse && !button.open && !button.dock.menuOpen
        above: button.dock.edge === "bottom"
        tokens: button.dock.t
    }
}
