import QtQuick
import Tamashi

// Aba Configurações: grava só o que mudou em %APPDATA%/Tamashi e aplica na hora.
// À esquerda, a navegação em grupos que abrem e fecham (Aparência,
// Funcionalidades...); à direita, as opções do item escolhido. Estreita
// (ilha nas laterais), uma coisa por vez, com voltar.
Item {
    id: tab

    required property var tokens
    required property var shell
    required property real layoutWidth

    readonly property var text: tokens.text
    readonly property string iconFont: "Segoe Fluent Icons"
    readonly property real rowHeight: 38

    // Grupos da navegação. Item com subitens abre e fecha; a seção de cada
    // opção (SettingRow.section) é "Grupo · Subitem", ou só o grupo.
    readonly property var groups: [
        { name: "Aparência", glyph: "",
          items: ["Tema e cores", "Ilha", "Moldura", "Tama", "Bolhas e som", "Presets"] },
        { name: "Funcionalidades", glyph: "",
          items: ["Ilha", "Docks", "Bolhas e widgets", "Organizar widgets", "Telas", "Áreas de trabalho", "Notificações", "Claude", "Notas"] },
        { name: "Teclado", glyph: "", items: [] },
        { name: "Sistema", glyph: "", items: [] },
        { name: "Sobre", glyph: "", items: [] }
    ]
    property string section: "Aparência · Tema e cores"
    // Grupo aberto na navegação (um por vez).
    property string openGroup: "Aparência"

    // Estreita (ilha nas laterais): a navegação ou as opções, com voltar.
    readonly property bool narrow: layoutWidth < 600
    property string pane: "nav"
    readonly property bool showNav: narrow ? pane === "nav" && !filtering : true
    readonly property bool showList: narrow ? pane === "options" || filtering : true

    readonly property real navWidth: narrow ? layoutWidth : 184
    readonly property real gap: 18
    readonly property real listWidth: narrow ? layoutWidth - 14 : Math.min(520, layoutWidth - navWidth - gap - 14)
    // Estreito: rótulo em cima, controle embaixo.
    readonly property bool compact: listWidth < 420

    // Altura máxima que a ilha consegue dar (Island.maxContentHeight): a
    // navegação e a lista passam disso e rolam.
    property real maxHeight: 100000
    readonly property real bodyTop: searchBox.height + 10
    readonly property real backHeight: narrow && !filtering ? 36 : 0
    readonly property real bodyMax: Math.max(120, maxHeight - bodyTop)
    readonly property real navHeight: Math.min(navColumn.implicitHeight, bodyMax)
    readonly property real listHeight: Math.min(column.implicitHeight, Math.max(80, bodyMax - backHeight))
    implicitWidth: narrow ? layoutWidth : navWidth + gap + listWidth + 14
    // A ilha estica a aba até a largura toda: as colunas ficam no meio dela
    // (do canto esquerdo, a navegação ia até a hora e sobrava um vão à direita).
    readonly property real originX: organizing ? 0 : Math.max(0, (width - implicitWidth) / 2)
    implicitHeight: bodyTop + (narrow ? (showNav ? navHeight : backHeight + listHeight)
                                      : Math.max(navHeight, listHeight))

    function shellValue(path, fallback) {
        let v = tab.shell
        for (const key of path.split("."))
            v = v ? v[key] : undefined
        return v === undefined ? fallback : v
    }

    // A IslandWindow da tela (o Organizar widgets usa a tela e as zonas dela).
    property var host: null
    // Organizar widgets ocupa o lado direito inteiro, no lugar da lista.
    readonly property string organizeKey: "Funcionalidades · Organizar widgets"
    readonly property bool organizing: section === organizeKey && !filtering && host !== null

    // Feedback aberto: a ilha aceita teclado (ver Island.interactive).
    property bool feedbackOpen: false
    property string feedbackKind: "bug"
    // Pesquisa nas opções: clicar no campo pede o teclado à ilha.
    property bool searchOpen: false
    property string query: ""
    readonly property bool filtering: query.trim() !== ""

    // "Restaurar padrão" volta só a seção aberta: as chaves que as opções dela
    // gravam (em shell.json e tokens.json). Seção fora daqui (Presets, Sobre,
    // Áreas de trabalho, que mexe em abas e cantos de outros widgets) não tem.
    // Opção nova numa seção: a chave entra aqui também.
    readonly property var resetKeys: ({
        "Aparência · Tema e cores": { shell: ["appearance.theme", "appearance.base", "mascot.theme"], tokens: ["frame.opacity"] },
        "Aparência · Ilha": { shell: ["island.style", "island.collapsed", "clock.seconds", "island.rim"] },
        "Aparência · Moldura": { shell: ["frame.sides"], tokens: ["frame.thickness", "frame.radius"] },
        "Aparência · Tama": { shell: ["mascot.enabled", "mascot.size"] },
        "Aparência · Bolhas e som": { shell: ["clock.sound", "clock.soundColor"] },
        "Funcionalidades · Ilha": { shell: ["island.edge", "island.position", "island.mode", "island.appsTab", "apps.layout",
                                            "apps.rows", "apps.perRow", "apps.group", "apps.iconsOnly"] },
        "Funcionalidades · Docks": { shell: ["docks"] },
        "Funcionalidades · Bolhas e widgets": { shell: ["widgets.corners", "island.bubbles.left"] },
        "Funcionalidades · Telas": { shell: ["screens"] },
        "Funcionalidades · Notificações": { shell: ["notifications"] },
        "Funcionalidades · Claude": { shell: ["claude"] },
        "Funcionalidades · Notas": { shell: ["notes.root"] },
        "Teclado": { shell: ["hotkeys"] },
        "Sistema": { shell: ["language", "windowBorders", "taskbar.takeOver", "diagnostics.enabled"] }
    })
    readonly property var sectionReset: filtering ? null : resetKeys[section] || null
    // Primeiro clique pede confirmação; o segundo (em 4 s) restaura.
    property bool confirmReset: false
    // Campo de texto de uma seção (pasta das notas) pedindo o teclado.
    property bool editingField: false
    property Item fieldItem: null
    readonly property bool wantsKeyboard: searchOpen || editingField || (feedbackOpen && Feedback.state !== "sent")
    function focusInput() {
        if (editingField && fieldItem)
            fieldItem.forceActiveFocus()
        else if (searchOpen)
            searchInput.forceActiveFocus()
        else
            aboutSection.focusFeedback()
    }
    onSectionChanged: {
        confirmReset = false
        feedbackOpen = false
        editingField = false
        flick.contentY = 0
    }
    onQueryChanged: {
        feedbackOpen = false
        flick.contentY = 0
    }
    function closeSearch() {
        searchInput.text = ""
        searchOpen = false
    }
    // Escolhe um item da navegação (estreita: vai para as opções).
    function pick(key) {
        closeSearch()
        section = key
        if (narrow)
            pane = "options"
    }

    // Abre direto numa seção ("Grupo · Item"), com o grupo dela aberto na navegação.
    function openSection(key) {
        openGroup = key.split(" · ")[0]
        pick(key)
    }

    // Sem acento e sem caixa: "notificacao" acha "Notificações".
    function fold(s) {
        s = String(s).toLowerCase()
        return typeof s.normalize === "function" ? s.normalize("NFD").replace(/[̀-ͯ]/g, "") : s
    }
    // Todas as palavras digitadas precisam aparecer (em qualquer ordem).
    // A seção é chave em português ("Aparência · Tema e cores"); a tela
    // mostra cada parte traduzida.
    function sectionTitle(key) {
        return key.split(" · ").map(p => qsTranslate("Names", p)).join(" · ")
    }
    function matches(haystack) {
        const words = fold(query).split(/\s+/).filter(w => w.length > 0)
        const h = fold(haystack)
        return words.every(w => h.indexOf(w) >= 0)
    }
    function anyMatch() {
        for (let i = 0; i < column.children.length; ++i) {
            const sec = column.children[i]
            for (let j = 0; sec.children && j < sec.children.length; ++j)
                if (sec.children[j].searchHit === true)
                    return true
        }
        return false
    }

    // Pesquisa nas opções, por cima das duas colunas.
    Rectangle {
        id: searchBox
        x: tab.originX
        width: tab.implicitWidth - (tab.narrow ? 0 : 14)
        height: 30
        radius: 15
        color: Qt.alpha(tab.text.primary, 0.05)
        border.width: 1
        border.color: searchInput.activeFocus ? Qt.alpha(tab.text.accent, 0.5) : Qt.alpha(tab.text.primary, 0.08)
        Text {
            id: searchGlyph
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: ""
            font.family: tab.iconFont
            font.pixelSize: 12
            color: tab.text.secondary
        }
        TextInput {
            id: searchInput
            anchors.left: searchGlyph.right
            anchors.leftMargin: 8
            anchors.right: clearSearch.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            color: tab.text.primary
            selectionColor: Qt.alpha(tab.text.accent, 0.4)
            font.pixelSize: 13
            clip: true
            selectByMouse: true
            onTextChanged: tab.query = text
            Keys.onEscapePressed: tab.closeSearch()
            Text {
                visible: searchInput.text.length === 0
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Pesquisar nas configurações")
                color: tab.text.secondary
                font.pixelSize: 13
            }
        }
        // Até o primeiro clique a janela não aceita foco: o clique pede o
        // teclado à ilha (wantsKeyboard) e depois o campo fica com ele.
        MouseArea {
            anchors.fill: parent
            enabled: !tab.searchOpen
            cursorShape: Qt.IBeamCursor
            onClicked: {
                tab.searchOpen = true
                searchInput.forceActiveFocus()
            }
        }
        Text {
            id: clearSearch
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            visible: searchInput.text.length > 0 || tab.searchOpen
            text: "✕"
            color: clearArea.containsMouse ? tab.text.primary : tab.text.secondary
            font.pixelSize: 11
            MouseArea {
                id: clearArea
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                onClicked: tab.closeSearch()
            }
        }
    }

    // ---- Navegação: grupos que abrem e fecham ---------------------------
    Flickable {
        id: navFlick
        visible: tab.showNav
        x: tab.originX
        y: tab.bodyTop
        width: tab.navWidth
        height: tab.navHeight
        contentHeight: navColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        // Na pesquisa os resultados ficam à direita; a navegação esmaece.
        opacity: tab.filtering ? 0.5 : 1

        Column {
            id: navColumn
            width: navFlick.width
            spacing: 2

            Repeater {
                model: tab.groups
                delegate: Column {
                    id: group
                    required property var modelData
                    readonly property bool hasItems: modelData.items.length > 0
                    readonly property bool open: hasItems && tab.openGroup === modelData.name
                    // O item escolhido está neste grupo.
                    readonly property bool current: tab.section === modelData.name
                                                    || tab.section.indexOf(modelData.name + " · ") === 0
                    width: navColumn.width
                    spacing: 2

                    Rectangle {
                        // Grupo sem subitens é ele mesmo o item escolhido.
                        readonly property bool on: !group.hasItems && group.current && !tab.filtering
                        width: parent.width
                        height: 32
                        radius: 8
                        color: on ? Qt.alpha(tab.text.accent, 0.18)
                                  : (headArea.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : "transparent")
                        Text {
                            id: headGlyph
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: group.modelData.glyph
                            font.family: tab.iconFont
                            font.pixelSize: 14
                            color: group.current && !tab.filtering ? tab.text.accent : tab.text.secondary
                        }
                        Text {
                            anchors.left: headGlyph.right
                            anchors.leftMargin: 10
                            anchors.right: chevron.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTranslate("Names", group.modelData.name)
                            elide: Text.ElideRight
                            color: parent.on ? tab.text.accent : tab.text.primary
                            font.pixelSize: 13
                            font.weight: group.current && !tab.filtering ? Font.DemiBold : Font.Normal
                        }
                        // Aberto ▾, fechado ▸.
                        Text {
                            id: chevron
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            visible: group.hasItems
                            text: group.open ? "" : ""
                            font.family: tab.iconFont
                            font.pixelSize: 10
                            color: tab.text.secondary
                        }
                        MouseArea {
                            id: headArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (group.hasItems)
                                    tab.openGroup = group.open ? "" : group.modelData.name
                                else
                                    tab.pick(group.modelData.name)
                            }
                        }
                    }

                    // Subitens do grupo aberto.
                    Repeater {
                        model: group.open ? group.modelData.items : []
                        delegate: Rectangle {
                            required property string modelData
                            readonly property string key: group.modelData.name + " · " + modelData
                            readonly property bool on: tab.section === key && !tab.filtering
                            x: 24
                            width: group.width - x
                            height: 28
                            radius: 8
                            color: on ? Qt.alpha(tab.text.accent, 0.18)
                                      : (itemArea.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : "transparent")
                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: qsTranslate("Names", parent.modelData)
                                elide: Text.ElideRight
                                color: parent.on ? tab.text.accent : tab.text.secondary
                                font.pixelSize: 12
                                font.weight: parent.on ? Font.DemiBold : Font.Normal
                            }
                            MouseArea {
                                id: itemArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: tab.pick(parent.key)
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- Opções do item escolhido (ou os resultados da pesquisa) --------
    // Estreita: voltar para a navegação e o caminho do item.
    Item {
        id: backBar
        visible: tab.showList && tab.backHeight > 0
        x: tab.originX
        y: tab.bodyTop
        width: tab.listWidth
        height: 28
        Rectangle {
            id: backButton
            width: 28
            height: 28
            radius: 14
            color: backArea.containsMouse ? Qt.alpha(tab.text.primary, 0.1) : "transparent"
            Text {
                anchors.centerIn: parent
                text: ""
                font.family: tab.iconFont
                font.pixelSize: 12
                color: backArea.containsMouse ? tab.text.accent : tab.text.secondary
            }
            MouseArea {
                id: backArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: tab.pane = "nav"
            }
        }
        Text {
            anchors.left: backButton.right
            anchors.leftMargin: 8
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: tab.sectionTitle(tab.section)
            elide: Text.ElideRight
            color: tab.text.primary
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
    }

    // Opções numa área com rolagem: na seção cheia ou com a ilha baixa, o
    // fim da lista era cortado.
    // Some só pela opacidade: invisível, a Column não refaz as alturas
    // quando a seção muda e sobrava o vão da seção anterior.
    Loader {
        active: tab.organizing && tab.showList
        x: tab.originX + (tab.narrow ? 0 : tab.navWidth + tab.gap)
        y: tab.bodyTop + tab.backHeight
        width: tab.width - x
        height: Math.max(200, tab.maxHeight - y)
        sourceComponent: OrganizeView { host: tab.host }
    }

    Flickable {
        id: flick
        opacity: tab.showList && !tab.organizing ? 1 : 0
        enabled: tab.showList && !tab.organizing
        x: tab.originX + (tab.narrow ? 0 : tab.navWidth + tab.gap)
        y: tab.bodyTop + tab.backHeight
        width: column.width + 14
        height: tab.listHeight
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        onHeightChanged: contentY = Math.max(0, Math.min(contentY, contentHeight - height))

    Column {
        id: column
        width: tab.listWidth

        Text {
            visible: tab.filtering && !tab.anyMatch()
            width: column.width
            height: tab.rowHeight
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("Nenhuma opção encontrada")
            color: tab.text.secondary
            font.pixelSize: 13
        }
        AppearanceSettings { tab: tab }
        PresetsSettings { tab: tab }
        IslandSettings { tab: tab }
        DocksSettings { tab: tab }
        BubbleSettings { tab: tab }
        ScreensSettings { tab: tab }
        DesktopsSettings { tab: tab }
        NotificationSettings { tab: tab }
        ClaudeSettings { tab: tab }
        NotesSettings { tab: tab }
        KeyboardSettings { tab: tab }
        SystemSettings { tab: tab }
        AboutSettings { id: aboutSection; tab: tab }

        Item {
            visible: tab.sectionReset !== null
            width: column.width
            height: 30
            Timer {
                running: tab.confirmReset
                interval: 4000
                onTriggered: tab.confirmReset = false
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: tab.confirmReset
                      ? qsTr("Clique de novo para restaurar %1").arg(tab.sectionTitle(tab.section))
                      : qsTr("Restaurar padrão desta seção")
                color: resetArea.containsMouse || tab.confirmReset ? tab.text.accent : tab.text.secondary
                font.pixelSize: 12
                font.underline: resetArea.containsMouse
                MouseArea {
                    id: resetArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (!tab.confirmReset) {
                            tab.confirmReset = true
                            return
                        }
                        tab.confirmReset = false
                        Config.resetPaths(tab.sectionReset.shell || [], tab.sectionReset.tokens || [])
                    }
                }
            }
        }
    }
    }

    // Barrinha de posição da rolagem.
    Rectangle {
        visible: tab.showList && !tab.organizing && flick.interactive
        x: flick.x + flick.width - width
        y: flick.y + flick.visibleArea.yPosition * flick.height
        width: 4
        height: Math.max(20, flick.visibleArea.heightRatio * flick.height)
        radius: 2
        color: Qt.alpha(tab.text.primary, 0.25)
    }
}
