import QtQuick
import QtQuick.Window
import Tamashi

// Menu do botão direito num painel da ilha (sino, bandeja, Claude, energia,
// controles, hora, bolha do som) ou num canto: enviar o painel para um canto
// da tela, ou trazer de volta para a ilha. Janela própria, como o menu dos
// apps, para não ser cortada pela ilha; fecha ao clicar fora.
Window {
    id: menu

    required property var host
    property string panel: ""
    readonly property var t: host.t
    readonly property string current: host.cornerOf(panel)
    readonly property bool isButton: host.buttonList.indexOf(panel) >= 0

    readonly property var cornerNames: ({
        "top-left": "Canto superior esquerdo", "top": "Em cima, no meio", "top-right": "Canto superior direito",
        "left": "Na esquerda, no meio", "right": "Na direita, no meio",
        "bottom-left": "Canto inferior esquerdo", "bottom": "Embaixo, no meio", "bottom-right": "Canto inferior direito"
    })
    readonly property var cornerGlyphs: ({ "top-left": "↖", "top": "↑", "top-right": "↗", "left": "←", "right": "→",
                                           "bottom-left": "↙", "bottom": "↓", "bottom-right": "↘" })
    // Os lugares livres da ilha (o dela não), e voltar, se já está fora.
    readonly property var options: {
        const out = []
        for (const c of menu.host.spots) {
            if (c !== host.position)
                out.push({ corner: c, label: cornerNames[c], glyph: cornerGlyphs[c],
                           occupant: (host.corners[c] || []).filter(p => p !== menu.panel).map(p => host.panelNames[p]).join(", ") })
        }
        if (current !== "") {
            out.push({ corner: "#button", label: isButton ? "Virar painel" : "Virar botão", glyph: isButton ? "▭" : "◉", occupant: "" })
            out.push({ corner: "", label: "Voltar para a ilha", glyph: "⌂", occupant: "" })
        }
        return out
    }

    transientParent: host
    screen: host.screen
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    visible: false
    width: 250
    height: 8 + 24 + options.length * 30 + 8
    onVisibleChanged: Shell.watchPressOutside(menu, visible)
    Component.onDestruction: Shell.watchPressOutside(menu, false)
    Connections {
        target: Shell
        enabled: menu.visible
        function onPressedOutside() { menu.visible = false }
    }

    // x, y: ponto do clique na tela (px lógicos). Dentro da área útil da tela.
    function openFor(p, x, y) {
        if (!host.panelNames[p])
            return
        panel = p
        const m = 8
        const area = Shell.availableGeometry(host)
        menu.x = Math.max(area.x + m, Math.min(x, area.x + area.width - m - width))
        menu.y = Math.max(area.y + m, y + height > area.y + area.height - m ? y - height : y)
        menu.show()
        menu.raise()
    }

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: menu.t.scheme === "light" ? menu.t.surface : Qt.darker(menu.t.frame.color, 0.85)
        border.width: 1
        border.color: Qt.alpha(menu.t.text.primary, 0.1)

        Column {
            x: 4
            y: 8
            width: parent.width - 8
            Text {
                x: 10
                height: 24
                verticalAlignment: Text.AlignVCenter
                text: "Enviar " + (menu.host.panelNames[menu.panel] || "") + " para"
                color: menu.t.text.secondary
                font.pixelSize: 11
            }
            Repeater {
                model: menu.options
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool here: modelData.corner !== "" && modelData.corner === menu.current
                    width: parent.width
                    height: 30
                    radius: 8
                    color: area.containsMouse && !here ? Qt.alpha(menu.t.text.accent, 0.16) : "transparent"
                    Text {
                        x: 10
                        width: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.glyph
                        color: menu.t.text.secondary
                        font.pixelSize: 13
                    }
                    Text {
                        x: 34
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.label
                        color: parent.here ? menu.t.text.accent : menu.t.text.primary
                        font.pixelSize: 12
                    }
                    // Quem já está naquele lugar (o painel entra junto, empilhado).
                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.here ? "aqui" : parent.modelData.occupant ? "+ " + parent.modelData.occupant : ""
                        color: menu.t.text.secondary
                        font.pixelSize: 10
                    }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !parent.here
                        onClicked: {
                            menu.visible = false
                            if (parent.modelData.corner === "#button")
                                menu.host.setButton(menu.panel, !menu.isButton)
                            else
                                menu.host.dock(menu.panel, parent.modelData.corner)
                        }
                    }
                }
            }
        }
    }
}
