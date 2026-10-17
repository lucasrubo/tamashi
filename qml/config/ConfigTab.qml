import QtQuick
import Tamashi

// Aba Configurações: grava só o que mudou em %APPDATA%/Tamashi e aplica na hora.
Item {
    id: tab

    required property var tokens
    required property var shell
    required property real layoutWidth

    readonly property var text: tokens.text
    readonly property real rowHeight: 38
    readonly property real listWidth: Math.min(520, layoutWidth)

    // Ilha: como ela abre e mostra as janelas. Bolhas: o que fica ao lado
    // dela. Notificações: o que chega. Claude: a bolinha e os gráficos de
    // uso. Aparência: cor, Tama e moldura.
    readonly property var sections: ["Ilha", "Bolhas", "Notificações", "Claude", "Notas", "Aparência", "Teclado", "Sistema", "Sobre"]
    property string section: "Ilha"

    // Altura máxima que a ilha consegue dar (Island.maxContentHeight): a
    // lista passa disso e rola.
    property real maxHeight: 100000
    readonly property real listHeight: Math.min(column.implicitHeight, Math.max(120, maxHeight - header.height - 10))
    implicitHeight: header.height + 10 + listHeight
    implicitWidth: column.width

    function shellValue(path, fallback) {
        let v = tab.shell
        for (const key of path.split("."))
            v = v ? v[key] : undefined
        return v === undefined ? fallback : v
    }

    // Estreito (ilha nas laterais): rótulo em cima, controle embaixo.
    readonly property bool compact: layoutWidth < 420

    // Feedback aberto: a ilha aceita teclado (ver Island.interactive).
    property bool feedbackOpen: false
    property string feedbackKind: "bug"
    // Pesquisa nas opções: clicar no campo pede o teclado à ilha.
    property bool searchOpen: false
    property string query: ""
    readonly property bool filtering: query.trim() !== ""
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
    onSectionChanged: { feedbackOpen = false; editingField = false }
    onQueryChanged: {
        feedbackOpen = false
        flick.contentY = 0
    }
    function closeSearch() {
        searchInput.text = ""
        searchOpen = false
    }

    // Sem acento e sem caixa: "notificacao" acha "Notificações".
    function fold(s) {
        s = String(s).toLowerCase()
        return typeof s.normalize === "function" ? s.normalize("NFD").replace(/[\u0300-\u036f]/g, "") : s
    }
    // Todas as palavras digitadas precisam aparecer (em qualquer ordem).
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

    Column {
        id: header
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8

    // Pesquisa nas opções.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(520, tab.layoutWidth)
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
            text: "\uE721"
            font.family: "Segoe Fluent Icons"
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
                text: "Pesquisar nas configurações"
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
            text: "\u2715"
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

    // Seções da Config, no mesmo estilo das abas da ilha.
    Flow {
        id: sectionBar
        anchors.horizontalCenter: parent.horizontalCenter
        // Do tamanho das seções, para ficar no centro; quebra em duas
        // linhas quando a ilha é estreita (laterais).
        width: Math.min(tab.layoutWidth, tab.sections.reduce((w, name) => w + sectionMetrics.advanceWidth(name) + 26, -4) + 2)
        FontMetrics {
            id: sectionMetrics
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }
        opacity: tab.filtering ? 0.5 : 1
        spacing: 4
        Repeater {
            model: tab.sections
            delegate: Rectangle {
                required property string modelData
                readonly property bool on: modelData === tab.section && !tab.filtering
                width: sectionLabel.implicitWidth + 22
                height: 26
                radius: 13
                color: on ? Qt.alpha(tab.text.accent, 0.18)
                          : (sectionArea.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : "transparent")
                border.width: 1
                border.color: on ? Qt.alpha(tab.text.accent, 0.4) : Qt.alpha(tab.text.primary, 0.08)
                Text {
                    id: sectionLabel
                    anchors.centerIn: parent
                    text: modelData
                    color: parent.on ? tab.text.accent : tab.text.secondary
                    font.pixelSize: 12
                    font.weight: parent.on ? Font.DemiBold : Font.Normal
                }
                MouseArea {
                    id: sectionArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        tab.closeSearch()
                        tab.section = parent.modelData
                    }
                }
            }
        }
    }
    }

    // Opções numa área com rolagem: na seção cheia (Ilha) ou com a ilha
    // baixa, o fim da lista era cortado.
    Flickable {
        id: flick
        anchors.top: header.bottom
        anchors.topMargin: 10
        anchors.horizontalCenter: parent.horizontalCenter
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
            text: "Nenhuma opção encontrada"
            color: tab.text.secondary
            font.pixelSize: 13
        }
        IslandSettings { tab: tab }
        BubbleSettings { tab: tab }
        NotificationSettings { tab: tab }
        ClaudeSettings { tab: tab }
        NotesSettings { tab: tab }
        AppearanceSettings { tab: tab }
        KeyboardSettings { tab: tab }
        SystemSettings { tab: tab }
        AboutSettings { id: aboutSection; tab: tab }

        Item {
            width: column.width
            height: 30
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "Restaurar padrão"
                color: resetArea.containsMouse ? tab.text.accent : tab.text.secondary
                font.pixelSize: 12
                font.underline: resetArea.containsMouse
                MouseArea {
                    id: resetArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Config.resetUser()
                }
            }
        }
    }
    }

    // Barrinha de posição da rolagem.
    Rectangle {
        visible: flick.interactive
        x: flick.x + flick.width - width
        y: flick.y + flick.visibleArea.yPosition * flick.height
        width: 4
        height: Math.max(20, flick.visibleArea.heightRatio * flick.height)
        radius: 2
        color: Qt.alpha(tab.text.primary, 0.25)
    }
}
