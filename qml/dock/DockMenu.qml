pragma ComponentBehavior: Bound

import QtQuick
import Tamashi

// Menu do clique direito no fundo da dock (fora dos blocos): comportamento,
// estilo, forma, presa/solta, travar, tamanho dos ícones, mostrar apps,
// adicionar widget, tela, dock das janelas, nova (com apps ou só de
// widgets), apagar e a Config. Mesmo visual do menu do bloco (DockItemMenu); os
// submenus abrem logo abaixo da linha, um por vez. Fecha com um clique fora
// ou o app perder/ganhar foco.
Window {
    id: menu

    // A DockWindow dona do menu.
    required property var dock
    readonly property var tokens: dock.t
    readonly property var text: tokens.text

    // Submenu aberto (o "what" da linha), ou "".
    property string openSub: ""

    transientParent: dock
    screen: dock.screen
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    visible: false
    onVisibleChanged: {
        Shell.watchPressOutside(menu, visible)
        if (!visible)
            openSub = ""
    }
    Component.onDestruction: Shell.watchPressOutside(menu, false)

    Connections {
        target: Qt.application
        function onStateChanged() { menu.visible = false }
    }
    Connections {
        target: Shell
        enabled: menu.visible
        function onPressedOutside() { menu.visible = false }
    }

    // Telas da esquerda para a direita (como no menu de mandar um painel).
    readonly property var screenList: {
        const list = Qt.application.screens.filter(s => s).sort((a, b) => a.virtualX - b.virtualX || a.virtualY - b.virtualY)
        return list.map((sc, i) => ({
            value: sc.name,
            label: sc.name === Shell.primaryScreen ? qsTr("Tela %1 (principal)").arg(i + 1) : qsTr("Tela %1").arg(i + 1)
        }))
    }
    readonly property bool isWindowsDock: Docks.windowsDock === dock.dockId
    // Widgets que a dock aceita e que não estão nela (de outra dock, da
    // borda ou da ilha: placeWidget tira de lá). Mesma ordem do dockcore.
    readonly property var addable: ["media", "notifications", "tray", "calendar", "power", "controls",
                                    "notes", "desktops", "cpu", "ram", "battery", "search", "config", "presets"]
        .filter(p => Array.from(dock.cfg.widgets || []).indexOf(p) < 0)
        .map(p => ({ value: p, label: Panels.nameOf(p) }))
        // Atalho: escolhe um app (ou script, pasta...) e vira um botão; pode haver vários.
        .concat([{ value: "shortcut", label: qsTr("Atalho…") }])
    // Aberto com o botão direito num atalho da dock: a primeira linha o tira.
    property string shortcutId: ""

    // Linhas: sub = opções do submenu (current marca a escolhida); sep = divisória.
    readonly property var rows: (shortcutId !== "" ? [
        { what: "removeShortcut", label: qsTr("Tirar este atalho"), glyph: "" },
        { sep: true }
    ] : []).concat([
        { what: "behavior", label: qsTr("Comportamento"), glyph: "", current: dock.behavior, sub: [
            { value: "always", label: qsTr("Sempre aberta") },
            { value: "autohide", label: qsTr("Esconder sempre") },
            { value: "maximized", label: qsTr("Esconder com janela maximizada") }
        ] },
        { what: "style", label: qsTr("Estilo"), glyph: "", current: dock.style, sub: [
            { value: "frame", label: qsTr("Moldura") },
            { value: "dark", label: qsTr("Escuro") },
            { value: "light", label: qsTr("Claro") },
            { value: "glass", label: qsTr("Vidro") }
        ] },
        { what: "shape", label: qsTr("Forma"), glyph: "", current: dock.full ? "full" : "pill", sub: [
            { value: "pill", label: qsTr("Pílula") },
            { value: "full", label: qsTr("Borda inteira") }
        ] },
        // Troca entre presa e solta: a linha diz para qual vai.
        { what: "attach", label: dock.glued ? qsTr("Solta") : qsTr("Presa"), glyph: dock.glued ? "" : "" },
        // Travar: arrastar o fundo não move mais a dock. A linha diz o que faz.
        { what: "locked", label: dock.locked ? qsTr("Destravar posição") : qsTr("Travar posição"),
          glyph: dock.locked ? "" : "" },
        { what: "iconSize", label: qsTr("Tamanho dos ícones"), glyph: "", current: dock.iconSize, sub: [
            { value: 32, label: qsTr("Pequeno") },
            { value: 40, label: qsTr("Médio") },
            { value: 48, label: qsTr("Grande") }
        ] },
        // Só de widgets: sem apps nem separador. A dock das janelas sempre mostra.
        { what: "apps", label: qsTr("Mostrar apps"), glyph: "",
          checked: dock.showApps, disabled: isWindowsDock },
        { what: "group", label: qsTr("Agrupar janelas do mesmo app"), glyph: "",
          checked: dock.cfg.group === true, disabled: !dock.showApps },
        { what: "addWidget", label: qsTr("Adicionar widget"), glyph: "", current: "",
          sub: addable, disabled: addable.length === 0 }
    ].concat(screenList.length > 1 ? [
        { what: "allScreens", label: qsTr("Em todas as telas"), glyph: "", checked: dock.cfg.allScreens === true },
        { what: "screenApps", label: qsTr("Janelas em cada tela"), glyph: "", current: dock.cfg.screenApps || "screen",
          disabled: dock.cfg.allScreens !== true, sub: [
            { value: "screen", label: qsTr("As daquela tela") },
            { value: "all", label: qsTr("Todas") }
        ] }
    ] : []).concat(screenList.length > 1 && dock.cfg.allScreens !== true ? [
        { what: "screen", label: qsTr("Mover para a tela"), glyph: "",
          current: dock.targetScreen ? dock.targetScreen.name : "", sub: screenList }
    ] : []).concat([
        { what: "windows", label: qsTr("Esta é a dock das janelas"), glyph: "",
          checked: isWindowsDock, disabled: isWindowsDock },
        { sep: true },
        { what: "new", label: qsTr("Nova dock"), glyph: "" },
        { what: "newWidgets", label: qsTr("Nova dock só de widgets"), glyph: "" },
        // A última dock não sai (desliga-se em Config > Docks).
        { what: "remove", label: qsTr("Apagar dock"), glyph: "", danger: true, disabled: Docks.list.length <= 1 },
        { what: "config", label: qsTr("Config de docks…"), glyph: "" }
    ]))

    readonly property int rowH: 30
    readonly property int subH: 28
    width: 270
    // Altura pelas linhas, já na hora de abrir (a Column só arruma no quadro seguinte).
    height: {
        let h = 8
        for (const r of rows) {
            h += r.sep ? 9 : rowH
            if (r.sub && r.what === openSub)
                h += r.sub.length * subH
        }
        return h
    }
    // A altura muda com o submenu: continua encostado na dock.
    onHeightChanged: if (visible) place()

    // Ponto (px lógicos da tela) do clique; o menu sai dali, do lado de dentro.
    property point anchorAt
    function openAt(point, shortcut) {
        menu.shortcutId = shortcut || ""
        menu.openSub = ""
        menu.anchorAt = point
        place()
        menu.show()
        menu.raise()
    }
    // O "+" da dock só de widgets vazia: o menu já com o "Adicionar widget" aberto.
    function openAddWidget(point) {
        openAt(point)
        if (addable.length > 0)
            openSub = "addWidget"
    }

    // Do lado de dentro da dock (acima dela embaixo, à direita dela na
    // esquerda...), centrado no clique e sem passar das bordas da tela.
    function place() {
        const s = dock.targetScreen
        if (!s)
            return
        const m = 8, gap = 6
        const left = s.virtualX + m, top = s.virtualY + m
        const right = s.virtualX + s.width - m, bottom = s.virtualY + s.height - m
        const b = dock.bodyGlobal
        let x = anchorAt.x - width / 2, y = anchorAt.y - height / 2
        switch (dock.edge) {
        case "bottom": y = b.y - gap - height; break
        case "top": y = b.y + b.height + gap; break
        case "left": x = b.x + b.width + gap; break
        case "right": x = b.x - gap - width; break
        }
        menu.x = Math.round(Math.max(left, Math.min(x, right - width)))
        menu.y = Math.round(Math.max(top, Math.min(y, bottom - height)))
    }

    // Linha sem submenu (ou opção de um): fecha o menu e só depois grava. A
    // gravação muda o Docks na hora, e o Docks.changed refaz estas linhas (e
    // apaga a janela da dock, no "Apagar"): nada disso dentro do clique.
    function pick(what, value) {
        if (what === "")
            return
        const row = rows.find(r => r.what === what)
        if (row && row.sub && value === undefined) {
            openSub = openSub === what ? "" : what
            return
        }
        visible = false
        // Apagar e "em todas as telas" refazem as janelas das docks, esta inclusive:
        // direto no Docks, sem passar por uma função desta janela.
        if (what === "remove")
            Qt.callLater(Docks.remove, dock.dockId)
        else if (what === "removeShortcut")
            Qt.callLater(Docks.placeWidget, shortcutId, "", -1)
        else if (what === "allScreens")
            Qt.callLater(Docks.set, dock.dockId, "allScreens", dock.cfg.allScreens !== true)
        else
            Qt.callLater(menu.apply, what, value)
    }
    function apply(what, value) {
        const id = dock.dockId
        switch (what) {
        case "behavior":
        case "style":
        case "shape":
        case "iconSize":
        case "screen":
        case "screenApps":
            Docks.set(id, what, value)
            break
        case "attach":
            Docks.set(id, "attach", dock.glued ? "floating" : "glued")
            break
        case "locked":
            Docks.set(id, "locked", !dock.locked)
            break
        case "windows":
            Docks.setWindowsDock(id)
            break
        case "new":
        case "newWidgets": {
            // Na mesma borda e tela, no quarto mais longe desta.
            const o = dock.offset
            const init = { edge: dock.edge, offset: Math.abs(0.25 - o) >= Math.abs(0.75 - o) ? 0.25 : 0.75,
                           screen: dock.cfg.screen || "" }
            if (what === "newWidgets")
                init.apps = false
            Docks.add(init)
            break
        }
        case "apps":
            Docks.set(id, "apps", !dock.showApps)
            break
        case "group":
            Docks.set(id, "group", dock.cfg.group !== true)
            break
        case "addWidget":
            // Pelo WidgetRegistry: além do Docks.placeWidget(value, id, -1), tira
            // a forma da ilha (aba da Pesquisa, bolha) e o desligado.
            if (value === "shortcut")
                Pins.pickShortcut(id)
            else
                WidgetRegistry.moveTo(value, "dock", id)
            break
        case "config":
            dock.openConfig()
            break
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: menu.tokens.scheme === "light" ? menu.tokens.surface : Qt.darker(menu.tokens.frame.color, 0.85)
        border.width: 1
        border.color: Qt.alpha(menu.text.primary, 0.1)
    }

    Column {
        id: menuColumn
        x: 4
        y: 4
        width: menu.width - 8

        Repeater {
            model: menu.rows
            delegate: Column {
                id: row
                required property var modelData
                readonly property bool sep: modelData.sep === true
                readonly property bool off: modelData.disabled === true
                readonly property bool hasSub: modelData.sub !== undefined
                readonly property bool subOpen: hasSub && menu.openSub === modelData.what
                width: menuColumn.width

                Item {
                    visible: row.sep
                    width: row.width
                    height: row.sep ? 9 : 0
                    Rectangle {
                        x: 8
                        y: 4
                        width: parent.width - 16
                        height: 1
                        color: Qt.alpha(menu.text.primary, 0.1)
                    }
                }

                Rectangle {
                    visible: !row.sep
                    width: row.width
                    height: row.sep ? 0 : menu.rowH
                    radius: 8
                    color: itemArea.containsMouse && !row.off
                           ? (row.modelData.danger ? Qt.alpha(menu.text.danger, 0.25) : Qt.alpha(menu.text.accent, 0.16))
                           : row.subOpen ? Qt.alpha(menu.text.accent, 0.08) : "transparent"
                    opacity: row.off && !row.modelData.checked ? 0.45 : 1
                    Text {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.glyph || ""
                        font.family: "Segoe Fluent Icons"
                        font.pixelSize: 12
                        color: menu.text.secondary
                    }
                    Text {
                        x: 34
                        width: parent.width - x - 30
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.label || ""
                        elide: Text.ElideRight
                        color: menu.text.primary
                        font.pixelSize: 12
                    }
                    // Submenu: a seta gira quando abre; marcada: o visto.
                    Text {
                        visible: row.hasSub || row.modelData.checked === true
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.hasSub ? "" : ""
                        font.family: "Segoe Fluent Icons"
                        font.pixelSize: 10
                        color: row.hasSub ? menu.text.secondary : menu.text.accent
                        rotation: row.subOpen ? 90 : 0
                        Behavior on rotation { NumberAnimation { duration: 120 } }
                    }
                    MouseArea {
                        id: itemArea
                        anchors.fill: parent
                        enabled: !row.off
                        hoverEnabled: true
                        onClicked: menu.pick(row.modelData.what || "")
                    }
                }

                // Opções do submenu aberto, com o visto na atual.
                Repeater {
                    model: row.subOpen ? row.modelData.sub : []
                    delegate: Rectangle {
                        id: option
                        required property var modelData
                        readonly property bool current: modelData.value === row.modelData.current
                        width: row.width
                        height: menu.subH
                        radius: 8
                        color: optionArea.containsMouse ? Qt.alpha(menu.text.accent, 0.16) : "transparent"
                        Text {
                            x: 34
                            width: parent.width - x - 30
                            anchors.verticalCenter: parent.verticalCenter
                            text: option.modelData.label
                            elide: Text.ElideRight
                            color: option.current ? menu.text.accent : menu.text.primary
                            font.pixelSize: 12
                            font.weight: option.current ? Font.DemiBold : Font.Normal
                        }
                        Text {
                            visible: option.current
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: ""
                            font.family: "Segoe Fluent Icons"
                            font.pixelSize: 10
                            color: menu.text.accent
                        }
                        MouseArea {
                            id: optionArea
                            anchors.fill: parent
                            hoverEnabled: true
                            // A atual: só fecha.
                            onClicked: {
                                if (option.current)
                                    menu.visible = false
                                else
                                    menu.pick(row.modelData.what, option.modelData.value)
                            }
                        }
                    }
                }
            }
        }
    }
}
