import QtQuick
import QtQuick.Window
import Tamashi

// Menu do botão direito num painel da ilha (sino, bandeja, Claude, energia,
// controles, hora, bolha do som) ou num canto: enviar o painel para um lugar
// da borda, numa mini tela igual à da Posição da ilha (Config), ou trazer de
// volta para a ilha. Em Estender (Config > Telas), uma mini tela por
// monitor, lado a lado: o clique escolhe a tela e o lugar. Janela própria, como o menu dos apps, para não ser
// cortada pela ilha; fecha ao clicar fora.
Window {
    id: menu

    required property var host
    property string panel: ""
    readonly property var t: host.t
    readonly property string current: host.cornerOf(panel)
    // Tela onde o painel está (Estender; "" = repetido em todas).
    readonly property string currentScreen: current !== "" && host.extend ? host.screenOf(panel) : ""
    // Mini telas: uma por monitor, da esquerda para a direita (Estender);
    // repetindo, uma só, valendo para todas.
    readonly property var screenList: {
        if (!host.extend)
            return [{ name: "", label: "", primary: true }]
        const list = Qt.application.screens.filter(s => s).sort((a, b) => a.virtualX - b.virtualX || a.virtualY - b.virtualY)
        return list.map((sc, i) => ({ name: sc.name, label: qsTr("Tela %1").arg(i + 1), primary: sc.name === Shell.primaryScreen }))
    }
    readonly property bool multi: screenList.length > 1
    // Tem ilha naquela tela (a casa dela fica ocupada).
    function islandOn(screen) {
        return host.screensCfg.island !== "primary" || screen === "" || screen === Shell.primaryScreen
    }
    // Painéis num lugar daquela tela (fora este).
    function occupants(screen, spot) {
        return (host.allCorners[spot] || []).filter(p => p !== menu.panel && (screen === "" || host.screenOf(p) === screen))
    }
    readonly property bool isButton: host.buttonList.indexOf(panel) >= 0

    readonly property var cornerNames: ({
        "top-left": qsTr("Canto superior esquerdo"), "top": qsTr("Em cima, no meio"), "top-right": qsTr("Canto superior direito"),
        "left": qsTr("Na esquerda, no meio"), "right": qsTr("Na direita, no meio"),
        "bottom-left": qsTr("Canto inferior esquerdo"), "bottom": qsTr("Embaixo, no meio"), "bottom-right": qsTr("Canto inferior direito")
    })
    // Abaixo da mini tela, já fora da ilha: virar botão e voltar para ela.
    readonly property var actions: (current === "" ? [] : [
        { corner: "#button", label: isButton ? qsTr("Virar painel") : qsTr("Virar botão"), glyph: isButton ? "" : "" },
        { corner: "", label: qsTr("Voltar para a ilha"), glyph: "\uE80F" }
    ]).concat([{ corner: "#organize", label: qsTr("Organizar widgets…"), glyph: "" }])
    // Casa sob o mouse na mini tela ("" = nenhuma): a linha de baixo diz
    // que lugar é e quem já está lá (o painel entra junto, empilhado).
    property string hoverSpot: ""
    property string hoverScreen: ""
    function screenLabel(name) {
        const sc = screenList.find(x => x.name === name)
        return multi && sc ? sc.label + " · " : ""
    }
    // Lugar coberto por uma dock naquela tela (WidgetRegistry.spotBlocked).
    function blockedOn(screen, spot) {
        return WidgetRegistry.spotBlocked(spot, screen)
    }
    readonly property string hint: {
        if (hoverSpot !== "" && blockedOn(hoverScreen, hoverSpot))
            return screenLabel(hoverScreen) + cornerNames[hoverSpot] + " · " + qsTr("Uma dock está aqui")
        if (hoverSpot === "")
            return current !== "" ? screenLabel(currentScreen) + qsTr("%1 (aqui)").arg(cornerNames[current]) : qsTr("Escolha um lugar da borda")
        const occupant = occupants(hoverScreen, hoverSpot).map(p => host.panelNames[p]).join(", ")
        return screenLabel(hoverScreen) + cornerNames[hoverSpot] + (occupant ? qsTr(" · com %1").arg(occupant) : "")
    }

    // Com várias telas as casas encolhem um pouco para caber lado a lado.
    readonly property real cellW: screenList.length > 2 ? 34 : 44
    readonly property real cellH: screenList.length > 2 ? 24 : 30
    readonly property real screenW: 3 * cellW + 12
    readonly property real labelH: multi ? 18 : 0

    transientParent: host
    screen: host.screen
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    visible: false
    width: Math.max(250, screenList.length * (screenW + 8) + 16)
    height: 8 + 24 + labelH + 3 * cellH + 12 + 6 + 20 + (actions.length > 0 ? 6 + actions.length * 30 : 0) + 8
    onVisibleChanged: {
        Shell.watchPressOutside(menu, visible)
        if (!visible) {
            hoverSpot = ""
            hoverScreen = ""
        }
    }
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
                text: qsTr("Enviar %1 para").arg(menu.host.panelNames[menu.panel] || "")
                color: menu.t.text.secondary
                font.pixelSize: 11
            }

            // Mini tela: a ilha (pílula clara) onde mora, o painel (pílula
            // de destaque) onde está; os outros pontos são lugares livres,
            // mais fortes se já têm painel. Em Estender, uma por monitor,
            // com o nome em cima (a principal marcada).
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                Repeater {
                    model: menu.screenList
                    delegate: Column {
                        id: mini
                        required property var modelData
                        readonly property string screenName: modelData.name
                        Text {
                            visible: menu.multi
                            width: menu.screenW
                            height: menu.labelH
                            horizontalAlignment: Text.AlignHCenter
                            text: mini.modelData.label + (mini.modelData.primary ? qsTr(" · principal") : "")
                            color: mini.modelData.primary ? menu.t.text.primary : menu.t.text.secondary
                            font.pixelSize: 11
                            font.weight: mini.modelData.primary ? Font.DemiBold : Font.Normal
                        }
                        Rectangle {
                            width: menu.screenW
                            height: 3 * menu.cellH + 12
                            radius: 10
                            color: Qt.alpha(menu.t.text.primary, 0.04)
                            border.width: 1
                            border.color: menu.multi && mini.modelData.primary ? Qt.alpha(menu.t.text.accent, 0.45)
                                                                               : Qt.alpha(menu.t.text.primary, 0.12)
                            Grid {
                                anchors.centerIn: parent
                                columns: 3
                                Repeater {
                                    model: ["top-left", "top", "top-right", "left", "", "right",
                                            "bottom-left", "bottom", "bottom-right"]
                                    delegate: Item {
                                        id: cell
                                        required property string modelData
                                        // O meio fica vazio, mas ocupa a casa: o Grid
                                        // pula itens invisíveis e desalinharia a tela.
                                        readonly property bool slot: modelData !== ""
                                        readonly property bool island: slot && modelData === menu.host.position && menu.islandOn(mini.screenName)
                                        readonly property bool here: slot && modelData === menu.current && menu.currentScreen === mini.screenName
                                        // Coberto por uma dock: apagado, só a dica ao passar o mouse.
                                        readonly property bool blocked: slot && !island && !here && menu.blockedOn(mini.screenName, modelData)
                                        readonly property bool free: slot && !island && !here && !blocked
                                        readonly property bool taken: free && menu.occupants(mini.screenName, modelData).length > 0
                                        width: menu.cellW
                                        height: menu.cellH
                                        Rectangle {
                                            visible: cell.slot
                                            anchors.centerIn: parent
                                            width: cell.island ? 22 : cell.here ? 16 : cellArea.containsMouse && cell.free ? 12 : 8
                                            height: cell.island || cell.here ? 9 : cellArea.containsMouse && cell.free ? 8 : 6
                                            radius: height / 2
                                            color: cell.blocked ? Qt.alpha(menu.t.text.primary, 0.08)
                                                 : cell.here || cellArea.containsMouse ? menu.t.text.accent
                                                 : cell.island ? Qt.alpha(menu.t.text.primary, 0.55)
                                                 : Qt.alpha(menu.t.text.primary, cell.taken ? 0.45 : 0.2)
                                            Behavior on width { NumberAnimation { duration: 100 } }
                                        }
                                        MouseArea {
                                            id: cellArea
                                            anchors.fill: parent
                                            enabled: cell.free || cell.blocked
                                            hoverEnabled: true
                                            cursorShape: cell.free ? Qt.PointingHandCursor : Qt.ForbiddenCursor
                                            onContainsMouseChanged: {
                                                if (containsMouse) {
                                                    menu.hoverSpot = cell.modelData
                                                    menu.hoverScreen = mini.screenName
                                                } else if (menu.hoverSpot === cell.modelData && menu.hoverScreen === mini.screenName) {
                                                    menu.hoverSpot = ""
                                                }
                                            }
                                            onClicked: {
                                                if (!cell.free)
                                                    return
                                                menu.visible = false
                                                menu.host.dock(menu.panel, cell.modelData, mini.screenName)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Item { width: 1; height: 6 }
            Text {
                width: parent.width
                height: 20
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: menu.hint
                elide: Text.ElideRight
                color: menu.hoverSpot !== "" ? menu.t.text.primary : menu.t.text.secondary
                font.pixelSize: 11
            }
            Item { width: 1; height: menu.actions.length > 0 ? 6 : 0 }
            Repeater {
                model: menu.actions
                delegate: Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 30
                    radius: 8
                    color: area.containsMouse ? Qt.alpha(menu.t.text.accent, 0.16) : "transparent"
                    Text {
                        x: 10
                        width: 18
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.glyph
                        font.family: "Segoe Fluent Icons"
                        font.pixelSize: 12
                        color: menu.t.text.secondary
                    }
                    Text {
                        x: 34
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.label
                        color: menu.t.text.primary
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            menu.visible = false
                            if (parent.modelData.corner === "#organize")
                                Qt.callLater(menu.host.openOrganize)
                            else if (parent.modelData.corner === "#button")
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
