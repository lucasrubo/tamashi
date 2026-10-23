import QtQuick
import QtQuick.Window
import Tamashi

// Config > Organizar widgets: uma janela própria por cima da ilha (a ilha
// atrás não muda de tamanho). Em cima, a tela em miniatura com a ilha, os
// lugares da borda e as docks; embaixo, todos os widgets, ligados ou não, e
// onde cada um mora. Arrastar da lista (ou do mapa) para um lugar liga ou
// move; arrastar do mapa para fora desliga. Fecha só pelo X; o canto de
// baixo redimensiona e o cabeçalho arrasta.
Window {
    id: win

    required property var host
    readonly property var t: host.t
    readonly property var text: t.text
    readonly property bool light: t.scheme === "light"

    transientParent: host
    screen: host.screen
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    visible: false
    width: 760
    height: 560
    minimumWidth: 520
    minimumHeight: 420
    title: qsTr("Organizar widgets — Tamashi")

    function openOver() {
        if (!visible) {
            const area = Shell.availableGeometry(host)
            win.x = area.x + Math.max(0, (area.width - width) / 2)
            win.y = area.y + Math.max(0, (area.height - height) / 2)
        }
        selectedDock = ""
        show()
        raise()
    }

    // Arraste: o widget e de onde saiu (o mapa desliga ao soltar fora).
    property string dragId: ""
    property bool dragFromMap: false
    property point dragPos
    property var hoverZone: null
    readonly property bool dragging: dragId !== ""
    // Zonas de soltar do mapa (OrganizeMap registra as suas).
    property var zones: []
    function addZone(z) { zones = zones.concat([z]) }
    function removeZone(z) { zones = zones.filter(x => x !== z) }

    function zoneAt(p) {
        // Docks (e nova dock) ganham sempre: a barra delas fica dentro do
        // lugar da borda, e esse lugar coberto pela dock recusa o widget. A
        // ordem da lista não serve (as zonas se registram de novo quando os
        // modelos mudam).
        const under = zones.filter(z => {
            if (!z || !z.visible || !z.zoneEnabled)
                return false
            const q = z.mapFromItem(frame, p.x, p.y)
            return q.x >= 0 && q.y >= 0 && q.x <= z.width && q.y <= z.height
        })
        return under.find(z => z.dock || z.newDock) || under.find(z => !z.blocked) || under[under.length - 1] || null
    }
    function beginDrag(id, fromMap, p) {
        if (!WidgetRegistry.movable(id))
            return
        dragId = id
        dragFromMap = fromMap
        dragPos = p
        hoverZone = zoneAt(p)
    }
    function dragMove(p) {
        dragPos = p
        hoverZone = zoneAt(p)
    }
    function endDrag() {
        const id = dragId
        const z = hoverZone
        const inMap = map.contains(map.mapFromItem(frame, dragPos.x, dragPos.y))
        dragId = ""
        hoverZone = null
        if (z && zoneAccepts(id, z)) {
            if (z.zoneWhere === "newdock")
                WidgetRegistry.newDock(id, z.zoneArg.edge, z.zoneArg.offset)
            else
                WidgetRegistry.moveTo(id, z.zoneWhere, zoneArgOf(z))
        } else if (dragFromMap && !inMap) {
            WidgetRegistry.turnOff(id)
        }
    }
    // O que a zona passa para o WidgetRegistry: lugar da borda com a tela
    // (Estender), dock pelo id.
    function zoneArgOf(z) {
        return z.zoneWhere === "edge" ? { spot: z.zoneArg, screen: host.extend ? host.homeScreen : "" } : z.zoneArg
    }
    // A zona aceita o widget (lugar coberto por uma dock, não).
    function zoneAccepts(id, z) {
        return WidgetRegistry.accepts(id, z.zoneWhere === "newdock" ? "dock" : z.zoneWhere, zoneArgOf(z))
    }
    function zoneLabel(z) {
        if (!z)
            return ""
        if (z.zoneWhere === "island")
            return qsTr("Na ilha")
        if (z.zoneWhere === "edge")
            return WidgetRegistry.spotNames[z.zoneArg]
        if (z.zoneWhere === "dock") {
            const d = WidgetRegistry.dockList.find(x => x.id === z.zoneArg)
            return qsTr("Dock · %1").arg(d && d.name ? d.name : z.zoneArg)
        }
        return qsTr("Nova dock aqui")
    }
    readonly property string hint: {
        if (!dragging)
            return qsTr("Arraste um widget da lista para um lugar do mapa. Do mapa para fora, ele desliga.")
        const name = WidgetRegistry.names[dragId]
        if (hoverZone) {
            if (hoverZone.blocked)
                return qsTr("%1 não vai para %2").arg(name).arg(zoneLabel(hoverZone).toLowerCase()) + " · " + qsTr("Uma dock está aqui")
            return zoneAccepts(dragId, hoverZone) ? name + " → " + zoneLabel(hoverZone)
                                                  : qsTr("%1 não vai para %2").arg(name).arg(zoneLabel(hoverZone).toLowerCase())
        }
        return dragFromMap && !map.contains(map.mapFromItem(frame, dragPos.x, dragPos.y))
            ? qsTr("Soltar aqui desliga %1").arg(name) : qsTr("%1: escolha um lugar").arg(name)
    }

    // Dock clicada no mapa: as opções dela abrem do lado.
    property string selectedDock: ""

    Rectangle {
        id: frame
        anchors.fill: parent
        radius: 14
        color: win.light ? win.t.surface : Qt.darker(win.t.frame.color, 0.85)
        border.width: 1
        border.color: Qt.alpha(win.text.primary, 0.12)

        // Cabeçalho: arrasta a janela; o X fecha.
        Item {
            id: header
            x: 0
            y: 0
            width: parent.width
            height: 46
            MouseArea {
                anchors.fill: parent
                onPressed: win.startSystemMove()
            }
            Text {
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Organizar widgets")
                color: win.text.primary
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }
            Rectangle {
                id: closeButton
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 28
                radius: 14
                color: closeArea.containsMouse ? Qt.alpha(win.text.primary, 0.1) : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: ""
                    font.family: "Segoe Fluent Icons"
                    font.pixelSize: 12
                    color: win.text.secondary
                }
                MouseArea {
                    id: closeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: win.hide()
                }
            }
        }

        OrganizeMap {
            id: map
            win: win
            x: 18
            y: header.height
            width: parent.width - 36
            height: Math.max(150, (parent.height - header.height) * 0.48)
        }

        Text {
            id: hintText
            x: 18
            y: map.y + map.height + 6
            width: parent.width - 36
            height: 20
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: win.hint
            color: win.dragging ? win.text.primary : win.text.secondary
            font.pixelSize: 12
        }

        // Todos os widgets: ícone, nome, onde está e liga/desliga.
        ListView {
            id: list
            x: 12
            y: hintText.y + hintText.height + 8
            width: parent.width - 24
            height: parent.height - y - 14
            clip: true
            interactive: !win.dragging
            boundsBehavior: Flickable.StopAtBounds
            spacing: 2
            model: WidgetRegistry.widgets
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property string wid: modelData.id
                readonly property bool movable: WidgetRegistry.movable(wid)
                readonly property bool on: !WidgetRegistry.isOff(wid)
                width: list.width
                height: 40
                radius: 9
                color: win.dragId === wid ? Qt.alpha(win.text.accent, 0.14)
                     : rowArea.containsMouse && movable ? Qt.alpha(win.text.primary, 0.05) : "transparent"
                opacity: on ? 1 : 0.6
                Text {
                    x: 12
                    width: 22
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.glyph
                    font.family: "Segoe Fluent Icons"
                    font.pixelSize: 15
                    color: row.on ? win.text.primary : win.text.secondary
                }
                Text {
                    x: 44
                    width: parent.width * 0.4 - 44
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.name
                    elide: Text.ElideRight
                    color: win.text.primary
                    font.pixelSize: 13
                }
                Text {
                    x: parent.width * 0.4
                    width: parent.width * 0.6 - 70
                    anchors.verticalCenter: parent.verticalCenter
                    text: { void Config.shell; return WidgetRegistry.placeLabel(row.wid) }
                    elide: Text.ElideRight
                    color: win.text.secondary
                    font.pixelSize: 12
                }
                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: row.movable ? (win.dragId === row.wid ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
                    property point pressAt
                    onPressed: mouse => pressAt = Qt.point(mouse.x, mouse.y)
                    onPositionChanged: mouse => {
                        if (!pressed || !row.movable)
                            return
                        const p = mapToItem(frame, mouse.x, mouse.y)
                        if (win.dragId === row.wid)
                            win.dragMove(p)
                        else if (Math.abs(mouse.x - pressAt.x) + Math.abs(mouse.y - pressAt.y) > 6)
                            win.beginDrag(row.wid, false, p)
                    }
                    onReleased: if (win.dragId === row.wid) win.endDrag()
                    onCanceled: if (win.dragId === row.wid) { win.dragId = ""; win.hoverZone = null }
                }
                // Liga (volta para a ilha) e desliga; Claude e Config: cadeado.
                Toggle {
                    visible: row.movable
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    checked: row.on
                    onToggled: value => value ? WidgetRegistry.moveTo(row.wid, "island") : WidgetRegistry.turnOff(row.wid)
                }
                Text {
                    visible: !row.movable
                    anchors.right: parent.right
                    anchors.rightMargin: 22
                    anchors.verticalCenter: parent.verticalCenter
                    text: ""
                    font.family: "Segoe Fluent Icons"
                    font.pixelSize: 13
                    color: win.text.secondary
                }
            }
        }

        // Opções da dock clicada no mapa.
        Rectangle {
            id: dockPanel
            readonly property var dock: WidgetRegistry.dockList.find(d => d.id === win.selectedDock) || null
            visible: dock !== null
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: header.height
            width: Math.min(360, parent.width - 24)
            height: parent.height - y - 12
            radius: 12
            color: win.light ? win.t.surface : Qt.darker(win.t.frame.color, 0.7)
            border.width: 1
            border.color: Qt.alpha(win.text.primary, 0.14)
            MouseArea { anchors.fill: parent }
            Flickable {
                anchors.fill: parent
                anchors.margins: 14
                contentHeight: dockOptions.implicitHeight
                clip: true
                Column {
                    id: dockOptions
                    width: parent.width
                    spacing: 10
                    Item {
                        width: parent.width
                        height: 26
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: dockPanel.dock ? (dockPanel.dock.name || "Dock") : ""
                            color: win.text.primary
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                        PillButton {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            label: qsTr("Pronto")
                            onClicked: win.selectedDock = ""
                        }
                    }
                    Repeater {
                        model: [
                            { key: "attach", label: qsTr("Encaixe"), options: [{ label: qsTr("Presa"), value: "glued" }, { label: qsTr("Solta"), value: "floating" }] },
                            { key: "behavior", label: qsTr("Comportamento"), options: [{ label: qsTr("Sempre"), value: "always" },
                                { label: qsTr("Escondida"), value: "autohide" }, { label: qsTr("Some c/ maximizada"), value: "maximized" }] },
                            { key: "style", label: qsTr("Estilo"), options: [{ label: qsTr("Moldura"), value: "frame" }, { label: qsTr("Escuro"), value: "dark" },
                                { label: qsTr("Claro"), value: "light" }, { label: qsTr("Vidro"), value: "glass" }] },
                            { key: "shape", label: qsTr("Forma"), options: [{ label: qsTr("Pílula"), value: "pill" }, { label: qsTr("Borda inteira"), value: "full" }] }
                        ]
                        delegate: Column {
                            required property var modelData
                            width: dockOptions.width
                            spacing: 4
                            Text {
                                text: parent.modelData.label
                                color: win.text.secondary
                                font.pixelSize: 11
                            }
                            Flow {
                                width: parent.width
                                spacing: 4
                                Repeater {
                                    model: parent.parent.modelData.options
                                    delegate: PillButton {
                                        required property var modelData
                                        readonly property string key: parent.parent.modelData.key
                                        label: modelData.label
                                        on: dockPanel.dock !== null && dockPanel.dock[key] === modelData.value
                                        onClicked: Docks.set(win.selectedDock, key, modelData.value)
                                    }
                                }
                            }
                        }
                    }
                    PillButton {
                        readonly property bool isWindows: typeof Docks !== "undefined" && Docks.windowsDock === win.selectedDock
                        label: isWindows ? qsTr("Esta é a dock das janelas") : qsTr("Usar como dock das janelas")
                        on: isWindows
                        onClicked: if (!isWindows) Docks.setWindowsDock(win.selectedDock)
                    }
                    PillButton {
                        visible: WidgetRegistry.dockList.length > 1
                        label: qsTr("Apagar dock")
                        onClicked: {
                            const id = win.selectedDock
                            win.selectedDock = ""
                            Docks.remove(id)
                        }
                    }
                }
            }
        }

        // Alça do canto: redimensiona.
        Text {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 3
            text: ""
            rotation: 45
            font.family: "Segoe Fluent Icons"
            font.pixelSize: 9
            color: Qt.alpha(win.text.secondary, 0.6)
        }
        MouseArea {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 18
            height: 18
            cursorShape: Qt.SizeFDiagCursor
            onPressed: win.startSystemResize(Qt.RightEdge | Qt.BottomEdge)
        }
        MouseArea {
            anchors.right: parent.right
            y: 46
            width: 5
            height: parent.height - 46 - 18
            cursorShape: Qt.SizeHorCursor
            onPressed: win.startSystemResize(Qt.RightEdge)
        }
        MouseArea {
            anchors.bottom: parent.bottom
            width: parent.width - 18
            height: 5
            cursorShape: Qt.SizeVerCursor
            onPressed: win.startSystemResize(Qt.BottomEdge)
        }

        // O que está sendo arrastado, embaixo do mouse.
        Rectangle {
            visible: win.dragging
            x: win.dragPos.x - 14
            y: win.dragPos.y - 14
            width: dragLabel.implicitWidth + 44
            height: 28
            radius: 14
            color: Qt.alpha(win.text.accent, 0.9)
            Text {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                text: WidgetRegistry.glyphs[win.dragId] || ""
                font.family: "Segoe Fluent Icons"
                font.pixelSize: 13
                color: win.light ? "white" : win.t.frame.color
            }
            Text {
                id: dragLabel
                x: 32
                anchors.verticalCenter: parent.verticalCenter
                text: WidgetRegistry.names[win.dragId] || ""
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: win.light ? "white" : win.t.frame.color
            }
        }
    }
}
