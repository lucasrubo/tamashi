pragma Singleton
import QtQuick
import Tamashi

// Todos os widgets do Tamashi e onde cada um mora: na ilha, num lugar da
// borda (widgets.corners), numa dock (Docks, quando existir) ou desligado.
// Não tem config própria: lê e grava as chaves que já existem (abas em
// shell.tabs, bolhas em island.bubbles.left, sino em notifications.enabled)
// e widgets.off para os outros painéis desligados. Usado pelo Organizar
// widgets, pelo menu de enviar e pela ilha.
QtObject {
    id: reg

    // kind: "fixed" (sempre na ilha), "tab" (aba da ilha), "tabpanel" (aba
    // que também vai para a borda), "panel" (botão da ilha que vai para a
    // borda ou dock), "bubble" (bolha à esquerda). keep: muda de lugar mas
    // não desliga (a Config: sem ela não haveria como voltar). optIn: nasce
    // desligado; liga com widgets.on (ou morando na borda ou numa dock).
    readonly property var widgets: [
        { id: "claude", name: "Claude", glyph: "", kind: "fixed" },
        { id: "config", name: "Config", glyph: "", kind: "panel", keep: true },
        { id: "apps", name: "Apps", glyph: "", kind: "tab", tab: "Apps" },
        { id: "search", name: qsTr("Pesquisa"), glyph: "", kind: "tab", tab: "Pesquisa" },
        { id: "notes", name: qsTr("Notas"), glyph: "", kind: "tabpanel", tab: "Notas" },
        { id: "desktops", name: qsTr("Áreas de trabalho"), glyph: "", kind: "tabpanel", tab: "Áreas de trabalho" },
        { id: "media", name: qsTr("Mídia"), glyph: "", kind: "panel" },
        { id: "notifications", name: qsTr("Notificações"), glyph: "", kind: "panel" },
        { id: "tray", name: qsTr("Bandeja"), glyph: "", kind: "panel" },
        { id: "calendar", name: qsTr("Calendário"), glyph: "", kind: "panel" },
        { id: "power", name: qsTr("Energia"), glyph: "", kind: "panel" },
        { id: "controls", name: qsTr("Controles"), glyph: "", kind: "panel" },
        { id: "presets", name: qsTr("Presets"), glyph: "", kind: "panel", optIn: true },
        { id: "cpu", name: "CPU", glyph: "", kind: "bubble" },
        { id: "ram", name: qsTr("Memória"), glyph: "", kind: "bubble" },
        { id: "battery", name: qsTr("Bateria"), glyph: "", kind: "bubble" }
    ]
    function get(id) {
        return widgets.find(w => w.id === id) || null
    }
    readonly property var names: widgets.reduce((m, w) => { m[w.id] = w.name; return m }, {})
    readonly property var glyphs: widgets.reduce((m, w) => { m[w.id] = w.glyph; return m }, {})

    readonly property var spots: ["top-left", "top", "top-right", "left", "right", "bottom-left", "bottom", "bottom-right"]
    readonly property var spotNames: ({
        "top-left": qsTr("Canto superior esquerdo"), "top": qsTr("Em cima, no meio"), "top-right": qsTr("Canto superior direito"),
        "left": qsTr("Na esquerda, no meio"), "right": qsTr("Na direita, no meio"),
        "bottom-left": qsTr("Canto inferior esquerdo"), "bottom": qsTr("Embaixo, no meio"), "bottom-right": qsTr("Canto inferior direito")
    })

    // Lista de nomes vinda da config: lista, texto ou (gravado com o bug de
    // antes) listas dentro de listas. Listas do C++ não passam no
    // Array.isArray, por isso o length.
    function nameList(v) {
        const out = []
        const walk = x => {
            if (typeof x === "string") {
                if (x !== "" && out.indexOf(x) < 0)
                    out.push(x)
            } else if (x && typeof x === "object" && typeof x.length === "number") {
                for (let i = 0; i < x.length; ++i)
                    walk(x[i])
            }
        }
        walk(v)
        return out
    }

    readonly property var shell: Config.shell
    readonly property string islandPosition: (shell.island || {}).position || (shell.island || {}).edge || "top"
    readonly property var tabs: nameList(shell.tabs)
    // Desligados: os de widgets.off e os optIn que não foram ligados.
    readonly property var rawOffList: nameList((shell.widgets || {}).off)
    readonly property var onList: nameList((shell.widgets || {}).on)
    readonly property var offList: rawOffList.concat(widgets
        .filter(w => w.optIn && onList.indexOf(w.id) < 0 && rawOffList.indexOf(w.id) < 0 && spotOf(w.id) === "" && dockOf(w.id) === "")
        .map(w => w.id))
    readonly property bool notifyOn: (shell.notifications || {}).enabled !== false
    readonly property var bubbleList: Array.from(((shell.island || {}).bubbles || {}).left || [])
    readonly property var panelScreens: (shell.widgets || {}).screens || {}
    // Lugar da borda -> painéis, de todas as telas (igual ao IslandWindow).
    readonly property var corners: {
        const w = shell.widgets || {}
        const m = Object.assign({}, w.corners || {})
        // Versão anterior: só a mídia, em widgets.media.
        if (!w.corners && w.media && w.media !== "off")
            m[w.media] = "media"
        const out = {}
        const seen = []
        for (const sp of spots) {
            const list = nameList(m[sp]).filter(p => seen.indexOf(p) < 0 && (get(p) || {}).kind !== "tab")
            seen.push(...list)
            if (list.length > 0)
                out[sp] = list
        }
        return out
    }

    // Docks (outra branch): só com o singleton C++ presente.
    readonly property bool docksAvailable: typeof Docks !== "undefined" && Docks.enabled !== false
    readonly property var dockList: docksAvailable ? Array.from(Docks.list || []) : []
    // Nome da dock para mostrar: o padrão gravado ("Janelas", em português)
    // sai no idioma de agora; nome dado pela pessoa fica como está.
    function dockName(d) {
        const n = d && d.name ? d.name : "Dock"
        return n === "Janelas" ? qsTranslate("Names", n) : n
    }
    function dockOf(id) {
        return docksAvailable ? Docks.widgetDock(id) || "" : ""
    }

    // Lugar da borda coberto por uma dock naquela tela (Docks.blockedSpots):
    // nenhum painel vai para lá. Fora do Estender (screen vazio) os lugares
    // valem em todas as telas e a referência é a principal. O lugar da
    // própria ilha não conta (mandar para lá é voltar para a ilha).
    function spotBlocked(spot, screen) {
        if (!docksAvailable || !spot || spot === islandPosition)
            return false
        const list = (Docks.blocked || {})[screen || Shell.primaryScreen]
        return !!list && Array.from(list).indexOf(spot) >= 0
    }

    function spotOf(id) {
        for (const sp in corners)
            if (corners[sp].indexOf(id) >= 0)
                return sp
        return ""
    }
    function bubbleIndex(id) {
        return bubbleList.findIndex(b => b && b.type === "widget" && b.target === id)
    }

    // { where: "island" | "edge" | "dock" | "off", spot, screen, dock }
    function placeOf(id) {
        const w = get(id)
        if (!w)
            return { where: "off" }
        if (w.kind === "fixed" && id !== "claude")
            return { where: "island" }
        const d = dockOf(id)
        if (d !== "")
            return { where: "dock", dock: d }
        // Apps: com as docks ligadas as janelas moram na dock das janelas, e a aba
        // sai da ilha (island.appsTab traz de volta: aí está nos dois).
        if (id === "apps" && docksAvailable && Docks.windowsDock !== "")
            return { where: "dock", dock: Docks.windowsDock, alsoIsland: (shell.island || {}).appsTab === true }
        const sp = spotOf(id)
        // No lugar da própria ilha o painel volta para ela.
        if (sp !== "" && sp !== islandPosition)
            return { where: "edge", spot: sp, screen: panelScreens[id] || "" }
        if (w.kind === "fixed")
            return { where: "island" }
        if (w.kind === "tab" || w.kind === "tabpanel")
            return { where: tabs.indexOf(w.tab) >= 0 ? "island" : "off" }
        if (w.kind === "bubble")
            return { where: bubbleIndex(id) >= 0 ? "island" : "off" }
        if (id === "notifications" && !notifyOn)
            return { where: "off" }
        return { where: offList.indexOf(id) >= 0 ? "off" : "island" }
    }
    function isOff(id) {
        return placeOf(id).where === "off"
    }
    function movable(id) {
        const w = get(id)
        return !!w && w.kind !== "fixed"
    }
    // arg (só "edge"): { spot, screen } — lugar coberto por uma dock recusa.
    function accepts(id, where, arg) {
        const w = get(id)
        if (!w || w.kind === "fixed")
            return where === "island"
        if (where === "island" || where === "off")
            return true
        // Na dock: os painéis, as bolhas e a Pesquisa (vira botão); Apps
        // não, as janelas abertas já são a dock das janelas.
        if (where === "dock")
            return docksAvailable && (w.kind === "panel" || w.kind === "tabpanel" || w.kind === "bubble" || id === "search")
        return where === "edge" && (w.kind === "panel" || w.kind === "tabpanel")
            && !(arg && spotBlocked(arg.spot, arg.screen))
    }
    // Texto curto de onde está, para a lista.
    function placeLabel(id) {
        const p = placeOf(id)
        if (p.where === "island")
            return movable(id) ? qsTr("Na ilha") : qsTr("Sempre na ilha")
        if (p.where === "edge")
            return qsTr("Borda · %1").arg(spotNames[p.spot].toLowerCase())
        if (p.where === "dock") {
            const d = dockList.find(x => x.id === p.dock)
            const name = d ? dockName(d) : p.dock
            return p.alsoIsland ? qsTr("Ilha e Dock · %1").arg(name) : qsTr("Dock · %1").arg(name)
        }
        return qsTr("Desligado")
    }

    // Tira o widget de todos os lugares fora da ilha (borda e dock) e do
    // desligado; não mexe na forma nativa dele (aba, bolha).
    function detach(id) {
        const w = shell.widgets || {}
        if (spotOf(id) !== "") {
            const m = {}
            for (const sp in corners) {
                const list = corners[sp].filter(p => p !== id)
                if (list.length > 0)
                    m[sp] = list
            }
            Config.setValue("shell", "widgets.corners", m)
        }
        const beside = nameList(w.beside)
        if (beside.indexOf(id) >= 0)
            Config.setValue("shell", "widgets.beside", beside.filter(p => p !== id))
        if (dockOf(id) !== "")
            Docks.placeWidget(id, "", -1)
        if (rawOffList.indexOf(id) >= 0)
            Config.setValue("shell", "widgets.off", rawOffList.filter(p => p !== id))
        if (id === "notifications" && !notifyOn)
            Config.setValue("shell", "notifications.enabled", true)
    }
    // A forma nativa na ilha: aba listada, bolha fixada.
    function ensureNative(id) {
        const w = get(id)
        if ((w.kind === "tab" || w.kind === "tabpanel") && tabs.indexOf(w.tab) < 0)
            Config.setValue("shell", "tabs", Array.from(shell.tabs || []).concat([w.tab]))
        if (w.kind === "bubble" && bubbleIndex(id) < 0)
            Pins.addWidget(id)
    }

    // where: "island" | "edge" (arg = { spot, screen }) | "dock" (arg = id da
    // dock) | "off". Um widget mora num lugar só: sai de onde estava.
    function moveTo(id, where, arg) {
        if (!accepts(id, where, arg))
            return false
        if (where === "off")
            return turnOff(id)
        if (where === "edge" && arg.spot === islandPosition)
            where = "island"
        const w = get(id)
        detach(id)
        if (w.optIn && onList.indexOf(id) < 0)
            Config.setValue("shell", "widgets.on", onList.concat([id]))
        if (where === "island") {
            ensureNative(id)
        } else if (where === "edge") {
            const m = {}
            for (const sp in corners) {
                const list = corners[sp].filter(p => p !== id)
                if (list.length > 0)
                    m[sp] = list
            }
            m[arg.spot] = (m[arg.spot] || []).concat([id])
            if (arg.screen) {
                const sc = Object.assign({}, panelScreens)
                sc[id] = arg.screen
                Config.setValue("shell", "widgets.screens", sc)
            }
            Config.setValue("shell", "widgets.corners", m)
        } else if (where === "dock") {
            // A forma da ilha sai: a dock mostra o botão dele.
            if (w.kind === "tab")
                Config.setValue("shell", "tabs", Array.from(shell.tabs || []).filter(t => t !== w.tab))
            if (w.kind === "bubble" && bubbleIndex(id) >= 0)
                Pins.remove(bubbleIndex(id))
            Docks.placeWidget(id, arg, -1)
        }
        console.info("organizar:", id, "->", where, JSON.stringify(arg || ""))
        return true
    }
    function turnOff(id) {
        const w = get(id)
        if (!w || w.kind === "fixed" || w.keep)
            return false
        detach(id)
        if (w.kind === "tab" || w.kind === "tabpanel")
            Config.setValue("shell", "tabs", Array.from(shell.tabs || []).filter(t => t !== w.tab))
        else if (w.kind === "bubble") {
            const i = bubbleIndex(id)
            if (i >= 0)
                Pins.remove(i)
        } else if (id === "notifications")
            Config.setValue("shell", "notifications.enabled", false)
        else if (w.optIn)
            Config.setValue("shell", "widgets.on", onList.filter(p => p !== id))
        else
            Config.setValue("shell", "widgets.off", rawOffList.filter(p => p !== id).concat([id]))
        console.info("organizar:", id, "-> desligado")
        return true
    }
    // Nova dock lançadora num ponto da borda, já com o painel.
    function newDock(id, edge, offset) {
        if (!docksAvailable || !accepts(id, "dock"))
            return false
        const d = Docks.add({ edge: edge, offset: offset })
        return moveTo(id, "dock", d)
    }
}
