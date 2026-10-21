import QtQuick
import Tamashi

// Aba Notas: pastas, lista e a nota (Markdown na pasta de notas do PC).
// Larga, as três colunas lado a lado; estreita (laterais, widget na borda),
// uma por vez com voltar. A nota abre lida (checkboxes clicáveis, imagens);
// um clique no texto edita o Markdown, que salva sozinho. O que muda por
// fora (uma IA pelo MCP, outro editor) aparece na hora.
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
    implicitHeight: fill ? 0 : Math.min(maxHeight, 470)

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
    readonly property bool wantsKeyboard: editing || searchInput.activeFocus || narrowSearch.activeFocus || titleInput.activeFocus
                                          || folderInput.activeFocus || searchWanted || titleWanted || folderWanted
    property bool searchWanted: false
    property bool titleWanted: false
    property bool folderWanted: false
    function focusInput() {
        if (editing) editor.forceActiveFocus()
        else if (titleWanted) titleInput.forceActiveFocus()
        else if (folderWanted) folderInput.forceActiveFocus()
        else if (searchWanted) (narrow ? narrowSearch : searchInput).forceActiveFocus()
    }
    // Ocupada, a ilha (ou o painel da borda) não fecha quando o mouse sai:
    // editando, confirmando, ou com a busca aberta (digitando ou com termo).
    readonly property bool busy: editing || confirmDelete || query !== ""
                                 || searchInput.activeFocus || narrowSearch.activeFocus
    function closeMenu() { confirmDelete = false }

    // Árvore de pastas: as recolhidas escondem as de dentro.
    property var collapsed: ({})
    function hasChildren(path) {
        return path !== "" && path !== "*fixadas" && folderList.some(f => f.path.indexOf(path + "/") === 0)
    }
    function hiddenByCollapse(path) {
        const parts = path.split("/")
        for (let i = 1; i < parts.length; ++i)
            if (collapsed[parts.slice(0, i).join("/")]) return true
        return false
    }
    function toggleCollapsed(path) {
        const c = Object.assign({}, collapsed)
        if (c[path]) delete c[path]
        else c[path] = true
        collapsed = c
    }
    // Pasta onde a "Nova pasta" vai nascer ("" = raiz).
    property string newFolderParent: ""
    function startNewFolder(parentPath) {
        newFolderParent = parentPath
        if (parentPath !== "" && collapsed[parentPath])
            toggleCollapsed(parentPath)
        folderWanted = true
        folderInput.visible = true
        folderInput.forceActiveFocus()
    }
    // Arrastar uma nota ou pasta para cima de uma pasta: vai para dentro.
    property string dragPath: ""
    property bool dragging: false
    function dropInto(target) {
        const from = dragPath
        if (from === "" || target === "*fixadas" && from.indexOf(".md") < 0)
            return
        if (target === "*fixadas") {
            Notes.setPinned(from, true)
            return
        }
        const name = from.split("/").pop()
        const to = (target === "" ? "" : target + "/") + name
        if (to === from || (target + "/").indexOf(from + "/") === 0)
            return
        if (current === from || current.indexOf(from + "/") === 0)
            flush()
        const moved = Notes.move(from, to)
        if (moved === "")
            return
        if (current === from) current = moved
        else if (current.indexOf(from + "/") === 0) current = moved + current.slice(from.length)
        if (folder === from) folder = moved
        else if (folder.indexOf(from + "/") === 0) folder = moved + folder.slice(from.length)
    }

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

    // Widget e ilha estreita começam na lista (com a busca); a janela de
    // tela cheia já abre na nota.
    Component.onCompleted: if (startPath !== "") open(startPath)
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
        const lines = body.split(/\r?\n/)
        const l = lines[line]
        if (l === undefined)
            return
        lines[line] = /\[ \]/.test(l) ? l.replace("[ ]", "[x]") : l.replace(/\[[xX]\]/, "[ ]")
        setBody(lines.join("\n"))
        flush()
    }
    // Linhas viram blocos para a leitura: título, checkbox, item, imagem,
    // tabela, código, citação, linha e texto. Aceita CRLF (arquivo do Windows).
    function blocks(t) {
        const out = []
        const lines = t.split(/\r?\n/)
        const cells = l => l.trim().replace(/^\|/, "").replace(/\|$/, "").split("|").map(c => c.trim())
        for (let i = 0; i < lines.length; ++i) {
            const l = lines[i]
            let m
            if (/^\s*```/.test(l)) {
                const start = i
                const code = []
                while (++i < lines.length && !/^\s*```/.test(lines[i]))
                    code.push(lines[i])
                out.push({ kind: "code", text: code.join("\n"), line: start })
            } else if (/^\s*\|/.test(l)) {
                const start = i
                const rows = []
                let header = false
                for (; i < lines.length && /^\s*\|/.test(lines[i]); ++i) {
                    if (/^\s*\|?\s*:?-{2,}/.test(lines[i])) { header = rows.length === 1; continue }
                    rows.push(cells(lines[i]))
                }
                --i
                out.push({ kind: "table", rows: rows, header: header, cols: Math.max(1, ...rows.map(r => r.length)), line: start })
            }
            else if ((m = /^\s*(#{1,6})\s+(.*)$/.exec(l))) out.push({ kind: "h", level: m[1].length, text: m[2], line: i })
            else if (/^\s*([-*_])(\s*\1){2,}\s*$/.test(l)) out.push({ kind: "hr", line: i })
            else if ((m = /^(\s*)[-*+]\s+\[([ xX])\]\s*(.*)$/.exec(l))) out.push({ kind: "task", done: m[2] !== " ", text: m[3], indent: m[1].length, line: i })
            else if ((m = /^(\s*)([-*+]|\d+\.)\s+(.*)$/.exec(l))) out.push({ kind: "li", mark: /\d/.test(m[2]) ? m[2] : "•", text: m[3], indent: m[1].length, line: i })
            else if ((m = /^\s*!\[[^\]]*\]\(([^)\s]+)\)\s*$/.exec(l))) out.push({ kind: "img", src: m[1], line: i })
            else if ((m = /^\s*>\s?(.*)$/.exec(l))) out.push({ kind: "quote", text: m[1], line: i })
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
        if (days === 0) return qsTr("hoje %1").arg(Qt.formatTime(t, "HH:mm"))
        if (days === 1) return qsTr("ontem")
        if (days < 7) return [qsTr("dom"), qsTr("seg"), qsTr("ter"), qsTr("qua"), qsTr("qui"), qsTr("sex"), qsTr("sáb")][t.getDay()]
        return Qt.formatDate(t, "d MMM")
    }
    function ago(iso) {
        const min = Math.max(0, Math.round((Date.now() - new Date(iso).getTime()) / 60000))
        return min < 2 ? qsTr("agora") : min < 60 ? qsTr("há %1 min").arg(min) : min < 1440 ? qsTr("há %1 h").arg(Math.round(min / 60)) : qsTr("há %1 dias").arg(Math.round(min / 1440))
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
                Text { visible: !parent.text && !parent.activeFocus; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Buscar notas"); color: tab.text.secondary; font.pixelSize: 12 }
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
            model: [{ path: "", name: qsTr("Tudo"), depth: 0, count: (tab.folderList[0] || {}).count || 0 },
                    { path: "*fixadas", name: qsTr("Fixadas"), depth: 0, count: -1 }]
                   .concat(tab.folderList.slice(1).filter(f => !tab.hiddenByCollapse(f.path)))
            delegate: Rectangle {
                id: folderRow
                required property var modelData
                readonly property bool on: tab.query === "" && tab.folder === modelData.path
                readonly property bool real: modelData.path !== "" && modelData.path !== "*fixadas"
                readonly property bool parentOf: tab.hasChildren(modelData.path)
                readonly property bool dropHere: drop.containsDrag && tab.dragPath !== modelData.path
                width: folderView.width
                height: 30
                radius: 10
                color: dropHere ? Qt.alpha(tab.text.accent, 0.3)
                     : on ? Qt.alpha(tab.text.accent, 0.16) : folderArea.containsMouse ? Qt.alpha(tab.text.primary, 0.05) : "transparent"
                border.width: dropHere ? 1 : 0
                border.color: tab.text.accent
                // Recolher e expandir as subpastas.
                Text {
                    id: chevron
                    visible: folderRow.parentOf
                    x: 2 + folderRow.modelData.depth * 12
                    width: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: tab.collapsed[folderRow.modelData.path] ? "\uE76C" : "\uE70D"
                    font.family: tab.iconFont
                    font.pixelSize: 8
                    color: tab.text.secondary
                    z: 2
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tab.toggleCollapsed(folderRow.modelData.path)
                    }
                }
                Text {
                    id: folderGlyph
                    x: 14 + parent.modelData.depth * 12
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
                    visible: parent.modelData.count >= 0 && !(folderArea.containsMouse && folderRow.modelData.path !== "*fixadas")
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
                    // Pastas de verdade também se arrastam para dentro de outra.
                    drag.target: folderRow.real ? ghost : null
                    drag.threshold: 8
                    // A lista não rola junto enquanto arrasta.
                    preventStealing: drag.active
                    onPressed: mouse => tab.placeGhost(folderArea, mouse, folderRow.modelData.path)
                    drag.onActiveChanged: tab.dragChanged(drag.active)
                    onClicked: {
                        searchInput.text = ""
                        narrowSearch.text = ""
                        tab.folder = parent.modelData.path
                        if (tab.narrow) tab.pane = "list"
                    }
                }
                // Subpasta aqui (ou pasta na raiz, em Tudo).
                Rectangle {
                    visible: folderArea.containsMouse && folderRow.modelData.path !== "*fixadas"
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    radius: 11
                    color: subArea.containsMouse ? Qt.alpha(tab.text.accent, 0.25) : Qt.alpha(tab.text.primary, 0.08)
                    Text { anchors.centerIn: parent; text: "+"; color: tab.text.accent; font.pixelSize: 13 }
                    MouseArea {
                        id: subArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: tab.startNewFolder(folderRow.modelData.path)
                    }
                    IconTip { text: folderRow.modelData.path === "" ? qsTr("Nova pasta") : qsTr("Nova subpasta"); hovered: subArea.containsMouse; tokens: tab.tokens }
                }
                DropArea {
                    id: drop
                    anchors.fill: parent
                    keys: ["tamashi-nota"]
                    onDropped: tab.dropInto(folderRow.modelData.path)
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
                text: (tab.folder !== "" && tab.folder !== "*fixadas" ? qsTr("+ Nova pasta em %1").arg(tab.folder.split("/").pop()) : qsTr("+ Nova pasta"))
                color: newFolderArea.containsMouse ? tab.text.accent : tab.text.secondary
                font.pixelSize: 12
                MouseArea {
                    id: newFolderArea
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tab.startNewFolder(tab.folder === "*fixadas" ? "" : tab.folder)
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
                    const base = tab.newFolderParent === "" ? "" : tab.newFolderParent + "/"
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
                tip: qsTr("Pastas")
                onClicked: tab.pane = "folders"
            }
            // Estreita: a busca fica aqui, no lugar do título.
            Rectangle {
                visible: tab.narrow
                x: 34
                width: parent.width - x - 38
                height: 30
                anchors.verticalCenter: parent.verticalCenter
                radius: 15
                color: Qt.alpha(tab.text.primary, 0.05)
                border.width: 1
                border.color: narrowSearch.activeFocus ? Qt.alpha(tab.text.accent, 0.5) : "transparent"
                Text { x: 11; anchors.verticalCenter: parent.verticalCenter; text: "\uE721"; font.family: tab.iconFont; font.pixelSize: 10; color: tab.text.secondary }
                TextInput {
                    id: narrowSearch
                    x: 28
                    width: parent.width - 38
                    anchors.verticalCenter: parent.verticalCenter
                    color: tab.text.primary
                    font.pixelSize: 12
                    clip: true
                    selectByMouse: true
                    onTextChanged: tab.query = text
                    Keys.onEscapePressed: { text = ""; focus = false; tab.searchWanted = false }
                    Text {
                        visible: !parent.text && !parent.activeFocus
                        width: parent.width
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Buscar em %1").arg(tab.folder === "" ? qsTr("Tudo") : tab.folder === "*fixadas" ? qsTr("Fixadas") : tab.folder.split("/").pop())
                        elide: Text.ElideRight
                        color: tab.text.secondary
                        font.pixelSize: 12
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !narrowSearch.activeFocus
                    cursorShape: Qt.IBeamCursor
                    onClicked: { tab.searchWanted = true; narrowSearch.forceActiveFocus() }
                }
            }
            Text {
                visible: !tab.narrow
                x: 0
                width: parent.width - x - 34
                anchors.verticalCenter: parent.verticalCenter
                text: tab.query !== "" ? qsTr("Busca") : tab.folder === "" ? qsTr("Tudo") : tab.folder === "*fixadas" ? qsTr("Fixadas") : tab.folder.split("/").pop()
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
                IconTip { text: qsTr("Nova nota"); hovered: newArea.containsMouse; tokens: tab.tokens }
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
                            width: parent.width - noteWhen.implicitWidth - (aiMark.visible ? 16 : 0) - 8
                            text: modelData.title
                            elide: Text.ElideRight
                            color: tab.text.primary
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        Text {
                            id: aiMark
                            visible: !!modelData.ai
                            anchors.right: noteWhen.left
                            anchors.rightMargin: 6
                            text: "✻"
                            color: tab.text.accent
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
                        text: modelData.preview || (tab.query === "" && modelData.path.indexOf("/") > 0 ? modelData.path.split("/").slice(0, -1).join(" / ") : qsTr("Vazia"))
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
                    drag.target: ghost
                    drag.threshold: 8
                    preventStealing: drag.active
                    onPressed: mouse => tab.placeGhost(noteArea, mouse, parent.modelData.path)
                    drag.onActiveChanged: tab.dragChanged(drag.active)
                    onClicked: tab.open(parent.modelData.path)
                }
            }
            Text {
                visible: noteView.count === 0
                width: parent.width
                y: 20
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: tab.query !== "" ? qsTr("Nada encontrado") : tab.folder === "*fixadas" ? qsTr("Nenhuma nota fixada") : qsTr("Nenhuma nota aqui ainda.\nClique em + para criar.")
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
            text: qsTr("Escolha uma nota ou crie uma nova")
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
                    tip: qsTr("Voltar")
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
                        tip: tab.sourceMode ? qsTr("Ver a nota") : qsTr("Ver o código (Markdown)")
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
                        tip: tab.pinnedNow ? qsTr("Desafixar") : qsTr("Fixar")
                        on: tab.pinnedNow
                        onClicked: Notes.setPinned(tab.current, !tab.pinnedNow)
                    }
                    RoundButton {
                        visible: tab.mode !== "window"
                        glyph: ""
                        tip: qsTr("Tela cheia")
                        onClicked: { tab.flush(); tab.popOut(tab.current) }
                    }
                    RoundButton {
                        glyph: ""
                        tip: tab.confirmDelete ? qsTr("Clique de novo para apagar") : qsTr("Apagar (vai para a lixeira)")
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
                        text: qsTr("Clique para escrever. Dica: \"- [ ] tarefa\" vira checkbox e Ctrl+V cola imagens.")
                        color: tab.text.secondary
                        font.pixelSize: 12
                    }
                    Repeater {
                        model: tab.showSource ? [] : tab.blocks(tab.body)
                        delegate: Item {
                            id: blockItem
                            required property var modelData
                            width: readView.width
                            readonly property string kind: modelData.kind
                            height: kind === "gap" ? 6
                                  : kind === "hr" ? 13
                                  : kind === "img" ? (img.status === Image.Ready ? img.height : 24)
                                  : kind === "code" ? codeBox.height + 4
                                  : kind === "table" ? tableBox.height + 6
                                  : Math.max(18, blockText.implicitHeight)
                            readonly property real indentPx: (modelData.indent || 0) * 7
                            // Linha divisória (---).
                            Rectangle {
                                visible: blockItem.kind === "hr"
                                y: 6
                                width: parent.width
                                height: 1
                                color: Qt.alpha(tab.text.primary, 0.12)
                            }
                            // Citação (>): uma barra à esquerda.
                            Rectangle {
                                visible: blockItem.kind === "quote"
                                width: 3
                                height: parent.height
                                radius: 1.5
                                color: Qt.alpha(tab.text.accent, 0.6)
                            }
                            // Bloco de código (```).
                            Rectangle {
                                id: codeBox
                                visible: blockItem.kind === "code"
                                width: parent.width
                                height: visible ? codeText.implicitHeight + 16 : 0
                                radius: 8
                                color: Qt.alpha(tab.text.primary, 0.06)
                                Text {
                                    id: codeText
                                    x: 10
                                    y: 8
                                    width: parent.width - 20
                                    text: blockItem.kind === "code" ? blockItem.modelData.text : ""
                                    textFormat: Text.PlainText
                                    wrapMode: Text.WrapAnywhere
                                    font.family: "Consolas"
                                    font.pixelSize: 12
                                    color: tab.text.primary
                                }
                            }
                            // Tabela (| a | b |): colunas iguais, cabeçalho em negrito.
                            Column {
                                id: tableBox
                                visible: blockItem.kind === "table"
                                width: parent.width
                                Repeater {
                                    model: blockItem.kind === "table" ? blockItem.modelData.rows : []
                                    delegate: Rectangle {
                                        id: tableRow
                                        required property var modelData
                                        required property int index
                                        readonly property bool head: index === 0 && blockItem.modelData.header
                                        width: tableBox.width
                                        height: rowCells.height + 10
                                        color: head ? Qt.alpha(tab.text.primary, 0.07) : index % 2 ? Qt.alpha(tab.text.primary, 0.025) : "transparent"
                                        radius: head ? 6 : 0
                                        Row {
                                            id: rowCells
                                            y: 5
                                            Repeater {
                                                model: tableRow.modelData
                                                delegate: Text {
                                                    required property string modelData
                                                    width: tableBox.width / blockItem.modelData.cols
                                                    leftPadding: 8
                                                    rightPadding: 8
                                                    text: tab.inline(modelData)
                                                    textFormat: Text.StyledText
                                                    wrapMode: Text.Wrap
                                                    color: tab.text.primary
                                                    linkColor: tab.text.accent
                                                    font.pixelSize: 12
                                                    font.weight: tableRow.head ? Font.DemiBold : Font.Normal
                                                }
                                            }
                                        }
                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: parent.width
                                            height: 1
                                            color: Qt.alpha(tab.text.primary, 0.06)
                                        }
                                    }
                                }
                            }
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
                                visible: ["img", "gap", "hr", "code", "table"].indexOf(blockItem.kind) < 0
                                x: blockItem.kind === "task" ? blockItem.indentPx + 23
                                 : blockItem.kind === "li" ? blockItem.indentPx + 18
                                 : blockItem.kind === "quote" ? 12 : 0
                                width: parent.width - x
                                text: tab.inline(blockItem.modelData.text || "")
                                textFormat: Text.StyledText
                                wrapMode: Text.WordWrap
                                color: blockItem.kind === "quote" || (blockItem.kind === "task" && blockItem.modelData.done) ? tab.text.secondary : tab.text.primary
                                font.italic: blockItem.kind === "quote"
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

            // Quem mudou por último, se foi uma IA.
            Row {
                id: editFooter
                visible: !!tab.edit.ai
                anchors.bottom: parent.bottom
                width: parent.width
                height: 18
                spacing: 6
                Text { text: "✻"; color: tab.text.accent; font.pixelSize: 11 }
                Text {
                    width: parent.width - 20
                    text: qsTr("Atualizada por %1 %2").arg(tab.edit.ai).arg(tab.edit.at ? tab.ago(tab.edit.at) : "") + (tab.edit.why ? " · \"" + tab.edit.why + "\"" : "")
                    elide: Text.ElideRight
                    color: tab.text.secondary
                    font.pixelSize: 11
                }
            }
        }
    }

    // Arrastando: o nome segue o mouse; soltar em cima de uma pasta move.
    function placeGhost(area, mouse, path) {
        const p = area.mapToItem(tab, mouse.x, mouse.y)
        ghost.x = p.x - 12
        ghost.y = p.y - 13
        ghost.label = path.split("/").pop().replace(/\.md$/i, "")
        pressedPath = path
    }
    property string pressedPath: ""
    function dragChanged(active) {
        if (active) {
            dragPath = pressedPath
            dragging = true
            return
        }
        ghost.Drag.drop()
        dragging = false
        dragPath = ""
    }
    Rectangle {
        id: ghost
        property string label: ""
        visible: tab.dragging
        z: 100
        width: ghostText.implicitWidth + 24
        height: 26
        radius: 13
        color: Qt.alpha(tab.text.accent, 0.85)
        Drag.active: tab.dragging
        Drag.keys: ["tamashi-nota"]
        Drag.hotSpot: Qt.point(12, 13)
        Text {
            id: ghostText
            anchors.centerIn: parent
            text: ghost.label
            color: tab.text.onAccent
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
    }
}
