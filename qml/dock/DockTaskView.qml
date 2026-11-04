import QtQuick
import Tamashi

// Alt+Tab e Win+Tab com docks: a seleção anda pelas janelas das docks em vez
// de abrir a aba Apps da ilha (Main.qml cria um só). Entram as docks que
// mostram apps e estão na tela (com app em tela cheia, o passo traz a dock
// de volta por cima dele: Shell.overGame): a das
// janelas primeiro, depois as outras na ordem do Docks.list; em cada uma,
// as linhas com janela aberta, na ordem (fixados parados ficam de fora, como
// no AppsTab.runningStep). Sem nenhuma dock assim, a ilha faz como antes
// (IslandWindow pergunta em claims()).
QtObject {
    id: tv

    // Main.qml: as janelas das ilhas e das docks.
    property var family: null

    // Em andamento: a dock e a janela selecionadas (a janela que representa a
    // linha: o índice muda se outra janela abre ou fecha no meio).
    property bool active: false
    // A janela da dock (uma dock "em todas as telas" tem uma por tela).
    property var dockWin: null
    property var hwnd: 0
    // A dock que vigia o clique fora (Shell.watchPressOutside vigia uma janela só).
    property var watched: null

    // As janelas das docks que entram, na ordem.
    function docks() {
        if (!Docks.enabled || !family)
            return []
        const ws = family.dockWindowList().filter(w => w && w.taskCapable)
        const order = [Docks.windowsDock].concat(Docks.list.map(d => d.id).filter(id => id !== Docks.windowsDock))
        const out = []
        for (const id of order)
            for (const w of ws)
                if (w.dockId === id)
                    out.push(w)
        return out
    }
    // Tudo que dá para selecionar: [{ w, row, hwnd }]. Com "mais recentes
    // primeiro" (Config > Teclado), na ordem de uso, passando por todas as
    // docks: a em foco fica na frente e o primeiro Tab vai para a anterior.
    function entries() {
        const out = []
        for (const w of docks())
            for (const r of w.taskRows())
                out.push({ w: w, row: r, hwnd: Number(w.apps.hwndAt(r)) })
        if (((Config.shell.hotkeys || {}).switchOrder || "") === "recent")
            out.sort((a, b) => a.w.apps.recentRank(a.row) - b.w.apps.recentRank(b.row))
        return out
    }
    // A selecionada na lista de agora (pela janela; a linha dela pode ter mudado), ou -1.
    function indexIn(e) {
        const w = liveDock()
        const r = w && hwnd ? w.apps.rowOfWindow(hwnd) : -1
        return r < 0 ? -1 : e.findIndex(x => x.w === w && x.row === r)
    }
    // A ilha já no Win+Tab dela (começou sem docks): continua com ela.
    function islandTaskView() {
        return !!family && family.windowList().some(w => w && w.taskViewOpen)
    }
    // As docks cuidam deste Alt+Tab/Win+Tab (a ilha não abre).
    function claims() {
        return active || (!islandTaskView() && docks().length > 0)
    }

    // A dock da seleção, se a janela dela ainda existe.
    function liveDock() {
        return dockWin && family.dockWindowList().indexOf(dockWin) >= 0 ? dockWin : null
    }
    function select(e) {
        dockWin = e.w
        hwnd = e.hwnd
        // A dock que recebe a seleção fica à mostra (mesmo uma que entrou no meio).
        e.w.taskHeld = true
        for (const w of family.dockWindowList())
            if (w)
                w.taskHwnd = w === e.w ? e.hwnd : 0
    }

    // Primeiro Tab: a janela seguinte à que está em foco (Shift: a anterior),
    // dando a volta pelas docks. Nada para selecionar: nada acontece.
    function begin(delta) {
        const e = entries()
        if (e.length === 0) {
            // O passo já pôs as ilhas por cima de um jogo em tela cheia (showOverGame).
            if (!family.windowList().some(w => w && w.expanded))
                Shell.islandCollapsed()
            return
        }
        const n = e.length
        const cur = e.findIndex(x => x.w.apps.isActiveRow(x.row))
        const i = cur < 0 ? (delta < 0 ? n - 1 : 0) : ((cur + delta) % n + n) % n
        active = true
        // Menus e popovers abertos fecham: a vigia do clique fora (uma só) passa
        // a ser do seletor, e um menu sem vigia seguraria a dock à mostra.
        for (const w of docks()) {
            w.closeMenus()
            w.taskHeld = true
        }
        select(e[i])
        Docks.raiseWindows()
        watched = e[0].w
        Shell.watchPressOutside(watched, true)
    }
    function move(delta) {
        const e = entries()
        if (e.length === 0)
            return
        const n = e.length
        const cur = indexIn(e)
        if (cur < 0) {
            // A linha sumiu (janela fechou): recomeça pela em foco.
            const act = e.findIndex(x => x.w.apps.isActiveRow(x.row))
            select(e[act < 0 ? 0 : ((act + delta) % n + n) % n])
            return
        }
        select(e[((cur + delta) % n + n) % n])
    }
    function step(delta) {
        if (active)
            move(delta)
        else
            begin(delta)
    }
    // Setas: ao longo da dock (esquerda/direita na horizontal, cima/baixo na
    // vertical); a outra direção também anda um, para as setas sempre valerem.
    function arrow(dx, dy) {
        const w = liveDock()
        const along = w && w.vertical ? dy : dx
        const other = w && w.vertical ? dx : dy
        const d = along !== 0 ? along : other
        if (d !== 0)
            move(d > 0 ? 1 : -1)
    }
    // Soltou o Alt/Win: vai para a selecionada (no próximo giro do laço: a
    // janela que vem para frente não roda no meio deste handler). A que já
    // está em foco, sozinha no bloco, fica como está (activate minimizaria).
    // A linha sai da janela guardada na hora (sumiu: nada abre).
    function commit() {
        const w = liveDock()
        const h = hwnd
        end()
        if (!w || !h)
            return
        Qt.callLater(() => {
            if (!w || !w.apps)
                return
            const r = w.apps.rowOfWindow(h)
            if (r < 0 || !w.apps.isRunning(r))
                return
            if (w.apps.isActiveRow(r) && w.apps.groupWindows(r).length <= 1)
                return
            w.apps.activateRow(r)
        })
    }
    function end() {
        if (!active)
            return
        active = false
        dockWin = null
        hwnd = 0
        for (const w of family.dockWindowList()) {
            if (!w)
                continue
            w.taskHwnd = 0
            w.taskHeld = false
        }
        if (watched)
            Shell.watchPressOutside(watched, false)
        watched = null
        // Alt+Tab num jogo em tela cheia pôs as ilhas por cima dele
        // (showOverGame); sem ilha aberta, devolve a tela ao jogo.
        if (!family.windowList().some(w => w && w.expanded))
            Shell.islandCollapsed()
    }

    // A ilha abriu (clique, atalho, Win): a seleção da dock sai.
    readonly property bool islandOpen: {
        void (family && family.windows ? family.windows.count : 0)
        return !!family && family.windowList().some(w => w && w.expanded)
    }
    onIslandOpenChanged: if (islandOpen) end()

    property Connections shellWatch: Connections {
        target: Shell
        function onTaskViewStep(delta) {
            if (tv.claims())
                tv.step(delta)
        }
        function onTaskViewArrow(dx, dy) {
            if (tv.active)
                tv.arrow(dx, dy)
        }
        // Soltar sem seleção também encerra (commit sem janela = só end).
        function onTaskViewCommit() {
            if (tv.active)
                tv.commit()
        }
        function onTaskViewCancel() { tv.end() }
        function onPressedOutside() { tv.end() }
    }
    // Docks desligadas ou trocadas no meio: sem seleção presa.
    property Connections docksWatch: Connections {
        target: Docks
        function onChanged() {
            if (!Docks.enabled)
                tv.end()
        }
    }
}
