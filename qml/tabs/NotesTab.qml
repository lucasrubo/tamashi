import QtQuick
import Tamashi

// Aba Notas: pastas, lista e a nota (Markdown na pasta de notas do PC).
// Larga, as três colunas lado a lado; estreita (laterais, widget na borda),
// uma por vez com voltar. A nota abre lida (checkboxes clicáveis, imagens);
// um clique no texto edita o Markdown, que salva sozinho. O que muda por
// fora (o Claude pelo MCP, outro editor) aparece na hora.
Item {
    id: tab

    required property var tokens
    required property real layoutWidth
    property real maxHeight: 100000
    // "island", "widget" (painel na borda) ou "window" (tela cheia).
    property string mode: "island"
    // Janela: ocupa o tamanho que tiver em vez de pedir um.
    property bool fill: false
    // Nota aberta ao entrar (a janela de tela cheia e o widget recebem).
    property string startPath: ""
    signal done()
    // Botão de tela cheia: a janela própria abre nesta nota.
    signal popOut(string path)

    readonly property var text: tokens.text
    readonly property string iconFont: "Segoe Fluent Icons"
    readonly property bool narrow: (fill ? width : layoutWidth) < 600

    implicitWidth: fill ? 0 : (narrow ? layoutWidth : Math.min(layoutWidth, 880))
    implicitHeight: fill ? 0 : Math.min(maxHeight, mode === "widget" ? 380 : 470)

    // "" = Tudo; "*fixadas" = as fixadas.
    property string folder: ""
    property string current: ""
    property string query: ""
    // Estreita: qual coluna aparece.
    property string pane: "list"
    property bool editing: false
    // Ver o código: o Markdown cru fica à mostra (e editável) em vez da
    // nota renderizada, até desligar.
    property bool sourceMode: false
    readonly property bool showSource: editing || sourceMode
    property string body: ""
    property bool dirty: false
    property bool confirmDelete: false

    // Pede o teclado à ilha enquanto digita.
    readonly property bool wantsKeyboard: editing || searchInput.activeFocus || titleInput.activeFocus
                                          || folderInput.activeFocus || searchWanted || titleWanted || folderWanted
    property bool searchWanted: false
    property bool titleWanted: false
    property bool folderWanted: false
    function focusInput() {
        if (editing) editor.forceActiveFocus()
        else if (titleWanted) titleInput.forceActiveFocus()
        else if (folderWanted) folderInput.forceActiveFocus()
        else if (searchWanted) searchInput.forceActiveFocus()
    }
    readonly property bool busy: editing || confirmDelete
    function closeMenu() { confirmDelete = false }

    readonly property int rev: Notes.revision
    readonly property var folderList: { rev; return Notes.folders() }
    readonly property var notes: {
        rev
        if (query.trim() !== "")
            return Notes.search(query)
        return folder === "*fixadas" ? Notes.pinned() : Notes.list(folder)
    }
    readonly property var edit: { rev; return current !== "" ? Notes.lastEdit(current) : ({}) }
    readonly property bool pinnedNow: { rev; return current !== "" && Notes.isPinned(current) }

    Component.onCompleted: {
        if (startPath !== "") open(startPath)
        else if (mode === "widget") {
            const p = Notes.pinned()
            const r = p.length > 0 ? p : Notes.recent(1)
            if (r.length > 0) open(r[0].path)
        }
    }
    Component.onDestruction: flush()
    onRevChanged: if (!editing && current !== "") body = Notes.read(current)

    function open(path) {
        flush()
        editing = false
        confirmDelete = false
        current = path
        body = path !== "" ? Notes.read(path) : ""
        dirty = false
        if (narrow && path !== "")
            pane = "note"
    }
    function flush() {
        if (dirty && current !== "") {
            Notes.save(current, body)
            dirty = false
        }
    }
    Timer { id: autosave; interval: 700; onTriggered: tab.flush() }
    function setBody(t) {
        body = t
        dirty = true
        autosave.restart()
    }
    function newNote() {
        const path = Notes.createNote(folder === "*fixadas" ? "" : folder)
        if (path === "")
            return
        query = ""
        open(path)
        titleWanted = true
        titleInput.forceActiveFocus()
        titleInput.selectAll()
    }
    // Marca ou desmarca a checkbox da linha (na leitura).
    function toggleTask(line) {
        const lines = body.split("\n")
        const l = lines[line]
        if (l === undefined)
            return
        lines[line] = /\[ \]/.test(l) ? l.replace("[ ]", "[x]") : l.replace(/\[[xX]\]/, "[ ]")
        setBody(lines.join("\n"))
        flush()
    }
    // Linhas viram blocos para a leitura: título, checkbox, item, imagem e texto.
    function blocks(t) {
        const out = []
        const lines = t.split("\n")
        for (let i = 0; i < lines.length; ++i) {
            const l = lines[i]
            let m
            if ((m = /^\s*(#{1,6})\s+(.*)$/.exec(l))) out.push({ kind: "h", level: m[1].length, text: m[2], line: i })
            else if ((m = /^(\s*)[-*+]\s+\[([ xX])\]\s*(.*)$/.exec(l))) out.push({ kind: "task", done: m[2] !== " ", text: m[3], indent: m[1].length, line: i })
            else if ((m = /^(\s*)([-*+]|\d+\.)\s+(.*)$/.exec(l))) out.push({ kind: "li", mark: /\d/.test(m[2]) ? m[2] : "•", text: m[3], indent: m[1].length, line: i })
            else if ((m = /^\s*!\[[^\]]*\]\(([^)\s]+)\)\s*$/.exec(l))) out.push({ kind: "img", src: m[1], line: i })
            else if (/^\s*$/.test(l)) out.push({ kind: "gap", line: i })
            else out.push({ kind: "p", text: l, line: i })
        }
        return out
    }
    // Negrito, itálico, código e link do Markdown para o texto do Qt (que
    // usa a cor de link do tema; o modo Markdown dele ignora).
    function inline(md) {
        let h = String(md).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
        h = h.replace(/`([^`]+)`/g, "<font face=\"Consolas\">$1</font>")
        h = h.replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, "<a href=\"$2\">$1</a>")
        h = h.replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>").replace(/__([^_]+)__/g, "<b>$1</b>")
        h = h.replace(/(^|[^*])\*([^*]+)\*/g, "$1<i>$2</i>").replace(/(^|\W)_([^_]+)_(?=\W|$)/g, "$1<i>$2</i>")
        h = h.replace(/~~([^~]+)~~/g, "<s>$1</s>")
        return h
    }
    function when(d) {
        const t = new Date(d), now = new Date()
        const days = Math.floor((new Date(now.getFullYear(), now.getMonth(), now.getDate()) - new Date(t.getFullYear(), t.getMonth(), t.getDate())) / 86400000)
        if (days === 0) return "hoje " + Qt.formatTime(t, "HH:mm")
        if (days === 1) return "ontem"
        if (days < 7) return ["dom", "seg", "ter", "qua", "qui", "sex", "sáb"][t.getDay()]
        return Qt.formatDate(t, "d MMM")
    }
    function ago(iso) {
        const min = Math.max(0, Math.round((Date.now() - new Date(iso).getTime()) / 60000))
        return min < 2 ? "agora" : min < 60 ? "há " + min + " min" : min < 1440 ? "há " + Math.round(min / 60) + " h" : "há " + Math.round(min / 1440) + " dias"
    }

    component RoundButton: Rectangle {
        id: rb
        required property string glyph
        property string tip: ""
        property bool on: false
        property bool danger: false
        signal clicked()
        width: 28
        height: 28
        radius: 14
        color: on ? Qt.alpha(tab.text.accent, 0.2) : rbArea.containsMouse ? Qt.alpha(tab.text.primary, 0.1) : "transparent"
        Text {
            anchors.centerIn: parent
            text: rb.glyph
            font.family: tab.iconFont
            font.pixelSize: 12
            color: rb.danger ? tab.text.dangerText : rb.on || rbArea.containsMouse ? tab.text.accent : tab.text.secondary
        }
        MouseArea { id: rbArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rb.clicked() }
        IconTip { text: rb.tip; hovered: rbArea.containsMouse; tokens: tab.tokens }
    }

    // ---- Coluna 1: busca e pastas -------------------------------------
    Item {
        id: foldersPane
        visible: !tab.narrow || tab.pane === "folders"
        width: tab.narrow ? tab.width : 158
        height: tab.height

        Rectangle {
            id: searchBox
            width: parent.width
            height: 32
            radius: 16
            color: Qt.alpha(tab.text.primary, 0.05)
            border.width: 1
            border.color: searchInput.activeFocus ? Qt.alpha(tab.text.accent, 0.5) : "transparent"
            Text { x: 12; anchors.verticalCenter: parent.verticalCenter; text: ""; font.family: tab.iconFont; font.pixelSize: 11; color: tab.text.secondary }
            TextInput {
                id: searchInput
                x: 32
                width: parent.width - 44
                anchors.verticalCenter: parent.verticalCenter
                color: tab.text.primary
                font.pixelSize: 12
                clip: true
                selectByMouse: true
                onTextChanged: {
                    tab.query = text
                    if (tab.narrow && text !== "") tab.pane = "list"
                }
                Keys.onEscapePressed: { text = ""; focus = false; tab.searchWanted = false }
                Text { visible: !parent.text && !parent.activeFocus; anchors.verticalCenter: parent.verticalCenter; text: "Buscar notas"; color: tab.text.secondary; font.pixelSize: 12 }
            }
            MouseArea {
                anchors.fill: parent
                enabled: !searchInput.activeFocus
                cursorShape: Qt.IBeamCursor
                onClicked: { tab.searchWanted = true; searchInput.forceActiveFocus() }
            }
        }

        ListView {
            id: folderView
            y: searchBox.height + 8
            width: parent.width
            height: parent.height - y - 34
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: [{ path: "", name: "Tudo", depth: 0, count: (tab.folderList[0] || {}).count || 0 },
                    { path: "*fixadas", name: "Fixadas", depth: 0, count: -1 }].concat(tab.folderList.slice(1))
            delegate: Rectangle {
                required property var modelData
                readonly property bool on: tab.query === "" && tab.folder === modelData.path
                width: folderView.width
                height: 30
                radius: 10
                color: on ? Qt.alpha(tab.text.accent, 0.16) : folderArea.containsMouse ? Qt.alpha(tab.text.primary, 0.05) : "transparent"
                Text {
                    id: folderGlyph
                    x: 10 + parent.modelData.depth * 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.path === "*fixadas" ? "\uE718" : parent.modelData.path === "" ? "\uE8F1" : "\uE8B7"
                    font.family: tab.iconFont
                    font.pixelSize: 11
                    color: parent.on ? tab.text.accent : tab.text.secondary
                }
                Text {
                    x: folderGlyph.x + 20
                    width: parent.width - x - 34
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.name
                    elide: Text.ElideRight
                    color: parent.on ? tab.text.accent : tab.text.primary
                    font.pixelSize: 12
                    font.weight: parent.on ? Font.DemiBold : Font.Normal
                }
                Text {
                    visible: parent.modelData.count >= 0
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.count
                    color: tab.text.secondary
                    font.pixelSize: 11
                }
                MouseArea {
                    id: folderArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        searchInput.text = ""
                        tab.folder = parent.modelData.path
                        if (tab.narrow) tab.pane = "list"
                    }
                }
            }
        }

        // Nova pasta: dentro da pasta aberta (ou na raiz).
        Item {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 30
            Text {
                visible: !folderInput.visible
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                text: "+ Nova pasta"
                color: newFolderArea.containsMouse ? tab.text.accent : tab.text.secondary
                font.pixelSize: 12
                MouseArea {
                    id: newFolderArea
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { tab.folderWanted = true; folderInput.visible = true; folderInput.forceActiveFocus() }
                }
            }
            Rectangle {
                visible: folderInput.visible
                anchors.fill: parent
                radius: 10
                color: Qt.alpha(tab.text.primary, 0.05)
                border.width: 1
                border.color: Qt.alpha(tab.text.accent, 0.5)
            }
            TextInput {
                id: folderInput
                visible: false
                x: 10
                width: parent.width - 20
                anchors.verticalCenter: parent.verticalCenter
                color: tab.text.primary
                font.pixelSize: 12
                clip: true
                function finish() { visible = false; text = ""; focus = false; tab.folderWanted = false }
                onAccepted: {
                    const base = tab.folder === "" || tab.folder === "*fixadas" ? "" : tab.folder + "/"
                    if (text.trim() !== "" && Notes.createFolder(base + text.trim()))
                        tab.folder = base + text.trim()
                    finish()
                }
                Keys.onEscapePressed: finish()
                onActiveFocusChanged: if (!activeFocus && visible && text === "") finish()
            }
        }
    }

    // ---- Coluna 2: notas da pasta -------------------------------------
    Item {
        id: listPane
        visible: !tab.narrow || tab.pane === "list"
        x: tab.narrow ? 0 : foldersPane.width + 14
        width: tab.narrow ? tab.width : 218
        height: tab.height

        Item {
            id: listHeader
            width: parent.width
            height: 32
            RoundButton {
                id: backToFolders
                visible: tab.narrow
                anchors.verticalCenter: parent.verticalCenter
                glyph: ""
                tip: "Pastas"
                onClicked: tab.pane = "folders"
            }
            Text {
                x: backToFolders.visible ? 34 : 0
                width: parent.width - x - 34
                anchors.verticalCenter: parent.verticalCenter
                text: tab.query !== "" ? "Busca" : tab.folder === "" ? "Tudo" : tab.folder === "*fixadas" ? "Fixadas" : tab.folder.split("/").pop()
                elide: Text.ElideRight
                color: tab.text.primary
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 30
                height: 30
                radius: 15
                color: Qt.alpha(tab.text.accent, newArea.containsMouse ? 0.3 : 0.2)
                Text { anchors.centerIn: parent; text: "+"; color: tab.text.accent; font.pixelSize: 16 }
                MouseArea { id: newArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tab.newNote() }
                IconTip { text: "Nova nota"; hovered: newArea.containsMouse; tokens: tab.tokens }
            }
        }

        ListView {
            id: noteView
            y: listHeader.height + 8
            width: parent.width
            height: parent.height - y
            clip: true
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            model: tab.notes
            delegate: Rectangle {
                required property var modelData
                readonly property bool on: tab.current === modelData.path
                width: noteView.width
                height: 56
                radius: 12
                color: on ? Qt.alpha(tab.text.primary, 0.08) : noteArea.containsMouse ? Qt.alpha(tab.text.primary, 0.04) : "transparent"
                border.width: on ? 1 : 0
                border.color: Qt.alpha(tab.text.accent, 0.45)
                Column {
                    x: 10
                    y: 8
                    width: parent.width - 20
                    spacing: 3
                    Item {
                        width: parent.width
                        height: noteTitle.implicitHeight
                        Text {
                            id: noteTitle
                            width: parent.width - noteWhen.implicitWidth - (claudeMark.visible ? 16 : 0) - 8
                            text: modelData.title
                            elide: Text.ElideRight
                            color: tab.text.primary
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        Text {
                            id: claudeMark
                            visible: modelData.claude === true
                            anchors.right: noteWhen.left
                            anchors.rightMargin: 6
                            text: "✻"
                            color: "#d97757"
                            font.pixelSize: 11
                        }
                        Text {
                            id: noteWhen
                            anchors.right: parent.right
                            text: tab.when(modelData.modified)
                            color: tab.text.secondary
                            font.pixelSize: 10
                        }
                    }
                    Text {
                        width: parent.width
                        text: modelData.preview || (tab.query === "" && modelData.path.indexOf("/") > 0 ? modelData.path.split("/").slice(0, -1).join(" / ") : "Vazia")
                        elide: Text.ElideRight
                        color: tab.text.secondary
                        font.pixelSize: 11
                    }
                }
                MouseArea {
                    id: noteArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tab.open(parent.modelData.path)
                }
            }
            Text {
                visible: noteView.count === 0
                width: parent.width
                y: 20
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: tab.query !== "" ? "Nada encontrado" : tab.folder === "*fixadas" ? "Nenhuma nota fixada" : "Nenhuma nota aqui ainda.\nClique em + para criar."
                color: tab.text.secondary
                font.pixelSize: 12
            }
        }
    }

    // ---- Coluna 3: a nota --------------------------------------------
    Rectangle {
        id: notePane
        visible: !tab.narrow || tab.pane === "note"
        x: tab.narrow ? 0 : listPane.x + listPane.width + 14
        width: tab.width - x
        height: tab.height
        radius: 16
        color: Qt.alpha(tab.text.primary, 0.04)

        Text {
            visible: tab.current === ""
            anchors.centerIn: parent
            text: "Escolha uma nota ou crie uma nova"
            color: tab.text.secondary
            font.pixelSize: 12
        }

        Item {
            visible: tab.current !== ""
            anchors.fill: parent
            anchors.margins: 16

            // Caminho e ações.
            Item {
                id: noteBar
                width: parent.width
                height: 28
                RoundButton {
                    id: backToList
                    visible: tab.narrow
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: ""
                    tip: "Voltar"
                    onClicked: { tab.flush(); tab.editing = false; tab.pane = "list" }
                }
                Text {
                    x: backToList.visible ? 34 : 0
                    width: parent.width - x - actions.width - 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: tab.current.replace(/\.md$/i, "").split("/").join(" / ")
                    elide: Text.ElideMiddle
                    color: tab.text.secondary
                    font.pixelSize: 11
                }
                Row {
                    id: actions
                    anchors.right: parent.right
                    spacing: 2
                    // Ver o código do Markdown (liga e desliga).
                    RoundButton {
                        glyph: "\uE943"
                        tip: tab.sourceMode ? "Ver a nota" : "Ver o código (Markdown)"
                        on: tab.sourceMode
                        onClicked: {
                            tab.flush()
                            tab.sourceMode = !tab.sourceMode
                            if (!tab.sourceMode)
                                tab.editing = false
                        }
                    }
                    RoundButton {
                        glyph: ""
                        tip: tab.pinnedNow ? "Desafixar" : "Fixar"
                        on: tab.pinnedNow
                        onClicked: Notes.setPinned(tab.current, !tab.pinnedNow)
                    }
                    RoundButton {
                        visible: tab.mode !== "window"
                        glyph: ""
                        tip: "Tela cheia"
                        onClicked: { tab.flush(); tab.popOut(tab.current) }
                    }
                    RoundButton {
                        glyph: ""
                        tip: tab.confirmDelete ? "Clique de novo para apagar" : "Apagar (vai para a lixeira)"
                        danger: tab.confirmDelete
                        onClicked: {
                            if (!tab.confirmDelete) {
                                tab.confirmDelete = true
                                disarm.restart()
                                return
                            }
                            tab.confirmDelete = false
                            const gone = tab.current
                            tab.dirty = false
                            tab.open("")
                            Notes.remove(gone)
                            if (tab.narrow) tab.pane = "list"
                        }
                        Timer { id: disarm; interval: 3000; onTriggered: tab.confirmDelete = false }
                    }
                }
            }

            // Título: renomeia o arquivo.
            TextInput {
                id: titleInput
                y: noteBar.height + 6
                width: parent.width
                text: tab.current.split("/").pop().replace(/\.md$/i, "")
                color: tab.text.primary
                font.pixelSize: 20
                font.weight: Font.DemiBold
                clip: true
                selectByMouse: true
                function finish() {
                    focus = false
                    tab.titleWanted = false
                    const name = text.trim()
                    const now = tab.current.split("/").pop().replace(/\.md$/i, "")
                    if (name !== "" && name !== now) {
                        tab.flush()
                        const moved = Notes.rename(tab.current, name)
                        if (moved !== "") tab.current = moved
                        else text = now
                    } else {
                        text = now
                    }
                }
                onAccepted: { finish(); tab.editing = true; editor.forceActiveFocus() }
                onActiveFocusChanged: if (!activeFocus && tab.titleWanted) finish()
                Keys.onEscapePressed: { text = tab.current.split("/").pop().replace(/\.md$/i, ""); focus = false; tab.titleWanted = false }
                MouseArea {
                    anchors.fill: parent
                    enabled: !titleInput.activeFocus
                    cursorShape: Qt.IBeamCursor
                    onClicked: { tab.titleWanted = true; titleInput.forceActiveFocus() }
                }
            }

            // Corpo: lida (blocos) ou editando (Markdown).
            Flickable {
                id: bodyFlick
                y: titleInput.y + titleInput.height + 10
                width: parent.width
                height: parent.height - y - (editFooter.visible ? editFooter.height + 8 : 0)
                clip: true
                contentHeight: tab.showSource ? editor.contentHeight + 20 : readView.height + 20
                boundsBehavior: Flickable.StopAtBounds

                // Leitura: um clique fora das checkboxes começa a editar.
                MouseArea {
                    visible: !tab.showSource
                    width: bodyFlick.width
                    height: Math.max(bodyFlick.height, readView.height + 20)
                    cursorShape: Qt.IBeamCursor
                    onClicked: { tab.editing = true; editor.cursorPosition = editor.length; editor.forceActiveFocus() }
                }
                Column {
                    id: readView
                    visible: !tab.showSource
                    width: bodyFlick.width
                    spacing: 4
                    Text {
                        visible: tab.body.trim() === ""
                        text: "Clique para escrever. Dica: \"- [ ] tarefa\" vira checkbox e Ctrl+V cola imagens."
                        color: tab.text.secondary
                        font.pixelSize: 12
                    }
                    Repeater {
                        model: tab.showSource ? [] : tab.blocks(tab.body)
                        delegate: Item {
                            id: blockItem
                            required property var modelData
                            width: readView.width
                            height: modelData.kind === "gap" ? 6
                                  : modelData.kind === "img" ? (img.status === Image.Ready ? img.height : 24)
                                  : Math.max(18, blockText.implicitHeight)
                            readonly property real indentPx: (modelData.indent || 0) * 7
                            // Checkbox da linha.
                            Rectangle {
                                visible: blockItem.modelData.kind === "task"
                                x: blockItem.indentPx
                                y: 2
                                width: 15
                                height: 15
                                radius: 4
                                color: blockItem.modelData.done ? tab.text.accent : "transparent"
                                border.width: 1.5
                                border.color: blockItem.modelData.done ? tab.text.accent : Qt.alpha(tab.text.primary, 0.4)
                                Text {
                                    anchors.centerIn: parent
                                    visible: blockItem.modelData.done === true
                                    text: ""
                                    font.family: tab.iconFont
                                    font.pixelSize: 9
                                    color: tab.text.onAccent
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: tab.toggleTask(blockItem.modelData.line)
                                }
                            }
                            Text {
                                visible: blockItem.modelData.kind === "li"
                                x: blockItem.indentPx + 3
                                text: blockItem.modelData.mark || ""
                                color: tab.text.accent
                                font.pixelSize: 13
                            }
                            Text {
                                id: blockText
                                visible: blockItem.modelData.kind !== "img" && blockItem.modelData.kind !== "gap"
                                x: blockItem.modelData.kind === "task" ? blockItem.indentPx + 23
                                 : blockItem.modelData.kind === "li" ? blockItem.indentPx + 18 : 0
                                width: parent.width - x
                                text: tab.inline(blockItem.modelData.text || "")
                                textFormat: Text.StyledText
                                wrapMode: Text.WordWrap
                                color: blockItem.modelData.kind === "task" && blockItem.modelData.done ? tab.text.secondary : tab.text.primary
                                font.strikeout: blockItem.modelData.kind === "task" && blockItem.modelData.done === true
                                font.pixelSize: blockItem.modelData.kind === "h" ? [0, 18, 16, 14, 13, 13, 13][blockItem.modelData.level] : 13
                                font.weight: blockItem.modelData.kind === "h" ? Font.DemiBold : Font.Normal
                                linkColor: tab.text.accent
                                lineHeight: 1.2
                                onLinkActivated: link => Qt.openUrlExternally(link)
                            }
                            Image {
                                id: img
                                visible: blockItem.modelData.kind === "img"
                                source: visible ? (/^[a-z]+:/i.test(blockItem.modelData.src) ? blockItem.modelData.src
                                                   : Notes.folderUrl(tab.current) + blockItem.modelData.src) : ""
                                width: Math.min(parent.width, sourceSize.width > 0 ? sourceSize.width : parent.width)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                                mipmap: true
                            }
                        }
                    }
                }
                TextEdit {
                    id: editor
                    visible: tab.showSource
                    width: bodyFlick.width
                    text: tab.body
                    wrapMode: TextEdit.Wrap
                    color: tab.text.primary
                    selectionColor: Qt.alpha(tab.text.accent, 0.4)
                    font.pixelSize: 13
                    selectByMouse: true
                    textFormat: TextEdit.PlainText
                    onTextChanged: if (tab.showSource && text !== tab.body) tab.setBody(text)
                    onCursorRectangleChanged: {
                        if (cursorRectangle.y + cursorRectangle.height > bodyFlick.contentY + bodyFlick.height)
                            bodyFlick.contentY = cursorRectangle.y + cursorRectangle.height - bodyFlick.height
                        else if (cursorRectangle.y < bodyFlick.contentY)
                            bodyFlick.contentY = cursorRectangle.y
                    }
                    // Ctrl+V com imagem: grava em anexos/ e põe o link.
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_V && (event.modifiers & Qt.ControlModifier)) {
                            const md = Notes.pasteImage(tab.current)
                            if (md !== "") {
                                insert(cursorPosition, (cursorPosition > 0 && getText(cursorPosition - 1, cursorPosition) !== "\n" ? "\n" : "") + md + "\n")
                                event.accepted = true
                            }
                        }
                    }
                    Keys.onEscapePressed: { tab.flush(); tab.editing = false; focus = false }
                    // No modo código, clicar no texto já é editar (pede o teclado).
                    onActiveFocusChanged: {
                        if (activeFocus)
                            tab.editing = true
                        else if (tab.editing && !titleInput.activeFocus) {
                            tab.flush()
                            tab.editing = false
                        }
                    }
                    font.family: tab.sourceMode ? "Consolas" : ""
                }
            }

            // Quem mudou por último, se foi o Claude.
            Row {
                id: editFooter
                visible: tab.edit.by === "claude"
                anchors.bottom: parent.bottom
                width: parent.width
                height: 18
                spacing: 6
                Text { text: "✻"; color: "#d97757"; font.pixelSize: 11 }
                Text {
                    width: parent.width - 20
                    text: "Atualizada pelo Claude " + (tab.edit.at ? tab.ago(tab.edit.at) : "") + (tab.edit.why ? " · \"" + tab.edit.why + "\"" : "")
                    elide: Text.ElideRight
                    color: tab.text.secondary
                    font.pixelSize: 11
                }
            }
        }
    }
}
