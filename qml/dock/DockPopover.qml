import QtQuick
import Tamashi

// Painel de um widget da dock: janela própria grudada no lado de dentro da
// dock (acima dela embaixo, à direita dela na esquerda...), alinhada ao
// botão e sem passar das bordas da tela, no estilo da dock. Mostra o mesmo
// conteúdo do painel da borda (PanelContent). Fecha com um clique fora, de
// novo no botão ou quando o painel termina (done).
Window {
    id: pop

    // A DockWindow dona do popover.
    required property var dock
    readonly property var t: dock.t
    readonly property string panel: dock.popoverPanel
    readonly property var s: dock.targetScreen

    // Cores dos painéis no estilo da dock: claro com texto escuro; escuro e
    // vidro com texto claro (sobre a cor fixa deles); frame segue o tema.
    readonly property var panelTokens: {
        const base = t
        if (dock.style === "light")
            return Object.assign({}, base, { surface: "#ffffff",
                text: Object.assign({}, base.text, { primary: "#1b1b22", secondary: "#5f5f6c", onAccent: "#ffffff",
                                                     danger: "#d64545", dangerText: "#c23b3b" }) })
        if (dock.style === "dark" || dock.style === "glass")
            return Object.assign({}, base, { surface: "#1c1c23",
                text: Object.assign({}, base.text, { primary: "#ececf1", secondary: "#8e8e9c", onAccent: "#16161c",
                                                     danger: "#ff6b6b", dangerText: "#ff8a8a" }) })
        return base
    }

    readonly property real pad: 14
    readonly property real gap: 8

    transientParent: dock
    screen: dock.screen
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    color: "transparent"
    title: "Tamashi Dock"
    visible: panel !== "" && dock.visible

    width: Math.max(1, Math.round(content.width + 2 * pad))
    height: Math.max(1, Math.round(content.height + 2 * pad))
    // Do lado de dentro da dock, centrado no botão (ou no corpo, sem botão),
    // sem passar das bordas da tela. Acompanha a dock e o tamanho do painel.
    readonly property point spot: {
        if (!s)
            return Qt.point(0, 0)
        const b = dock.bodyGlobal
        const a = dock.widgetCenter(dock.popoverButton)
        const m = t.frame.thickness + 8
        const left = s.virtualX + m, top = s.virtualY + m
        const right = s.virtualX + s.width - m, bottom = s.virtualY + s.height - m
        let x = a.x - width / 2, y = a.y - height / 2
        switch (dock.edge) {
        case "bottom": y = b.y - gap - height; break
        case "top": y = b.y + b.height + gap; break
        case "left": x = b.x + b.width + gap; break
        case "right": x = b.x - gap - width; break
        }
        return Qt.point(Math.round(Math.max(left, Math.min(x, right - width))),
                        Math.round(Math.max(top, Math.min(y, bottom - height))))
    }
    x: spot.x
    y: spot.y

    // Vidro: o desfoque do DWM atrás, no formato do popover (janela de fundo
    // logo abaixo dele, que acompanha posição e tamanho).
    property bool glassApplied: false
    function applyGlass() {
        if (visible && dock.style === "glass")
            glassApplied = Docks.setGlass(pop, true, Qt.rect(0, 0, width, height), t.island.radius, 15)
        else if (glassApplied)
            glassApplied = Docks.setGlass(pop, false)
    }
    function queueGlass() {
        if (glassApplied)
            Qt.callLater(applyGlass)
    }
    onWidthChanged: queueGlass()
    onHeightChanged: queueGlass()
    onXChanged: queueGlass()
    onYChanged: queueGlass()
    onVisibleChanged: {
        Shell.watchPressOutside(pop, visible)
        if (visible) {
            // Por cima da dock (e da ilha) ao abrir, como os menus.
            raise()
            applyGlass()
        }
        else
            setKeyboard(false)
    }
    Component.onDestruction: Shell.watchPressOutside(pop, false)
    Connections {
        target: pop.dock
        function onStyleChanged() { pop.applyGlass() }
    }

    // Clique fora fecha. No botão da dock não (ele abre/fecha); dentro do
    // popover também não (um menu do painel pode ter assumido a vigia).
    Connections {
        target: Shell
        enabled: pop.visible
        function onPressedOutside() {
            if (pop.dock.hoveredWidget !== null)
                return
            const c = Shell.cursorIn(pop)
            if (c.x >= 0 && c.y >= 0 && c.x < pop.width && c.y < pop.height)
                return
            pop.dock.closePopover()
        }
    }

    // Notas digitando: a janela pega o teclado (como a ilha faz com os
    // painéis da borda); o campo do painel pega o foco.
    // Só devolve o foco se pegou (o Shell guarda um "antes" só, o da ilha).
    property bool keyboard: false
    function setKeyboard(on) {
        if (on === keyboard)
            return
        keyboard = on
        Shell.setInteractive(pop, on)
    }
    readonly property bool wantsKeyboard: visible && content.item !== null && content.item.wantsKeyboard === true
    onWantsKeyboardChanged: {
        setKeyboard(wantsKeyboard)
        if (wantsKeyboard)
            Qt.callLater(() => { if (content.item && content.item.focusInput) content.item.focusInput() })
    }

    Rectangle {
        anchors.fill: parent
        radius: pop.t.island.radius
        color: pop.dock.style === "glass" ? (pop.glassApplied ? Qt.rgba(1, 1, 1, 0.02) : "#99202022") : pop.dock.fill
        border.width: pop.dock.rimColor.a > 0 ? 1 : 0
        border.color: pop.dock.rimColor
    }

    PanelContent {
        id: content
        x: pop.pad
        y: pop.pad
        active: pop.visible
        name: pop.panel
        tokens: pop.panelTokens
        layoutWidth: 440
        wideWidth: pop.s ? Math.min(880, pop.s.width * 0.8) : 880
        maxHeight: pop.s ? pop.s.height * 0.6 : 600
        width: item ? (item.implicitWidth > 0 ? item.implicitWidth : 300) : 0
        height: item ? Math.max(40, item.implicitHeight) : 0
        onStatusChanged: if (status === Loader.Error) console.warn("painel da dock não carregou:", name)
        onDone: pop.dock.closePopover()
        onPopOut: path => {
            pop.dock.closePopover()
            pop.dock.openNotesWindow(path)
        }
    }
}
