import QtQuick
import Tamashi

// Card do Claude dentro da ilha (um estado dela, não janela): permissão,
// pergunta ou pronto. Quem cresce e encolhe é a ilha; aqui só o conteúdo.
// Todo clique chama o ClaudeSessions fora do handler (Qt.callLater): a
// resposta troca o pending na hora e recriaria o delegate que está clicando.
FocusScope {
    id: card

    required property var pending
    required property var tokens
    property var cfg: ({})
    property color tint: "#d97757"
    property string glyph: "asterisk"
    property bool active: true
    // Respondeu, soltou ou abriu o chat: a janela não mostra "Pendente no app".
    signal dismissed()

    readonly property var text: tokens.text
    readonly property string kind: pending.kind || ""
    readonly property var questions: pending.questions || []
    readonly property var question: questions[qi] || ({})
    readonly property var options: question.options || []
    readonly property bool multi: question.multiSelect === true

    // Digitando no campo: a ilha pede o teclado (Island.interactive).
    property bool typing: false
    readonly property bool wantsKeyboard: typing
    function focusInput() {
        if (field.visible)
            input.forceActiveFocus()
    }

    // Pergunta atual, respostas das anteriores e as opções marcadas (multiSelect).
    property int qi: 0
    property var answers: []
    property var picked: []
    property real forId: 0
    onPendingChanged: {
        if ((pending.id || 0) === forId)
            return
        forId = pending.id || 0
        qi = 0
        answers = []
        picked = []
        input.text = ""
        typing = false
    }

    function act(fn) {
        const id = pending.id
        if (!id)
            return
        card.dismissed()
        typing = false
        Qt.callLater(() => fn(id))
    }
    function permission(choice) {
        act(id => ClaudeSessions.answerPermission(id, choice))
    }
    function release() {
        const id = pending.id
        if (!id)
            return
        typing = false
        // Solto: o Claude mostra o diálogo dele (a janela avisa "Pendente no app").
        Qt.callLater(() => ClaudeSessions.release(id))
    }
    function openChat() {
        const sid = pending.sessionId
        // O foco fica com a janela da sessão, sem voltar para a de antes.
        Shell.handOffForeground()
        act(() => ClaudeSessions.openChat(sid))
    }
    // Resposta da pergunta atual; a última manda todas.
    function answer(value) {
        if (value === "")
            return
        const next = answers.slice()
        next[qi] = value
        answers = next
        picked = []
        input.text = ""
        if (qi < questions.length - 1) {
            Qt.callLater(() => { card.qi = card.qi + 1 })
            return
        }
        act(id => ClaudeSessions.answerQuestion(id, next))
    }
    function togglePick(label) {
        const i = picked.indexOf(label)
        picked = i >= 0 ? picked.filter(l => l !== label) : picked.concat([label])
    }
    // Enviar (botão ou Enter): o texto do campo; na de várias, junto das marcadas.
    function submit() {
        const t = input.text.trim()
        if (kind === "done") {
            if (t !== "")
                act(id => ClaudeSessions.sendMessage(id, t))
            return
        }
        if (kind === "question")
            answer(picked.concat(t !== "" ? [t] : []).join(", "))
    }

    // Tempo que falta: do aparecer (shownAt) até shownAt + holdSec.
    QtObject { id: tick; property real now: Date.now() }
    Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: card.visible && card.active && (card.pending.id || 0) > 0
        onTriggered: tick.now = Date.now()
    }
    readonly property real leftMs: Math.min((pending.holdSec || 0) * 1000,
                                            (pending.shownAt > 0 ? pending.shownAt : tick.now) + (pending.holdSec || 0) * 1000 - tick.now)
    function clock(ms) {
        const s = Math.max(0, Math.ceil(ms / 1000))
        return Math.floor(s / 60) + ":" + (s % 60 < 10 ? "0" : "") + s % 60
    }

    readonly property string title: {
        if (kind === "done")
            return "Pronto"
        if (kind === "question")
            return "Claude pergunta"
        const t = pending.tool || ""
        if (t === "Bash" || t === "PowerShell")
            return "Claude quer executar"
        if (["Edit", "Write", "MultiEdit", "NotebookEdit"].indexOf(t) >= 0)
            return "Claude quer editar"
        if (t === "Read")
            return "Claude quer ler"
        if (t === "WebFetch" || t === "WebSearch")
            return "Claude quer acessar"
        return t !== "" ? "Claude quer usar " + t : "Claude pede permissão"
    }
    // Linha de contexto (Config > Claude): o último pedido, o motivo, ou os dois.
    readonly property string contextMode: ["prompt", "reason", "both"].indexOf(cfg.context) >= 0 ? cfg.context : "both"
    readonly property string promptLine: {
        const p = ((pending.context || {}).prompt || "").replace(/\s+/g, " ").trim()
        return kind !== "done" && contextMode !== "reason" && p !== "" ? "Pra “" + p + "”" : ""
    }
    readonly property string reasonLine: kind === "permission" && contextMode !== "prompt"
                                         ? ((pending.context || {}).reason || "").replace(/\s+/g, " ").trim() : ""

    implicitHeight: body.implicitHeight

    // Teclado só com o foco que a pessoa deu clicando no card (nunca tomado por ele): Enter = Permitir, Esc = soltar.
    Keys.onEscapePressed: card.release()
    Keys.onReturnPressed: if (card.kind === "permission") card.permission("allow")
    Keys.onEnterPressed: if (card.kind === "permission") card.permission("allow")

    Column {
        id: body
        width: parent.width
        spacing: 0

        // Cabeçalho: glifo, título, projeto em cinza e o tempo à direita.
        Item {
            width: parent.width
            height: 22
            Row {
                id: headRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                width: parent.width - countText.implicitWidth - 12
                ClaudeGlyph {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 14
                    status: card.kind === "done" ? "done" : "idle"
                    tint: card.tint
                    glyph: card.glyph
                    active: card.active && card.visible
                }
                Text {
                    id: titleText
                    anchors.verticalCenter: parent.verticalCenter
                    text: card.title
                    color: card.text.primary
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: card.pending.project || ""
                    color: card.text.secondary
                    font.pixelSize: 12
                    // Estreito (laterais): só o projeto encurta; título, "k de N" e "+N" ficam inteiros.
                    width: Math.max(0, Math.min(implicitWidth, headRow.width - 14 - titleText.implicitWidth
                                                - extraText.implicitWidth - 3 * headRow.spacing))
                    elide: Text.ElideRight
                }
                Text {
                    id: extraText
                    anchors.verticalCenter: parent.verticalCenter
                    text: [card.kind === "question" && card.questions.length > 1 ? (card.qi + 1) + " de " + card.questions.length : "",
                           (card.pending.queued || 0) > 0 ? "+" + card.pending.queued : ""].filter(t => t !== "").map(t => "·  " + t).join("  ")
                    visible: text !== ""
                    color: card.text.secondary
                    font.pixelSize: 12
                }
            }
            Text {
                id: countText
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "aguardando " + card.clock(card.leftMs)
                color: card.kind === "done" ? card.text.secondary : card.tint
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        // Contexto: o pedido e/ou o motivo; na pergunta, a própria pergunta;
        // no pronto, o resumo da última resposta.
        Item { width: 1; height: ctxCol.height > 0 ? 6 : 0 }
        Column {
            id: ctxCol
            width: parent.width
            spacing: 2
            Text {
                width: parent.width
                visible: text !== ""
                text: card.promptLine
                color: card.text.secondary
                font.pixelSize: 12
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: text !== ""
                text: card.reasonLine
                color: card.text.secondary
                font.pixelSize: 12
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: card.kind === "question" && text !== ""
                text: card.question.question || ""
                color: card.text.primary
                font.pixelSize: 13
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: card.kind === "done" && text !== ""
                text: (card.pending.summary || "").replace(/\s+/g, " ").trim()
                color: card.text.secondary
                font.pixelSize: 12
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                lineHeight: 1.1
            }
        }

        // Permissão: o comando (ou o arquivo) num bloco monoespaçado.
        Item { width: 1; height: code.visible ? 10 : 0 }
        Rectangle {
            id: code
            visible: card.kind === "permission"
            width: parent.width
            height: visible ? codeText.implicitHeight + 20 : 0
            radius: 10
            color: Qt.alpha(card.text.primary, 0.06)
            Text {
                id: codeText
                x: 12
                y: 10
                width: parent.width - 24
                text: card.pending.command || card.pending.file || card.pending.tool || ""
                color: card.text.primary
                font.family: "Consolas"
                font.pixelSize: 13
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 6
                elide: Text.ElideRight
            }
        }

        // Pergunta: uma opção por linha, com número e descrição.
        Repeater {
            model: card.kind === "question" ? card.options : []
            delegate: Item {
                id: opt
                required property var modelData
                required property int index
                readonly property bool on: card.picked.indexOf(modelData.label) >= 0
                width: body.width
                height: optBox.height + 6
                Rectangle {
                    id: optBox
                    y: 6
                    width: parent.width
                    height: Math.max(36, optCol.implicitHeight + 18)
                    radius: 10
                    color: opt.on ? Qt.alpha(card.tint, 0.16)
                         : optArea.containsMouse ? Qt.alpha(card.text.primary, 0.1) : Qt.alpha(card.text.primary, 0.06)
                    border.width: opt.on ? 1 : 0
                    border.color: Qt.alpha(card.tint, 0.6)
                    Text {
                        id: optKey
                        x: 12
                        y: 9
                        text: card.multi ? (opt.on ? "" : "") : String(opt.index + 1)
                        font.family: card.multi ? "Segoe Fluent Icons" : "Consolas"
                        font.pixelSize: card.multi ? 12 : 13
                        color: opt.on ? card.tint : card.text.secondary
                    }
                    Column {
                        id: optCol
                        x: 34
                        y: 9
                        width: parent.width - 46
                        Text {
                            width: parent.width
                            text: opt.modelData.label || ""
                            color: card.text.primary
                            font.pixelSize: 13
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            text: opt.modelData.description || ""
                            color: card.text.secondary
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                    }
                    MouseArea {
                        id: optArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const label = opt.modelData.label || ""
                            if (card.multi)
                                card.togglePick(label)
                            else
                                card.answer(label)
                        }
                    }
                }
            }
        }

        // Pergunta e pronto: campo de texto + Enviar.
        Item { width: 1; height: field.visible ? 10 : 0 }
        Row {
            id: field
            visible: card.kind === "question" || card.kind === "done"
            width: parent.width
            height: visible ? 36 : 0
            spacing: 8
            Rectangle {
                width: parent.width - sendButton.width - parent.spacing
                height: 36
                radius: 18
                color: Qt.alpha(card.text.primary, 0.06)
                border.width: 1
                border.color: input.activeFocus ? Qt.alpha(card.tint, 0.5) : Qt.alpha(card.text.primary, 0.06)
                TextInput {
                    id: input
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: card.text.primary
                    selectionColor: Qt.alpha(card.tint, 0.4)
                    font.pixelSize: 13
                    clip: true
                    selectByMouse: true
                    Keys.onReturnPressed: card.submit()
                    Keys.onEnterPressed: card.submit()
                    Keys.onEscapePressed: card.release()
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: input.x
                    visible: input.text.length === 0
                    text: card.kind === "done" ? "Responder ao Claude…" : "Outra resposta…"
                    color: card.text.secondary
                    font.pixelSize: 13
                }
                // Até o clique a janela não aceita foco: o clique pede o
                // teclado à ilha e o campo fica com ele.
                MouseArea {
                    anchors.fill: parent
                    enabled: !card.typing
                    cursorShape: Qt.IBeamCursor
                    onClicked: {
                        card.typing = true
                        input.forceActiveFocus()
                    }
                }
            }
            PillButton {
                id: sendButton
                width: 84
                primary: true
                label: card.kind === "question" && card.qi < card.questions.length - 1 && input.text.trim() === "" ? "Próxima" : "Enviar"
                onClicked: card.submit()
            }
        }
        // Várias marcadas: sem texto, o Enviar manda as marcadas.
        Text {
            visible: card.kind === "question" && card.multi
            width: parent.width
            topPadding: 6
            text: "Marque uma ou mais"
            color: card.text.secondary
            font.pixelSize: 11
        }

        // Permissão: Permitir (claro) / Sempre permitir / Negar.
        Item { width: 1; height: buttons.visible ? 12 : 0 }
        Row {
            id: buttons
            visible: card.kind === "permission"
            readonly property bool always: card.cfg.showAlways !== false
            width: parent.width
            height: visible ? 36 : 0
            spacing: 8
            readonly property real each: (width - spacing * (always ? 2 : 1)) / (always ? 3 : 2)
            PillButton {
                width: buttons.each
                primary: true
                label: "Permitir"
                onClicked: card.permission("allow")
            }
            PillButton {
                visible: buttons.always
                width: buttons.each
                label: "Sempre permitir"
                onClicked: card.permission("always")
            }
            PillButton {
                width: buttons.each
                label: "Negar"
                onClicked: card.permission("deny")
            }
        }

        // Pronto: abrir a conversa no app.
        Item {
            visible: card.kind === "done" && card.cfg.showOpenChat !== false
            width: parent.width
            height: visible ? 26 : 0
            Text {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                text: "Abrir chat ↗"
                color: chatArea.containsMouse ? card.text.primary : card.text.secondary
                font.pixelSize: 12
                MouseArea {
                    id: chatArea
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.openChat()
                }
            }
        }
    }

    component PillButton: Rectangle {
        id: pb
        property string label: ""
        property bool primary: false
        signal clicked()
        height: 36
        radius: height / 2
        color: primary ? (pbArea.containsMouse ? Qt.alpha(card.text.primary, 0.85) : card.text.primary)
             : pbArea.containsMouse ? Qt.alpha(card.text.primary, 0.14) : Qt.alpha(card.text.primary, 0.08)
        Text {
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 12)
            elide: Text.ElideRight
            text: pb.label
            color: pb.primary ? card.tokens.frame.color : card.text.primary
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
        MouseArea {
            id: pbArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pb.clicked()
        }
    }
}
