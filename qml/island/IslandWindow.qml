import QtQuick
import Tamashi

// Moldura e ilha de um monitor (Main.qml cria uma por tela).
Window {
    id: root

    required property var targetScreen
    screen: targetScreen
    // Main.qml: as janelas das outras telas (painel mandado para outra tela).
    property var family: null

    // Várias telas (Config > Funcionalidades > Telas): os widgets da borda
    // repetidos em todas ou cada um numa tela só (widgets.screens); a ilha
    // em todas ou só na principal (as outras ficam com a moldura e os widgets).
    readonly property var screensCfg: Config.shell.screens || {}
    readonly property bool extend: screensCfg.widgets === "extend"
    readonly property string homeScreen: targetScreen ? targetScreen.name : ""
    // A principal some por um instante (troca de monitor): todas contam como ela.
    readonly property bool isPrimary: homeScreen === Shell.primaryScreen
                                      || !Qt.application.screens.some(s => s && s.name === Shell.primaryScreen)
    readonly property bool hasIsland: screensCfg.island !== "primary" || isPrimary
    // Tela de um painel (Estender): a gravada, ou a principal se não há ou
    // se ela está desligada.
    readonly property var panelScreens: (Config.shell.widgets || {}).screens || {}
    function screenOf(panel) {
        const n = panelScreens[panel]
        return n && Qt.application.screens.some(s => s && s.name === n) ? n : Shell.primaryScreen
    }
    function panelHere(panel) {
        return !extend || screenOf(panel) === homeScreen
    }

    readonly property var t: Config.tokens
    readonly property real scale: t.anim.durationScale

    property bool expanded: false

    // Onde a ilha mora: uma borda ("top", "bottom", "left", "right") ou um
    // canto ("top-left", "top-right", "bottom-left", "bottom-right").
    readonly property string position: (Config.shell.island || {}).position || (Config.shell.island || {}).edge || "top"
    readonly property bool vertical: position === "left" || position === "right"
    readonly property bool corner: position.indexOf("-") > 0
    // Alinhamento em cada eixo: -1 início, 0 centro, 1 fim.
    readonly property int ax: position.endsWith("left") ? -1 : position.endsWith("right") ? 1 : 0
    readonly property int ay: position.startsWith("top") ? -1 : position.startsWith("bottom") ? 1 : 0

    // Estilo: "notch" (presa à moldura, como um entalhe) ou "floating" (pílula
    // solta, a 8 px da moldura, com aro). Solta, ela não gruda na moldura e
    // tudo que encosta na borda (caixa, bolhas) anda floatGap para dentro.
    readonly property var islandCfg: Config.shell.island || {}
    // Lados com moldura (Config > Moldura). Sem moldura num lado, ela some
    // ali e os cantos daquele lado não são arredondados.
    readonly property var frameSides: (Config.shell.frame || {}).sides || {}
    function sideOn(side) {
        return frameSides[side] !== false
    }
    function sideT(side) {
        return sideOn(side) ? t.frame.thickness : 0
    }
    // Para o shader e a área de clique: esquerda, cima, direita, baixo.
    readonly property rect frameInsets: Qt.rect(sideT("left"), sideT("top"), sideT("right"), sideT("bottom"))
    // Raio de cada canto de dentro: baixo-dir, cima-dir, baixo-esq, cima-esq.
    readonly property vector4d frameRadii: {
        const r = t.frame.radius
        const c = (a, b) => sideOn(a) && sideOn(b) ? r : 0
        return Qt.vector4d(c("bottom", "right"), c("top", "right"), c("bottom", "left"), c("top", "left"))
    }
    // Faixa da moldura do lado onde a ilha encosta (0 sem moldura ali).
    readonly property real islandSideT: ay < 0 ? sideT("top") : ay > 0 ? sideT("bottom")
                                      : ax < 0 ? sideT("left") : sideT("right")
    readonly property bool floating: islandCfg.style === "floating"
    readonly property real floatGap: floating ? t.frame.thickness + 8 : 0
    // Quanto do item da ilha é vão até a borda (em cada eixo); o tamanho
    // pedido pelo conteúdo desconta isso.
    readonly property real edgeGapW: ax !== 0 ? floatGap : 0
    readonly property real edgeGapH: ay !== 0 ? floatGap : 0
    // Recolhida: "dot" (só o ponto na moldura) ou "clock" (pílula com a hora).
    // Solta, sempre a hora: o ponto mora na moldura.
    readonly property bool clockPill: floating || islandCfg.collapsed === "clock"
    // Segundos no relógio (Config > Ilha).
    readonly property bool clockSeconds: (Config.shell.clock || {}).seconds === true
    // Notificação nova: a bolha da Tama aparece ao lado da ilha, pulsando em
    // vermelho até a lista ser vista (de tempos em tempos pulsa forte de
    // novo), e a pílula mostra o resumo numa linha por uns segundos.
    readonly property bool notifyOn: (Config.shell.notifications || {}).enabled !== false
    // Também com app pedindo atenção (piscando na barra), até ele ganhar o foco.
    // Com docks, o app piscando aparece no bloco dele na dock: aqui só a notificação.
    readonly property bool flashAlerts: !Docks.enabled && Windows.flashingCount > 0
    readonly property bool alerting: notifyOn && (Notifications.unread > 0 || flashAlerts) && !expanded
    // Música tocando: a bolha do som ao lado da ilha, com formas girando
    // ("orb") ou uma linha ondulando ("line") dentro.
    readonly property string soundStyle: (Config.shell.clock || {}).sound === "line" ? "line" : "orb"
    readonly property bool soundBubbleOn: Media.playing
    // Cor do som: roxa, a cor da música (padrão), ou a de destaque do tema.
    readonly property color soundColor: (Config.shell.clock || {}).soundColor === "theme" || !t.music
                                        ? t.text.accent : t.music.accent
    // Pílula da hora: largura ao longo da borda e profundidade (com a moldura).
    readonly property real pillLong: clockSeconds ? 124 : 104
    // Presa, parte da pílula fica sob a faixa da moldura; solta, é toda dela.
    readonly property real pillDeep: floating ? 30 : islandSideT + 24
    // Nas laterais a hora vem em pé (hora, minutos e segundos empilhados).
    readonly property real pillTall: clockSeconds ? 80 : 62

    // Resumo da notificação nova numa linha: a pílula estica ao longo da
    // borda por uns segundos e volta à hora. Nas laterais não cabe: só a bolha.
    property string peekText: ""
    property string peekIcon: ""
    property int peekMore: 0
    readonly property bool peekOn: (Config.shell.notifications || {}).summary !== false
    readonly property bool peeking: peekText !== "" && !expanded && !fleeing && !vertical && !cardOpen
    readonly property real peekLong: Math.max(pillLong, islandItem.peekWidth - edgeGapW)
    function peek(app, title, body, icon) {
        const what = title !== "" ? title : body
        const text = app !== "" && what !== "" && app !== what ? app + " · " + what : (what !== "" ? what : app)
        if (text === "")
            return
        peekMore = peeking ? peekMore + 1 : 0
        peekText = text.replace(/\s+/g, " ")
        peekIcon = icon
        peekTimer.restart()
    }
    Timer {
        id: peekTimer
        interval: 4500
        onTriggered: { root.peekText = ""; root.peekMore = 0 }
    }

    // Claude ao vivo na pílula (Config > Claude): no lugar da hora, o ícone,
    // o que ele está fazendo e o tempo do turno; terminou, "Pronto" verde
    // pelo mesmo tempo do resumo. O resumo da notificação ganha enquanto dura.
    // Estados da pílula, do mais forte: aberta, resumo, Claude ("done",
    // "live"), hora.
    readonly property var claudeCfg: Config.shell.claude || {}
    readonly property var claudeLive: ClaudeSessions.live
    readonly property bool claudeLiveOn: claudeCfg.live !== false
                                         && (claudeLive.status === "working" || claudeLive.status === "waiting")
    property var claudeDone: null
    // Cadeia, do mais forte: card aberto, "Pendente no app", ponto amarelo
    // (card recolhido), pulso, pronto, ao vivo.
    readonly property string claudeMode: expanded || fleeing || !hasIsland ? ""
                                       : cardOpen ? "card"
                                       : hiddenIsland ? ""
                                       : claudeGone ? "gone" : cardDot ? "pending" : claudePulse ? "pulse"
                                       : claudeDone ? "done" : claudeLiveOn ? "live" : ""
    readonly property bool claudeShown: claudeMode !== "" && !peeking
    readonly property string claudeShow: ["icon", "activity", "full"].indexOf(claudeCfg.liveShow) >= 0 ? claudeCfg.liveShow : "full"
    readonly property color claudeTint: claudeCfg.color === "theme" ? t.text.accent : "#d97757"
    // Só o ícone ("icon") pode ficar mais curto que a hora.
    readonly property real claudeLong: Math.max(claudeShow === "icon" && claudeMode === "live" ? 56 : pillLong,
                                                islandItem.claudeWidth - edgeGapW)
    // Nas laterais, só o glifo.
    readonly property real claudeTall: 44
    // Card: largura fixa (360 nas laterais), altura pelo conteúdo.
    readonly property real cardW: islandItem.cardW - edgeGapW
    readonly property real cardH: Math.min(islandItem.cardH - edgeGapH, height - 40)
    Timer {
        id: claudeDoneTimer
        interval: peekTimer.interval
        onTriggered: root.claudeDone = null
    }
    Connections {
        target: ClaudeSessions
        function onFinished(sessionId) {
            if ((root.claudeCfg.alerts || {}).done === "off" || !root.hasIsland || !root.visible || root.expanded)
                return
            // O card do "pronto" dessa sessão já está na ilha.
            if (root.cardState !== "" && root.cardSession === sessionId)
                return
            const s = ClaudeSessions.sessions.find(x => x.id === sessionId)
            if (!s || s.hidden)
                return
            root.claudeDone = { sessionId: s.id, project: s.title || s.project, ms: s.turnStartedAt > 0 ? s.doneAt - s.turnStartedAt : 0 }
            claudeDoneTimer.restart()
        }
        // A sessão do "pronto" voltou a trabalhar: sai antes do tempo.
        function onSessionsChanged() {
            if (!root.claudeDone)
                return
            const s = ClaudeSessions.sessions.find(x => x.id === root.claudeDone.sessionId)
            if (s && s.status === "working") {
                claudeDoneTimer.stop()
                root.claudeDone = null
            }
        }
        function onPendingChanged() { root.syncCard() }
        // claude.alerts.<tipo> = "pulse": a pílula pulsa em laranja, sem card.
        function onAttention(sessionId, kind, loud) {
            const mode = (root.claudeCfg.alerts || {})[kind] || "open"
            if (mode !== "pulse" || !loud || !root.cardHere || !root.visible || root.expanded)
                return
            const s = ClaudeSessions.sessions.find(x => x.id === sessionId)
            if (s && s.hidden)
                return
            root.claudePulse = { kind: kind, project: s ? (s.title || s.project) : "" }
            claudePulseTimer.restart()
        }
    }
    property var claudePulse: null
    Timer {
        id: claudePulseTimer
        interval: 3000
        onTriggered: root.claudePulse = null
    }

    // Card do Claude (permissão, pergunta, pronto): um estado da ilha, só na
    // tela principal. cardState "card" aberto, "dot" recolhido no ponto
    // amarelo (o timer do aviso continua), "" nada. Aberta pela pessoa, a
    // ilha não é tomada: o card espera ela recolher (o servidor solta em 3 s
    // se ninguém mostrou).
    readonly property var claudePending: ClaudeSessions.pending
    readonly property bool cardHere: isPrimary && hasIsland
    property real cardId: 0
    property string cardKind: ""
    property string cardSession: ""
    property string cardProject: ""
    property string cardState: ""
    property real shownId: 0
    property real answeredId: 0
    readonly property bool cardOpen: cardState === "card" && cardHere && visible && !expanded && !fleeing
    readonly property bool cardDot: cardState === "dot" && cardHere && visible && !expanded && !fleeing
    // Soltou ou expirou sem resposta: "Pendente no app" por 4 s; clique abre a conversa.
    property var claudeGone: null
    Timer {
        id: claudeGoneTimer
        interval: 4000
        onTriggered: root.claudeGone = null
    }
    property var claudeGoneLater: null
    function syncCard() {
        const id = claudePending.id || 0
        if (id === cardId)
            return
        if (cardId && cardId !== answeredId && cardState !== "" && cardKind !== "done" && cardHere) {
            const gone = { sessionId: cardSession, kind: cardKind, project: cardProject }
            // Ilha aberta (ou escondida): o aviso aparece quando ela recolher.
            if (visible && !expanded) {
                claudeGone = gone
                claudeGoneTimer.restart()
            } else {
                claudeGoneLater = gone
            }
        }
        cardId = id
        cardKind = claudePending.kind || ""
        cardSession = claudePending.sessionId || ""
        cardProject = claudePending.title || claudePending.project || ""
        const opens = id > 0 && ((claudeCfg.alerts || {})[cardKind] || "open") === "open"
        cardState = opens && cardHere ? "card" : ""
        if (cardState !== "") {
            claudeGoneTimer.stop()
            claudeGone = null
            claudeGoneLater = null
            if (claudeDone && claudeDone.sessionId === cardSession) {
                claudeDoneTimer.stop()
                claudeDone = null
            }
        }
    }
    // Na tela: avisa o servidor, que começa a contar o tempo do aviso.
    Timer {
        interval: Math.min(900, 360 * root.scale)
        running: root.cardOpen && root.cardId > 0 && root.cardId !== root.shownId
        onTriggered: {
            root.shownId = root.cardId
            ClaudeSessions.shown(root.cardId)
        }
    }
    function openChatOf(sessionId) {
        claudeGoneTimer.stop()
        claudeGone = null
        claudeGoneLater = null
        Shell.handOffForeground()
        Qt.callLater(() => ClaudeSessions.openChat(sessionId))
    }

    // Bolhas ao lado da ilha, recolhida ou aberta: discos na linha da pílula
    // (ao longo da borda; nas laterais, em cima e embaixo), empilhando para
    // fora. Nos cantos todas vão para o lado aberto. Ordem à direita:
    // notificação (só recolhida: aberta, a lista já está à mostra), som.
    // Escondida (Config > Ilha recolhida): recolhida, nada aparece (nem as
    // bolhas); a borda ainda abre com o mouse e o resumo da notificação vem.
    readonly property bool hiddenIsland: !floating && islandCfg.collapsed === "hidden"
    // Sem conta (ou na fila), nada além da ilha: nem bolhas nem painéis na borda.
    // Recolhida com o ponto (ou escondida) não há pílula ao lado: as bolhas
    // (som, a Tama do aviso, fixados) boiavam sozinhas longe do ponto. Só
    // com a hora ou a ilha aberta; o aviso fica no próprio ponto, vermelho.
    readonly property bool bubblesOn: hasIsland && !fleeing && (expanded || clockPill) && !Account.locked
    readonly property real bubbleD: 24
    // Na linha da pílula, a 12 px dela, soltas (sem ponte com a moldura nem
    // com a pílula); entre si encostam e somam numa gota só.
    readonly property real bubbleGap: 12
    readonly property real bubbleStep: bubbleD
    // Quanto cada bolha gruda na vizinha (smooth union do shader).
    function bubbleJoin(n) {
        return 12
    }
    // Claude trabalhando, esperando ou com tarefa em segundo plano (Config >
    // Claude > Bolha); quantas sessões e se alguma espera você.
    readonly property var claudeBusy: (ClaudeSessions.sessions || []).filter(s => !s.hidden
        && (s.status === "working" || s.status === "waiting" || (s.background || []).length > 0))
    readonly property bool claudeBubbleOn: claudeCfg.bubble !== false && claudeBusy.length > 0
    // Da pílula para fora: Claude, som, notificação.
    readonly property var rightBubbles: [claudeBubbleOn ? "claude" : "", soundBubbleOn ? "sound" : "",
        alerting ? "alert" : ""].filter(k => k !== "")
    // Centro da bolha na vaga n (pode ser fracionária, deslizando) do lado
    // side, com a ilha do tamanho w × h.
    function bubbleCenter(side, n, w, h) {
        const b = boxFor(w, h)
        const s = corner ? -ax : side
        // Nos cantos com o ponto a ilha não tem tamanho: começa depois da curva.
        const start = corner && w < 1 ? t.frame.radius : 0
        const off = start + bubbleGap + bubbleD / 2 + n * bubbleStep
        // No meio da parte da pílula fora da moldura (a mesma linha da hora).
        const dc = floating ? floatGap + pillDeep / 2 : islandSideT + bubbleD / 2
        if (vertical)
            return Qt.point(ax < 0 ? dc : width - dc, s < 0 ? b.y - off : b.y + b.height + off)
        return Qt.point(s < 0 ? b.x - off : b.x + b.width + off, ay < 0 ? dc : height - dc)
    }
    // Fixados à esquerda (Pins). O modelo só muda quando a lista muda de
    // verdade: qualquer mudança na config recria o objeto e as bolhas
    // nasceriam de novo.
    readonly property string leftKey: JSON.stringify(((Config.shell.island || {}).bubbles || {}).left || [])
    property var leftModel: []
    onLeftKeyChanged: syncLeft()
    function syncLeft() {
        const list = JSON.parse(leftKey)
        // O shader tem 10 vagas; as da direita usam até 3.
        leftModel = Array.isArray(list) ? list.slice(0, 7) : []
    }
    function leftSlot(i) {
        return i + (corner ? rightBubbles.length : 0)
    }
    property var leftItems: []
    function collectLeft() {
        const out = []
        for (let i = 0; i < leftRepeater.count; ++i)
            if (leftRepeater.itemAt(i))
                out.push(leftRepeater.itemAt(i))
        leftItems = out
    }
    // Clique numa bolha fixada: widgets abrem o painel deles.
    function openPin(entry) {
        if (entry.type !== "widget") {
            Pins.open(entry)
            return
        }
        if (entry.target === "cpu" || entry.target === "ram") {
            Pins.open({ type: "app", target: "taskmgr.exe" })
            return
        }
        expanded = true
        islandItem.extraTab = entry.target === "battery" ? "Energia" : "Controles"
    }
    readonly property var bubbleItems: [alertBubble, soundBubble, claudeBubble].concat(leftItems)
    function bubbleCircle(i) {
        return i < bubbleItems.length && bubbleItems[i] ? bubbleItems[i].circle : Qt.vector4d(0, 0, 0, 0)
    }
    // Área de clique das bolhas, já no lugar final (a mola não refaz a
    // máscara). A máscara também recorta o desenho: a folga (maskPad) cobre
    // a contagem, o anel e a ponte até a vizinha.
    readonly property var bubbleMask: bubbleItems.filter(b => b && b.shown).map(b => {
        // Sendo arrastada, a área vai com ela.
        const c = b.dragging ? b.c : bubbleCenter(b.side, b.slot, targetW, targetH)
        const r = bubbleD / 2 + b.maskPad
        return Qt.rect(c.x - r, c.y - r, 2 * r, 2 * r)
    }).concat(bubbleItems.filter(b => b && b.tipShown).map(b => b.tipRect))
    onBubbleMaskChanged: applyMask(expanded)

    // Painéis desacoplados da ilha, presos a um lugar da borda da tela: os
    // 4 cantos e o meio de cada lateral (o lugar da própria ilha não).
    // Config: widgets.corners = { "right": ["claude", "notifications"], "bottom-right": ["media"] }:
    // num mesmo lugar os painéis se empilham.
    readonly property var spots: ["top-left", "top", "top-right", "left", "right", "bottom-left", "bottom", "bottom-right"]
    // Nomes e glifos: os mesmos da borda e das docks (Panels).
    readonly property var panelNames: Panels.names
    readonly property var panelGlyphs: Panels.glyphs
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
    // Todos os lugares, de todas as telas: { "right": ["claude", "media"] }.
    // Docks ligadas: sem os painéis que moram numa dock (Docks.corners).
    readonly property var allCorners: {
        const w = Config.shell.widgets || {}
        const m = Object.assign({}, Docks.enabled ? Docks.corners() : (w.corners || {}))
        // Versão anterior: só a mídia, em widgets.media.
        if (!w.corners && w.media && w.media !== "off" && Panels.inDocks.indexOf("media") < 0)
            m[w.media] = "media"
        const out = {}
        // Um painel mora num lugar só (o primeiro, se a config repetir).
        const seen = []
        for (const sp of spots) {
            // Versão anterior: um painel por lugar (texto, não lista).
            // Desligados (Organizar widgets) não aparecem em lugar nenhum.
            const list = nameList(m[sp]).filter(p => panelNames[p] && seen.indexOf(p) < 0 && WidgetRegistry.offList.indexOf(p) < 0)
            seen.push(...list)
            if (list.length > 0)
                out[sp] = list
        }
        return out
    }
    // No lugar da ilha o painel volta para ela; numa tela sem ilha
    // (Estender, ilha só na principal) o lugar fica livre.
    function shownAt(spot, panel) {
        return spot !== position || (extend && screensCfg.island === "primary" && screenOf(panel) !== Shell.primaryScreen)
    }
    // Os desta tela.
    readonly property var corners: {
        const out = {}
        for (const sp in allCorners) {
            const list = allCorners[sp].filter(p => panelHere(p) && shownAt(sp, p))
            if (list.length > 0)
                out[sp] = list
        }
        return out
    }
    // Fora da ilha em qualquer tela (na borda ou numa dock): o botão deles some da ilha.
    readonly property var dockedPanels: Object.keys(allCorners).reduce((all, k) => all.concat(allCorners[k].filter(p => shownAt(k, p))), [])
                                        .concat(Panels.inDocks)
    function cornerOf(panel) {
        for (const sp in allCorners)
            if (allCorners[sp].indexOf(panel) >= 0 && shownAt(sp, panel))
                return sp
        return ""
    }
    // Arrumação dentro de um lugar (arrastando no painel da borda):
    // widgets.beside = os que ficam ao lado do anterior, na mesma linha;
    // widgets.buttons = os que viram botão redondo, como na ilha.
    readonly property var besideList: nameList((Config.shell.widgets || {}).beside)
    readonly property var buttonList: nameList((Config.shell.widgets || {}).buttons)
    // rows: [["controls"], ["claude", "power"]]; buttons: ["notifications"].
    // Os que não vieram (a mídia escondida) ficam onde estavam, no fim.
    function arrange(spot, rows, buttons) {
        const all = rows.reduce((a, r) => a.concat(r), []).concat(buttons)
        const m = Object.assign({}, allCorners)
        m[spot] = all.concat((allCorners[spot] || []).filter(p => all.indexOf(p) < 0))
        const beside = besideList.filter(p => all.indexOf(p) < 0)
        for (const r of rows)
            beside.push(...r.slice(1))
        Config.setValue("shell", "widgets.beside", beside)
        Config.setValue("shell", "widgets.buttons", buttonList.filter(p => all.indexOf(p) < 0).concat(buttons))
        Config.setValue("shell", "widgets.corners", m)
    }
    // Painel da borda como botão (ou de volta a painel), pelo menu.
    function setButton(panel, on) {
        Config.setValue("shell", "widgets.beside", besideList.filter(p => p !== panel))
        Config.setValue("shell", "widgets.buttons", buttonList.filter(p => p !== panel).concat(on ? [panel] : []))
    }
    // Manda o painel para um lugar ("" = de volta para a ilha), na tela
    // `screen` (Estender; vazio = a desta janela). Se já há painéis lá,
    // ele entra embaixo deles (empilha).
    function dock(panel, spot, screen) {
        const where = extend && spot !== "" ? (screen || homeScreen) : ""
        if (!WidgetRegistry.moveTo(panel, spot === "" ? "island" : "edge", { spot: spot, screen: where }))
            return
        // Mostra onde ficou: o painel abre lá por um instante, e a pílula diz.
        const names = sendMenu.cornerNames
        peek("", (spot === "" ? qsTr("%1 voltou para a ilha").arg(panelNames[panel]) : panelNames[panel] + " → " + names[spot].toLowerCase()), "", "")
        if (spot !== "")
            Qt.callLater(() => {
                for (const w of windowList())
                    if (where === "" || w.homeScreen === where)
                        for (const e of w.edgeItems)
                            if (e.corner === spot)
                                e.reveal()
            })
    }
    // Esta e as janelas das outras telas.
    function windowList() {
        return family ? family.windowList() : [root]
    }
    function openSendMenu(panel, x, y) {
        // Claude fica sempre na ilha: só tem menu se uma config antiga o pôs na borda.
        if (!WidgetRegistry.movable(panel) && cornerOf(panel) === "")
            return
        sendMenu.openFor(panel, x, y)
    }
    readonly property bool sendMenuOpen: sendMenu.visible
    // Abre o painel no lugar dele, se estiver fora da ilha.
    // De uma bolha (collapse): a ilha pode ter aberto no caminho, fecha.
    // De dentro da ilha aberta (a hora, um atalho), ela fica como está.
    function openDocked(panel, collapse) {
        // Numa dock: abre o popover dela.
        const dockId = Docks.enabled ? Docks.widgetDock(panel) : ""
        // Dock "em todas as telas": a cópia desta tela.
        const docks = dockId !== "" && family && family.dockWindowList
                      ? family.dockWindowList().filter(d => d && d.dockId === dockId) : []
        const dw = docks.find(d => d.copyScreen === homeScreen) || docks[0] || null
        if (dw && dw.visible) {
            if (collapse !== false)
                expanded = false
            dw.openPopover(panel)
            return true
        }
        if (openDockedHere(panel, collapse))
            return true
        // Mandado para outra tela (Estender): abre lá.
        for (const w of windowList())
            if (w !== root && w.openDockedHere(panel, false)) {
                if (collapse !== false)
                    expanded = false
                return true
            }
        return false
    }
    function openDockedHere(panel, collapse) {
        for (const e of edgeItems)
            if (e.has(panel)) {
                if (collapse !== false)
                    expanded = false
                e.toggleFromOutside()
                return true
            }
        return false
    }
    property var edgeItems: []
    function collectEdges() {
        const out = []
        for (let i = 0; i < edgeRepeater.count; ++i)
            if (edgeRepeater.itemAt(i))
                out.push(edgeRepeater.itemAt(i))
        edgeItems = out
    }
    function edgeShape(i) {
        return i < edgeItems.length ? edgeItems[i].shape : Qt.vector4d(0, 0, 0, 0)
    }
    function edgeSmooth(i) {
        return i < edgeItems.length ? edgeItems[i].smoothing : 0
    }
    readonly property var edgeMask: edgeItems.map(e => e.maskRect).filter(r => r.width > 0)
    onEdgeMaskChanged: applyMask(expanded)

    // Caixa aberta: tamanho pelo conteúdo. Recolhida com o ponto: nas bordas,
    // uma faixa ao longo da borda sem profundidade; nos cantos, nada.
    readonly property real openW: vertical ? islandItem.preferredWidth - edgeGapW
                                           : Math.min(islandItem.maxWidthH, islandItem.preferredWidthH - edgeGapW)
    readonly property real openH: Math.min(islandItem.preferredHeight - edgeGapH, vertical ? height - 120 : islandItem.maxHeightH)
    readonly property real span: t.island.collapsed.width
    // Fugindo (Alt): a ilha encolhe até sumir na moldura, com a mesma mola.
    readonly property real targetW: fleeing || !hasIsland ? 0 : expanded ? openW
                                  : cardOpen ? cardW
                                  : peeking ? peekLong
                                  : claudeShown ? (vertical ? pillDeep : claudeLong)
                                  : clockPill ? (vertical ? pillDeep : pillLong)
                                  : (vertical || corner ? 0 : span)
    readonly property real targetH: fleeing || !hasIsland ? 0 : expanded ? openH
                                  : cardOpen ? cardH
                                  : peeking ? pillDeep
                                  : claudeShown ? (vertical ? claudeTall : pillDeep)
                                  : clockPill ? (vertical ? pillTall : pillDeep)
                                  : (vertical ? span : 0)
    property real iw: targetW
    property real ih: targetH
    // Quanto a ilha avança para dentro da tela.
    readonly property real depth: corner ? Math.min(iw, ih) : vertical ? iw : ih
    // Recolhida ainda precisa de uma área para o hover.
    readonly property real hoverMin: corner ? Math.max(28, t.frame.thickness * 2.5) : t.frame.thickness

    Behavior on iw { SpringAnimation { id: springW; spring: root.t.anim.spring.spring; damping: root.t.anim.spring.damping; mass: root.t.anim.spring.mass; epsilon: root.t.anim.spring.epsilon; onRunningChanged: root.settle() } }
    Behavior on ih { SpringAnimation { id: springH; spring: root.t.anim.spring.spring; damping: root.t.anim.spring.damping; mass: root.t.anim.spring.mass; epsilon: root.t.anim.spring.epsilon; onRunningChanged: root.settle() } }

    // Caixa na tela, presa à borda ou ao canto.
    function boxFor(w, h) {
        const x = ax < 0 ? floatGap : ax > 0 ? width - w - floatGap : (width - w) / 2
        const y = ay < 0 ? floatGap : ay > 0 ? height - h - floatGap : (height - h) / 2
        return Qt.rect(x, y, w, h)
    }

    // Janelas minimizadas encolhem para a ilha (e voltam dela): a caixa da
    // ilha como está, com um mínimo para a animação não sumir num ponto.
    // Tela sem ilha: o Windows anima como sempre.
    readonly property rect minimizeTarget: hasIsland ? boxFor(Math.max(iw, 48), Math.max(ih, t.frame.thickness + 8)) : Qt.rect(0, 0, 0, 0)
    onMinimizeTargetChanged: Shell.setMinimizeTarget(root, minimizeTarget)

    // Para o shader, a ilha passa das bordas que toca, escondendo os cantos
    // daquele lado.
    readonly property rect islandRect: {
        // Sem ilha nesta tela: fora da janela, o shader nem a vê.
        if (!hasIsland)
            return Qt.rect(-4000, -4000, 0, 0)
        const b = boxFor(iw, ih), r = t.island.radius
        // Solta: a caixa como é, com os quatro cantos redondos.
        if (floating)
            return b
        const left = ax < 0 ? r : 0, right = ax > 0 ? r : 0
        const up = ay < 0 ? r : 0, down = ay > 0 ? r : 0
        return Qt.rect(b.x - left, b.y - up, b.width + left + right, b.height + up + down)
    }

    // Progresso do conteúdo em ms: cada aba aparece com atraso escalonado.
    property real contentT: 0
    readonly property real contentTotal: (t.anim.contentDelayMs + Config.shell.tabs.length * t.anim.contentStaggerMs + t.anim.contentFadeMs) * scale
    NumberAnimation { id: contentAnim; target: root; property: "contentT" }

    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
    title: "Tamashi"

    onExpandedChanged: {
        // Abriu: o resumo da notificação já está na lista.
        if (expanded) {
            peekTimer.stop()
            peekText = ""
            peekMore = 0
            claudeDoneTimer.stop()
            claudeDone = null
            claudeGoneTimer.stop()
            claudeGone = null
            // A pessoa abriu a ilha com o card na tela: ele vira o ponto.
            if (cardState === "card" && shownId === cardId)
                cardState = "dot"
        }
        if (!expanded) {
            openedByKeyboard = false
            Shell.islandCollapsed()
            // Soltou enquanto a ilha estava aberta: "Pendente no app" agora.
            if (claudeGoneLater) {
                claudeGone = claudeGoneLater
                claudeGoneLater = null
                claudeGoneTimer.restart()
            }
        }
        contentAnim.stop()
        contentAnim.to = expanded ? contentTotal : 0
        contentAnim.duration = expanded ? contentTotal : 90 * scale
        contentAnim.start()
        if (expanded)
            applyMask(true)
    }

    // A área de clique cresce na hora de abrir (com folga para o overshoot)
    // e só encolhe depois que a mola assenta.
    function applyMask(big) {
        const th = t.frame.thickness
        // Fugiu (Alt): só a moldura pega clique. Espera a ilha encolher antes,
        // porque o recorte também corta o desenho e ela sumiria seca.
        if (fleeMasked || !hasIsland) {
            Shell.setInputRegion(root, frameInsets, t.frame.radius, Qt.rect(0, 0, 0, 0), hasIsland ? [] : edgeMask)
            return
        }
        // Recolhida já cobre o tamanho para onde a mola vai (o resumo da
        // notificação estica a pílula): sem isso o recorte cortava o desenho
        // até a mola assentar.
        let w = big ? Math.max(iw, openW) : Math.max(iw, targetW)
        let h = big ? Math.max(ih, openH) : Math.max(ih, targetH)
        // Recolhida ainda precisa da área do hover.
        if (vertical || corner) w = Math.max(w, hoverMin)
        if (!vertical || corner) h = Math.max(h, hoverMin)
        const b = boxFor(w, h)
        const pad = t.frame.smoothing + 0.05 * Math.max(w, h)
        const r = Qt.rect(b.x - pad, b.y - pad, b.width + 2 * pad, b.height + 2 * pad)
        Shell.setInputRegion(root, frameInsets, t.frame.radius, r, bubbleMask.concat(edgeMask))
    }

    // Assentou: a área de clique volta ao tamanho exato da ilha (aberta ou
    // recolhida), sem sobra bloqueando cliques nos apps embaixo.
    function settle() {
        if (!springW.running && !springH.running)
            applyMask(expanded)
    }

    // Trocar de aba muda o tamanho da ilha aberta. A área de clique também
    // recorta o desenho (SetWindowRgn), então precisa crescer antes da mola.
    onOpenWChanged: if (expanded) applyMask(true)
    onTargetWChanged: if (!expanded) applyMask(false)
    onTargetHChanged: if (!expanded) applyMask(false)
    onOpenHChanged: if (expanded) applyMask(true)

    Component.onCompleted: {
        syncLeft()
        Shell.attach(root)
        Shell.setMinimizeTarget(root, minimizeTarget)
        applyMask(false)
        // Cria a Pesquisa já: ela monta a lista de apps em segundo plano.
        Search.count
        // tamashi.exe --open-config ["Grupo · Item"]: abre a Config ao subir
        // (testes e atalhos; só a ilha da tela principal).
        const args = Qt.application.arguments
        const i = args.indexOf("--open-config")
        if (i >= 0 && isPrimary)
            Qt.callLater(() => showConfig(args[i + 1] || ""))
    }
    // Teclado da janela: a ilha (Pesquisa, Config...) ou um painel da borda
    // digitando (Notas). Ganhou: o campo de quem pediu pega o foco.
    readonly property bool edgeKeyboard: edgeItems.some(e => e && e.wantsKeyboard)
    readonly property bool keyboard: islandItem.interactive || edgeKeyboard
    onKeyboardChanged: {
        Shell.setInteractive(root, keyboard)
        if (keyboard && edgeKeyboard)
            Qt.callLater(() => { for (const e of edgeItems) if (e.wantsKeyboard) e.focusInput() })
    }

    // Notas em tela cheia: uma janela própria; minimizar devolve para onde
    // estava (o lugar da borda, ou a ilha).
    function openNotesWindow(path, from) {
        if (from === "")
            expanded = false
        notesWindow.openAt(path, from)
    }
    NotesWindow {
        id: notesWindow
        host: root
    }
    // Organizar widgets: uma seção da Config.
    function openOrganize() {
        showConfig("Funcionalidades · Organizar widgets")
    }
    // Abre a ilha na aba Notas (a janela de tela cheia minimizou de volta).
    function showNotesTab() {
        expanded = true
        const i = islandItem.tabs.indexOf("Notas")
        if (i >= 0) {
            islandItem.extraTab = ""
            islandItem.currentTab = i
        }
    }

    // Abre a Config no modal; com `section` ("Grupo · Item"), direto nela (o menu do fundo
    // de uma dock: "Config de docks…" abre em Funcionalidades · Docks). A ilha recolhe.
    function showConfig(section) {
        expanded = false
        configWindow.openAt(section || "")
    }
    ConfigWindow {
        id: configWindow
        host: root
    }

    // Clicou em outro app com a Pesquisa aberta: fecha a ilha.
    onActiveChanged: {
        if (!active && islandItem.interactive) {
            expanded = false
            // Digitando no card e clicou fora: recolhe pro ponto.
            if (cardOpen)
                cardState = "dot"
        }
    }
    onWidthChanged: applyMask(expanded)
    onHeightChanged: applyMask(expanded)
    onPositionChanged: applyMask(expanded)

    Connections {
        target: Config
        function onChanged() { root.applyMask(root.expanded) }
    }
    onHasIslandChanged: {
        if (!hasIsland)
            expanded = false
        applyMask(expanded)
    }

    // Alt segurado com o mouse sobre a ilha: ela some e deixa clicar no que
    // está atrás. Soltar o Alt (ou tirar o mouse dali) traz de volta, recolhida.
    // Aberta pelo teclado (Win, atalho) e ainda sem foco: digitar vai para a
    // Pesquisa. Aberta pelo mouse, não: a pessoa pode estar digitando em
    // outro app com o mouse parado sobre a ilha.
    property bool openedByKeyboard: false
    // Aberta pelo teclado (Win, atalho) ou no Win+Tab/Alt+Tab: as docks
    // escondidas desta tela aparecem até ela recolher (DockWindow). Pelo
    // mouse, não.
    readonly property bool keyboardOpen: expanded && (openedByKeyboard || islandItem.taskView)
    // Win+Tab/Alt+Tab na aba Apps desta ilha (o DockTaskView não toma o lugar dela).
    readonly property bool taskViewOpen: expanded && islandItem.taskView
    // Com docks que mostram apps, o Win+Tab/Alt+Tab é delas (DockTaskView): a ilha não abre.
    function docksTakeTaskView() {
        return !!family && !!family.dockTaskView && family.dockTaskView.claims()
    }
    // Ilha aberta (pelo teclado ou pelo mouse) e ainda sem foco: digitar vai
    // para a Pesquisa. Aberta pelo mouse ela fecha quando o mouse sai, então
    // só pega o que é digitado com ela aberta na frente.
    readonly property bool typeToSearch: expanded && !islandItem.interactive
    onTypeToSearchChanged: Shell.setTypeToSearch(root, typeToSearch)

    property bool altHeld: false
    property bool fleeing: false
    property bool fleeMasked: false
    onFleeingChanged: {
        if (fleeing) {
            expanded = false
            fleeMaskTimer.restart()
        } else {
            fleeMaskTimer.stop()
            fleeMasked = false
            applyMask(true)
        }
    }
    Timer {
        id: fleeMaskTimer
        interval: 280
        onTriggered: {
            root.fleeMasked = true
            root.applyMask(false)
        }
    }
    Timer {
        interval: 50
        repeat: true
        running: root.altHeld
        onTriggered: {
            // O soltar do Alt se perdeu (Alt+Tab em notebook): sem isso a
            // ilha fugia do mouse até apertar o Alt de novo.
            if (Shell.releaseStuckAlt())
                return
            // Cursor nas coordenadas desta janela (cada monitor com a sua escala).
            const c = Shell.cursorIn(root)
            const x = c.x, y = c.y
            const b = root.islandRect
            const pad = 8
            const inside = x >= b.x - pad && x <= b.x + b.width + pad && y >= b.y - pad && y <= b.y + b.height + pad
            // Ao fugir, guarda a área da ilha aberta: depois de recolhida, ela
            // continua valendo enquanto o Alt estiver segurado.
            if (inside && !root.fleeing)
                root.fleeArea = Qt.rect(b.x - pad, b.y - pad, b.width + 2 * pad, b.height + 2 * pad)
            const a = root.fleeArea
            const inArea = x >= a.x && x <= a.x + a.width && y >= a.y && y <= a.y + a.height
            root.fleeing = inside || (root.fleeing && inArea)
            // Os painéis da borda abertos fogem do mesmo jeito, cada um por si.
            for (const e of root.edgeItems) {
                if (!e)
                    continue
                const eb = e.box
                const onIt = e.sw > 1 && x >= eb.x - pad && x <= eb.x + eb.width + pad && y >= eb.y - pad && y <= eb.y + eb.height + pad
                if (onIt && !e.fleeing)
                    e.fleeArea = Qt.rect(eb.x - pad, eb.y - pad, eb.width + 2 * pad, eb.height + 2 * pad)
                const fa = e.fleeArea
                e.fleeing = onIt || (e.fleeing && x >= fa.x && x <= fa.x + fa.width && y >= fa.y && y <= fa.y + fa.height)
            }
        }
    }
    property rect fleeArea
    onAltHeldChanged: {
        if (!altHeld) {
            fleeing = false
            for (const e of edgeItems)
                if (e)
                    e.fleeing = false
        }
    }
    Connections {
        target: Shell
        // Atalhos abrem a ilha do monitor onde está o mouse; a que já está
        // aberta pelo atalho (ou no Win+Tab) continua recebendo os seguintes.
        function onToggleIslandRequested() {
            if (!root.expanded && !Shell.isTargetWindow(root))
                return
            root.openedByKeyboard = !root.expanded
            root.expanded = !root.expanded
        }
        function onTypedToSearch(text) {
            if (root.typeToSearch)
                islandItem.typeToSearch(text)
        }
        function onConfigRequested(section) {
            if (root.isPrimary && root.hasIsland)
                root.showConfig(section)
        }
        function onSearchRequested() {
            if (islandItem.searchActive || Shell.isTargetWindow(root))
                islandItem.toggleSearch()
        }
        function onTaskViewStep(delta) {
            if (root.docksTakeTaskView())
                return
            if ((root.expanded && islandItem.taskView) || Shell.isTargetWindow(root))
                islandItem.taskViewStep(delta)
        }
        function onTaskViewArrow(dx, dy) {
            if (!root.docksTakeTaskView())
                islandItem.taskViewArrow(dx, dy)
        }
        function onTaskViewCommit() {
            if (!root.docksTakeTaskView())
                islandItem.taskViewCommit()
        }
        // Esc no meio do Win+Tab/Alt+Tab: a ilha recolhe sem abrir nada.
        function onTaskViewCancel() { islandItem.taskViewCancel() }
        function onAltHeldChanged(held) { root.altHeld = held }
    }
    Connections {
        target: Windows
        property int last: 0
        // App novo pedindo atenção: a bolha pulsa como numa notificação.
        function onFlashingChanged() {
            const grew = Windows.flashingCount > last
            last = Windows.flashingCount
            if (grew && !Docks.enabled && root.notifyOn && root.visible && !root.expanded && !root.fleeing)
                alertBubble.burst()
        }
    }
    Connections {
        target: Notifications
        // Recolhida e na tela: a bolha pulsa e a pílula mostra o resumo (o
        // som o NotificationService toca uma vez só, não por monitor).
        // Aberta, só conta como não lida.
        function onArrived(app, title, body) {
            if (!root.notifyOn || !root.hasIsland || !root.visible || root.expanded || root.fleeing)
                return
            alertBubble.burst()
            if (root.peekOn) {
                const item = Notifications.items.find(n => n.app === app && n.title === title)
                root.peek(app, title, body, item ? item.icon : "")
            }
        }
    }

    // De tempos em tempos a bolha da notificação pulsa forte de novo.
    Timer {
        interval: 25000
        repeat: true
        running: root.alerting && root.visible && !Shell.fullscreenApp
        onTriggered: if (!root.fleeing) alertBubble.burst()
    }
    // CPU, memória e bateria só são lidas com a bolha delas aparecendo.
    Binding {
        target: SystemStats
        property: "active"
        value: root.visible && root.leftItems.some(b => b.shown && b.needsStats)
    }
    // Fixou ou desafixou pelo Explorer: avisa numa linha na pílula.
    Connections {
        target: Pins
        function onPinned(name, added) {
            if (root.visible && !root.expanded)
                root.peek("", (added ? qsTr("Fixado: %1") : qsTr("Desafixado: %1")).arg(name), "", "")
        }
    }
    // Cartão de mídia na tela (na ilha ou num lugar da borda): a Tama dele
    // dança com o som.
    readonly property bool mediaShown: Media.playing && ((expanded && islandItem.currentName === "Mídia")
                                                         || edgeItems.some(e => e.open && e.has("media")))
    // O medidor de som só roda enquanto a bolha do som (ou o cartão) aparece.
    Binding {
        target: AudioLevel
        property: "active"
        value: root.visible && (soundBubble.shown || root.mediaShown)
    }
    // Escondida por um app em tela cheia neste monitor: volta recolhida.
    onVisibleChanged: {
        if (!visible)
            expanded = false
    }

    // Entrada suave: a moldura aparece num fade curto em vez de surgir seca.
    Item {
        id: stage
        anchors.fill: parent
        opacity: 0
        NumberAnimation on opacity { to: 1; duration: 220; easing.type: Easing.OutCubic }

        ShaderEffect {
            anchors.fill: parent
            property vector2d size: Qt.vector2d(width, height)
            property vector4d insets: Qt.vector4d(root.frameInsets.x, root.frameInsets.y, root.frameInsets.width, root.frameInsets.height)
            property vector4d radii: root.frameRadii
            // Encolhe junto com a ilha: recolhida não sobra relevo na moldura.
            // Solta: sem curva de encaixe (ela nem encosta na moldura).
            property real smoothing: root.floating ? 0 : Math.min(root.t.frame.smoothing, Math.max(0, root.depth))
            property vector4d island: Qt.vector4d(root.islandRect.x, root.islandRect.y, root.islandRect.width, root.islandRect.height)
            property real islandRadius: root.t.island.radius
            // Transparência da moldura e da ilha (Config > Moldura).
            property color color: Qt.alpha(root.t.frame.color, root.t.frame.opacity === undefined ? 1 : root.t.frame.opacity)
            // Bolhas ao lado da ilha (centro e raio).
            property vector4d bubble0: root.bubbleCircle(0)
            property vector4d bubble1: root.bubbleCircle(1)
            property vector4d bubble2: root.bubbleCircle(2)
            property vector4d bubble3: root.bubbleCircle(3)
            property vector4d bubble4: root.bubbleCircle(4)
            property vector4d bubble5: root.bubbleCircle(5)
            property vector4d bubble6: root.bubbleCircle(6)
            property vector4d bubble7: root.bubbleCircle(7)
            property vector4d bubble8: root.bubbleCircle(8)
            property vector4d bubble9: root.bubbleCircle(9)
            // Bolhas soltas: só encostam na moldura e na ilha, sem ponte.
            property real bubbleSmoothing: 0
            // Painéis nos lugares da borda.
            property vector4d widget0: root.edgeShape(0)
            property vector4d widget1: root.edgeShape(1)
            property vector4d widget2: root.edgeShape(2)
            property vector4d widget3: root.edgeShape(3)
            property vector4d widget4: root.edgeShape(4)
            property vector4d widget5: root.edgeShape(5)
            property vector4d widget6: root.edgeShape(6)
            property vector4d widget7: root.edgeShape(7)
            property vector4d widgetSmoothingA: Qt.vector4d(root.edgeSmooth(0), root.edgeSmooth(1), root.edgeSmooth(2), root.edgeSmooth(3))
            property vector4d widgetSmoothingB: Qt.vector4d(root.edgeSmooth(4), root.edgeSmooth(5), root.edgeSmooth(6), root.edgeSmooth(7))
            property real widgetRadius: root.t.island.radius
            fragmentShader: "qrc:/shaders/frame.frag.qsb"
            // Guarda o resultado numa textura: com a Alma animando, cada quadro
            // só recompõe a textura em vez de recalcular o SDF na tela inteira.
            layer.enabled: true
        }

        Island {
            id: islandItem
            visible: root.hasIsland
            // Fugindo: o conteúdo some antes da forma terminar de encolher.
            opacity: root.fleeing ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            // Recolhida (profundidade 0) ainda precisa de uma faixa para o hover.
            readonly property rect pill: root.boxFor(root.vertical || root.corner ? Math.max(root.iw, root.hoverMin) : root.iw,
                                                     root.vertical && !root.corner ? root.ih : Math.max(root.ih, root.hoverMin))
            // Solta: o item vai até a borda (o vão fica com a ilha, para o hover).
            readonly property rect box: Qt.rect(root.ax < 0 ? pill.x - root.edgeGapW : pill.x,
                                                root.ay < 0 ? pill.y - root.edgeGapH : pill.y,
                                                pill.width + root.edgeGapW, pill.height + root.edgeGapH)
            x: box.x
            y: box.y
            width: box.width
            height: box.height
            ax: root.ax
            ay: root.ay
            tokens: root.t
            // Mídia virou parte dos Controles; Controles, Bandeja, Config e
            // Energia abrem pelos botões da ilha. Configs antigas ainda as listam.
            // Notas e Áreas na borda: a aba sai da ilha.
            tabs: Config.shell.tabs.filter(t => ["Mídia", "Controles", "Bandeja", "Config", "Energia"].indexOf(t) < 0
                                               && !(t === "Notas" && root.dockedPanels.indexOf("notes") >= 0)
                                               && !(t === "Áreas de trabalho" && root.dockedPanels.indexOf("desktops") >= 0))
            onNotesPopOut: path => root.openNotesWindow(path, "")
            onConfigRequested: section => root.showConfig(section)
            shell: Config.shell
            expanded: root.expanded
            contentT: root.contentT
            onExpandRequested: root.expanded = true
            onCollapseRequested: root.expanded = false
            clockPill: root.clockPill
            hiddenIsland: root.hiddenIsland
            clockSeconds: root.clockSeconds
            notifyOn: root.notifyOn
            edgeInset: root.floating ? root.floatGap : root.islandSideT
            // Fora da ilha ou desligado: o botão some daqui.
            docked: root.dockedPanels.concat(WidgetRegistry.offList)
            onSendRequested: (panel, x, y) => root.openSendMenu(panel, x, y)
            onDockedOpenRequested: panel => root.openDocked(panel, false)
            // Notificações fora da ilha: o resumo não abre a ilha no hover
            // (o clique nele abre o painel da borda).
            peekOpensDocked: root.dockedPanels.indexOf("notifications") >= 0
            // Mouse numa bolha ao lado da ilha aberta: não conta como saída.
            bubbleHovered: root.bubbleItems.some(b => b && b.hovered)
            peekText: root.peeking ? root.peekText : ""
            peekIcon: root.peekIcon
            peekMore: root.peekMore
            claudeMode: root.claudeShown ? root.claudeMode : ""
            claudeLive: root.claudeLive
            claudeDone: root.claudeDone
            claudeShow: root.claudeShow
            claudeTint: root.claudeTint
            claudeGlyph: root.claudeCfg.glyph === "tama" ? "tama" : "asterisk"
            claudeActive: root.visible && !Shell.fullscreenApp
            claudePending: root.claudePending
            claudeGone: root.claudeGone
            claudePulse: root.claudePulse
            claudeCfg: root.claudeCfg
            onCardRequested: if (root.cardState === "dot") root.cardState = "card"
            onCardCollapseRequested: if (root.cardState === "card") root.cardState = "dot"
            onCardDismissed: root.answeredId = root.cardId
            onClaudeChatRequested: if (root.claudeGone) root.openChatOf(root.claudeGone.sessionId)
        }

        // Notificação não vista (ou app pedindo atenção): a Tama vermelha.
        AlertBubble {
            id: alertBubble
            host: root
            side: 1
            slot: root.rightBubbles.indexOf("alert")
            onClicked: if (!root.openDocked("notifications")) root.expanded = true
            onRightClicked: (x, y) => root.openSendMenu("notifications", x, y)
        }

        // Claude trabalhando: clicar abre a aba do Claude (o "Agora" no topo).
        ClaudeBubble {
            id: claudeBubble
            host: root
            side: 1
            slot: root.rightBubbles.indexOf("claude")
            count: root.claudeBusy.length
            waiting: root.claudeBusy.some(s => s.status === "waiting")
            tint: root.claudeTint
            glyph: root.claudeCfg.glyph === "tama" ? "tama" : "asterisk"
            tip: root.claudeBusy.length === 1 ? ((root.claudeBusy[0].title || root.claudeBusy[0].project) + " · " + (root.claudeBusy[0].activity || "Claude"))
                : qsTr("%1 sessões do Claude").arg(root.claudeBusy.length)
            onClicked: {
                if (root.openDocked("claude"))
                    return
                root.expanded = true
                islandItem.extraTab = "Claude"
            }
            onRightClicked: (x, y) => root.openSendMenu("claude", x, y)
        }

        // Painéis desacoplados, um por lugar da borda.
        Repeater {
            id: edgeRepeater
            model: root.spots
            delegate: EdgeWidget {
                required property string modelData
                host: root
                corner: modelData
                panels: root.corners[modelData] || []
            }
            onItemAdded: Qt.callLater(root.collectEdges)
            onItemRemoved: Qt.callLater(root.collectEdges)
        }

        // Itens fixados à esquerda.
        Repeater {
            id: leftRepeater
            // Pelo número de itens: reordenar só troca o que cada bolha mostra,
            // sem recriar (elas nasceriam de novo, crescendo do zero).
            model: root.leftModel.length
            delegate: PinBubble {
                host: root
                entry: root.leftModel[index] || ({})
            }
            onItemAdded: Qt.callLater(root.collectLeft)
            onItemRemoved: Qt.callLater(root.collectLeft)
        }

        // Música tocando: a bolha que reage ao som. Clicar abre a Mídia.
        IslandBubble {
            id: soundBubble
            host: root
            side: 1
            slot: root.rightBubbles.indexOf("sound")
            onClicked: {
                if (root.openDocked("media"))
                    return
                root.expanded = true
                islandItem.extraTab = "Mídia"
            }
            onRightClicked: (x, y) => root.openSendMenu("media", x, y)
            AudioOrb {
                anchors.centerIn: parent
                visible: root.soundStyle === "orb"
                accent: root.soundColor
            }
            AudioWave {
                anchors.centerIn: parent
                visible: root.soundStyle === "line"
                accent: root.soundColor
            }
        }

        // Aro da ilha solta (Config > Aparência).
        RimEffect { host: root }
        // Solta, cada painel da borda aberto ganha o mesmo aro.
        Repeater {
            model: root.floating ? root.edgeItems : []
            delegate: RimEffect {
                required property var modelData
                host: root
                shape: modelData.box
                withBubbles: false
            }
        }
    }

    // Acabou de entrar pelo site: a ilha abre para mostrar.
    Connections {
        target: Account
        function onSignedIn() { if (Shell.isTargetWindow(root)) root.expanded = true }
    }

    SendMenu {
        id: sendMenu
        host: root
    }
}
