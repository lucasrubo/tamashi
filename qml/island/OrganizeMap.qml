import QtQuick
import Tamashi

// A tela em miniatura do Organizar widgets: a ilha onde ela mora, os 8
// lugares da borda (cantos e meio das laterais), as docks na posição salva
// e, arrastando um painel com docks, alvos de "nova dock" ao longo das
// bordas. Cada lugar é uma zona de soltar (win.addZone) e mostra os
// widgets que estão lá, que dá para arrastar de novo.
Item {
    id: map

    required property var win
    readonly property var text: win.text
    readonly property var reg: WidgetRegistry

    // Proporção da tela da ilha, centrada na área.
    readonly property real ratio: {
        const g = Shell.availableGeometry(win.host)
        return g.width > 0 && g.height > 0 ? g.width / g.height : 16 / 9
    }
    readonly property real screenW: Math.min(width, height * ratio)
    readonly property real screenH: screenW / ratio

    readonly property string islandSpot: reg.islandPosition
    // Widgets na ilha que dá para mover (Claude e Config não).
    readonly property var islandWidgets: { void Config.shell; return reg.widgets.filter(w => w.kind !== "fixed" && (reg.placeOf(w.id).where === "island" || reg.placeOf(w.id).alsoIsland)).map(w => w.id) }

    function ax(spot) { return spot.endsWith("left") ? -1 : spot.endsWith("right") ? 1 : 0 }
    function ay(spot) { return spot.startsWith("top") ? -1 : spot.startsWith("bottom") ? 1 : 0 }

    Rectangle {
        id: screenRect
        anchors.centerIn: parent
        width: map.screenW
        height: map.screenH
        radius: 10
        color: Qt.alpha(map.text.primary, 0.04)
        border.width: 1
        border.color: Qt.alpha(map.text.primary, map.win.dragging && map.win.dragFromMap ? 0.3 : 0.12)

        readonly property real zoneW: Math.max(70, width * 0.2)
        readonly property real zoneH: Math.max(34, height * 0.18)

        // Os 8 lugares da borda (o da ilha vira a ilha).
        Repeater {
            model: map.reg.spots
            delegate: Zone {
                id: spotZone
                required property string modelData
                zoneWhere: "edge"
                zoneArg: modelData
                // Uma dock cobre este lugar (nesta tela): indisponível.
                blocked: map.reg.spotBlocked(modelData, map.win.host.extend ? map.win.host.homeScreen : "")
                visible: modelData !== map.islandSpot
                width: screenRect.zoneW
                height: screenRect.zoneH
                x: map.ax(modelData) < 0 ? 6 : map.ax(modelData) > 0 ? screenRect.width - width - 6 : (screenRect.width - width) / 2
                y: map.ay(modelData) < 0 ? 6 : map.ay(modelData) > 0 ? screenRect.height - height - 6 : (screenRect.height - height) / 2
                items: { void Config.shell; return (map.reg.corners[modelData] || []).filter(p => map.reg.placeOf(p).where === "edge") }
                label: ""
            }
        }

        // A ilha, no lugar dela.
        Zone {
            id: islandZone
            zoneWhere: "island"
            zoneArg: null
            readonly property bool vertical: map.islandSpot === "left" || map.islandSpot === "right"
            width: vertical ? Math.max(40, screenRect.width * 0.08) : Math.min(screenRect.width * 0.5, Math.max(140, 30 * map.islandWidgets.length + 60))
            height: vertical ? Math.min(screenRect.height * 0.6, Math.max(100, 30 * map.islandWidgets.length + 40)) : Math.max(38, screenRect.height * 0.12)
            x: map.ax(map.islandSpot) < 0 ? 6 : map.ax(map.islandSpot) > 0 ? screenRect.width - width - 6 : (screenRect.width - width) / 2
            y: map.ay(map.islandSpot) < 0 ? 6 : map.ay(map.islandSpot) > 0 ? screenRect.height - height - 6 : (screenRect.height - height) / 2
            island: true
            items: map.islandWidgets
            label: qsTr("Ilha")
        }

        // Docks (quando existem): uma barra na borda e no ponto dela.
        Repeater {
            model: map.reg.dockList
            delegate: Zone {
                required property var modelData
                readonly property bool side: modelData.edge === "left" || modelData.edge === "right"
                readonly property real off: Math.max(0, Math.min(1, modelData.offset === undefined ? 0.5 : modelData.offset))
                zoneWhere: "dock"
                zoneArg: modelData.id
                dock: true
                // A dock das janelas mostra o Apps também.
                items: { void Config.shell; return (map.reg.placeOf("apps").dock === modelData.id ? ["apps"] : []).concat(map.reg.nameList(modelData.widgets)) }
                label: map.reg.dockName(modelData)
                width: side ? 30 : Math.max(70, 26 * items.length + 50)
                height: side ? Math.max(70, 26 * items.length + 40) : 30
                x: side ? (modelData.edge === "left" ? 2 : screenRect.width - width - 2)
                        : Math.max(2, Math.min(screenRect.width - width - 2, off * screenRect.width - width / 2))
                y: side ? Math.max(2, Math.min(screenRect.height - height - 2, off * screenRect.height - height / 2))
                        : (modelData.edge === "top" ? 2 : screenRect.height - height - 2)
                onClicked: map.win.selectedDock = modelData.id
            }
        }

        // Nova dock: só arrastando um painel, com docks disponíveis.
        Repeater {
            model: map.reg.docksAvailable ? [
                { edge: "top", offset: 0.25 }, { edge: "top", offset: 0.75 },
                { edge: "bottom", offset: 0.25 }, { edge: "bottom", offset: 0.75 },
                { edge: "left", offset: 0.25 }, { edge: "left", offset: 0.75 },
                { edge: "right", offset: 0.25 }, { edge: "right", offset: 0.75 }
            ] : []
            delegate: Zone {
                required property var modelData
                readonly property bool side: modelData.edge === "left" || modelData.edge === "right"
                zoneWhere: "newdock"
                zoneArg: modelData
                visible: map.win.dragging && map.reg.accepts(map.win.dragId, "dock")
                newDock: true
                width: 30
                height: 30
                x: side ? (modelData.edge === "left" ? 2 : screenRect.width - width - 2) : modelData.offset * screenRect.width - width / 2
                y: side ? modelData.offset * screenRect.height - height / 2 : (modelData.edge === "top" ? 2 : screenRect.height - height - 2)
                items: []
                label: ""
            }
        }
    }

    // Uma zona de soltar: fundo que acende arrastando, os widgets dela.
    component Zone: Rectangle {
        id: zone
        property string zoneWhere
        property var zoneArg
        property var items: []
        property string label
        property bool island: false
        property bool dock: false
        property bool newDock: false
        // Lugar da borda coberto por uma dock: apagado, com a dica.
        property bool blocked: false
        signal clicked()
        readonly property bool zoneEnabled: visible
        readonly property bool hot: map.win.hoverZone === zone
        readonly property bool ok: map.win.dragging && map.win.zoneAccepts(map.win.dragId, zone)
        Component.onCompleted: map.win.addZone(zone)
        Component.onDestruction: map.win.removeZone(zone)
        radius: island || dock || newDock ? Math.min(width, height) / 2 : 8
        color: hot && ok ? Qt.alpha(map.text.accent, 0.32)
             : island ? Qt.alpha(map.text.primary, 0.14)
             : dock ? Qt.alpha(map.text.primary, 0.12)
             : newDock ? Qt.alpha(map.text.accent, 0.12)
             : ok ? Qt.alpha(map.text.accent, 0.08)
             : Qt.alpha(map.text.primary, items.length > 0 ? 0.06 : 0.025)
        border.width: hot || (dock && map.win.selectedDock === zoneArg) ? 1.5 : 1
        border.color: hot ? (ok ? map.text.accent : Qt.alpha("#ff4730", 0.7))
                    : dock && map.win.selectedDock === zoneArg ? map.text.accent
                    : map.win.dragging && !ok ? "transparent"
                    : Qt.alpha(map.text.primary, island || dock ? 0.2 : 0.08)
        opacity: blocked ? 0.35 : map.win.dragging && !ok ? 0.45 : 1
        Behavior on color { ColorAnimation { duration: 100 } }

        HoverHandler {
            id: zoneHover
            enabled: zone.blocked
        }
        IconTip {
            anchors.fill: parent
            hovered: zone.blocked && zoneHover.hovered && !map.win.dragging
            text: qsTr("Uma dock está aqui")
            tokens: map.win.t
        }

        MouseArea {
            anchors.fill: parent
            enabled: zone.dock
            cursorShape: zone.dock ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: zone.clicked()
        }
        Text {
            visible: zone.newDock
            anchors.centerIn: parent
            text: "+"
            color: map.text.accent
            font.pixelSize: 16
        }
        Text {
            visible: zone.label !== "" && zone.items.length === 0
            anchors.centerIn: parent
            text: zone.label
            color: map.text.secondary
            font.pixelSize: 11
        }
        // Os widgets deste lugar; arrastar um tira dali.
        Flow {
            anchors.centerIn: parent
            width: Math.min(parent.width - 8, zone.items.length * 26)
            spacing: 2
            Repeater {
                model: zone.items
                delegate: Rectangle {
                    id: chip
                    required property string modelData
                    width: 24
                    height: 24
                    radius: 12
                    color: map.win.dragId === modelData ? Qt.alpha(map.text.accent, 0.4)
                         : chipArea.containsMouse ? Qt.alpha(map.text.primary, 0.16) : Qt.alpha(map.text.primary, 0.08)
                    Text {
                        anchors.centerIn: parent
                        text: map.reg.glyphs[chip.modelData] || "?"
                        font.family: "Segoe Fluent Icons"
                        font.pixelSize: 12
                        color: map.text.primary
                    }
                    MouseArea {
                        id: chipArea
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: Qt.OpenHandCursor
                        property point pressAt
                        onPressed: mouse => pressAt = Qt.point(mouse.x, mouse.y)
                        onPositionChanged: mouse => {
                            if (!pressed)
                                return
                            const p = mapToItem(map.win.dragLayer, mouse.x, mouse.y)
                            if (map.win.dragId === chip.modelData)
                                map.win.dragMove(p)
                            else if (Math.abs(mouse.x - pressAt.x) + Math.abs(mouse.y - pressAt.y) > 4)
                                map.win.beginDrag(chip.modelData, true, p)
                        }
                        onReleased: if (map.win.dragId === chip.modelData) map.win.endDrag()
                        // Clique numa dock: as opções dela.
                        onClicked: if (zone.dock) zone.clicked()
                    }
                    IconTip {
                        anchors.fill: parent
                        hovered: chipArea.containsMouse && !map.win.dragging
                        text: map.reg.names[chip.modelData] || ""
                        tokens: map.win.t
                    }
                }
            }
        }
    }
}
