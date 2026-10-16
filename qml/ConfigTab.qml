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

    // Ilha: como ela abre e mostra as janelas. Bolhas: o que fica ao lado
    // dela. Notificações: o que chega. Claude: a bolinha e os gráficos de
    // uso. Aparência: cor, Tama e moldura.
    readonly property var sections: ["Ilha", "Bolhas", "Notificações", "Claude", "Aparência", "Teclado", "Sistema", "Sobre"]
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

    // Duas opções lado a lado; a escolhida fica destacada.
    component Segmented: Row {
        id: seg
        required property var options   // [{label, value}]
        required property var current
        signal picked(var value)
        spacing: 4
        Repeater {
            model: seg.options
            delegate: Rectangle {
                required property var modelData
                readonly property bool on: modelData.value === seg.current
                width: optLabel.implicitWidth + 24
                height: 28
                radius: 14
                color: on ? Qt.alpha(tab.text.accent, 0.18)
                          : (optArea.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : Qt.alpha(tab.text.primary, 0.03))
                Text {
                    id: optLabel
                    anchors.centerIn: parent
                    text: modelData.label
                    color: parent.on ? tab.text.accent : tab.text.secondary
                    font.pixelSize: 12
                    font.weight: parent.on ? Font.DemiBold : Font.Normal
                }
                MouseArea {
                    id: optArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: seg.picked(modelData.value)
                }
            }
        }
    }

    component Toggle: Rectangle {
        id: toggle
        required property bool checked
        signal toggled(bool value)
        width: 40
        height: 22
        radius: 11
        color: checked ? Qt.alpha(tab.text.accent, 0.55) : Qt.alpha(tab.text.primary, 0.12)
        Behavior on color { ColorAnimation { duration: 120 } }
        Rectangle {
            width: 16
            height: 16
            radius: 8
            y: 3
            x: toggle.checked ? toggle.width - width - 3 : 3
            color: tab.text.primary
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: toggle.toggled(!toggle.checked)
        }
    }

    component StepButton: Rectangle {
        required property string glyph
        signal pressed()
        width: 26
        height: 26
        radius: 13
        color: stepArea.containsMouse ? Qt.alpha(tab.text.primary, 0.12) : Qt.alpha(tab.text.primary, 0.05)
        Text { anchors.centerIn: parent; text: parent.glyph; color: tab.text.primary; font.pixelSize: 14 }
        MouseArea { id: stepArea; anchors.fill: parent; hoverEnabled: true; onClicked: parent.pressed() }
    }

    component Stepper: Row {
        id: stepper
        required property int value
        property int step: 2
        property int from: 0
        property int to: 24
        property string unit: " px"
        // Texto no lugar do zero (ex.: "Auto").
        property string zeroText: ""
        signal changed(int value)
        spacing: 8
        StepButton { glyph: "−"; onPressed: stepper.changed(Math.max(stepper.from, stepper.value - stepper.step)) }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            horizontalAlignment: Text.AlignHCenter
            text: stepper.value === 0 && stepper.zeroText !== "" ? stepper.zeroText : stepper.value + stepper.unit
            color: tab.text.primary
            font.pixelSize: 13
        }
        StepButton { glyph: "+"; onPressed: stepper.changed(Math.min(stepper.to, stepper.value + stepper.step)) }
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
    readonly property bool wantsKeyboard: searchOpen || (feedbackOpen && Feedback.state !== "sent")
    function focusInput() {
        if (searchOpen)
            searchInput.forceActiveFocus()
        else
            feedbackInput.forceActiveFocus()
    }
    onSectionChanged: feedbackOpen = false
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
            if (column.children[i].searchHit === true)
                return true
        }
        return false
    }

    component SettingRow: Item {
        id: settingRow
        required property string label
        // Seção da aba onde a opção aparece.
        required property string section
        // Outras palavras que acham a opção na pesquisa.
        property string keywords: ""
        // Opção que só faz sentido às vezes (ex.: depende de outra).
        property bool available: true
        readonly property bool searchHit: available && tab.filtering
                                          && tab.matches(label + " " + section + " " + keywords)
        // Com o feedback aberto, o Sobre mostra só ele: a lista inteira mais
        // o texto passava da altura da ilha e o botão Enviar era cortado.
        visible: tab.filtering ? searchHit
               : available && section === tab.section && !(tab.feedbackOpen && label !== "Enviar feedback")
        default property alias control: holder.data
        width: column.width
        height: tab.compact ? 22 + holder.height + 10 : Math.max(tab.rowHeight, holder.height + 10)
        Text {
            id: rowLabel
            y: tab.compact ? 0 : (parent.height - height) / 2
            text: settingRow.label
            color: tab.text.primary
            font.pixelSize: 13
        }
        // Na pesquisa, de qual seção a opção é.
        Text {
            visible: tab.filtering
            anchors.left: rowLabel.right
            anchors.leftMargin: 8
            anchors.baseline: rowLabel.baseline
            text: settingRow.section
            color: tab.text.secondary
            font.pixelSize: 11
        }
        Item {
            id: holder
            x: tab.compact ? 0 : parent.width - width
            y: tab.compact ? 22 : (parent.height - height) / 2
            width: childrenRect.width
            height: childrenRect.height
        }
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
        width: Math.min(520, tab.layoutWidth)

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
        SettingRow {
            label: "Posição da ilha"
            section: "Ilha"
            keywords: "lugar borda canto topo cima baixo esquerda direita lateral"
            // Mini tela: clica na borda ou no canto onde a ilha deve morar.
            Rectangle {
                width: 3 * 26 + 8
                height: 3 * 18 + 8
                radius: 8
                color: Qt.alpha(tab.text.primary, 0.04)
                border.width: 1
                border.color: Qt.alpha(tab.text.primary, 0.12)
                Grid {
                    anchors.centerIn: parent
                    columns: 3
                    Repeater {
                        model: ["top-left", "top", "top-right", "left", "", "right",
                                "bottom-left", "bottom", "bottom-right"]
                        delegate: Item {
                            required property string modelData
                            readonly property bool on: modelData === tab.shellValue("island.position",
                                                                          tab.shellValue("island.edge", "top"))
                            width: 26
                            height: 18
                            // O meio fica vazio, mas ocupa a casa: o Grid pula
                            // itens invisíveis e desalinharia a mini tela.
                            readonly property bool slot: modelData !== ""
                            Rectangle {
                                visible: parent.slot
                                anchors.centerIn: parent
                                width: parent.on ? 14 : 8
                                height: parent.on ? 8 : 6
                                radius: height / 2
                                color: parent.on ? tab.text.accent
                                     : (posArea.containsMouse ? Qt.alpha(tab.text.primary, 0.5) : Qt.alpha(tab.text.primary, 0.2))
                            }
                            MouseArea {
                                id: posArea
                                anchors.fill: parent
                                enabled: parent.slot
                                hoverEnabled: true
                                onClicked: Config.setValue("shell", "island.position", parent.modelData)
                            }
                        }
                    }
                }
            }
        }
        SettingRow {
            label: "Win+Tab"
            section: "Teclado"
            keywords: "atalho visão de tarefas alternar janelas"
            Segmented {
                options: [{ label: "Abre a ilha", value: "island" }, { label: "Do Windows", value: "windows" }]
                current: tab.shellValue("hotkeys.winTab", "island")
                onPicked: value => Config.setValue("shell", "hotkeys.winTab", value)
            }
        }
        SettingRow {
            label: "Alt+Tab"
            section: "Teclado"
            keywords: "atalho alternar janelas trocar"
            Segmented {
                options: [{ label: "Abre a ilha", value: "island" }, { label: "Do Windows", value: "windows" }]
                current: tab.shellValue("hotkeys.altTab", "windows")
                onPicked: value => Config.setValue("shell", "hotkeys.altTab", value)
            }
        }
        SettingRow {
            label: "Tecla Windows"
            section: "Teclado"
            keywords: "win atalho menu iniciar start"
            Segmented {
                options: [{ label: "Abre a ilha", value: "island" }, { label: "Menu Iniciar", value: "start" }]
                current: tab.shellValue("hotkeys.winKey", "start")
                onPicked: value => Config.setValue("shell", "hotkeys.winKey", value)
            }
        }
        SettingRow {
            label: "Bordas das janelas"
            section: "Sistema"
            Segmented {
                options: [{ label: "Sem borda", value: "none" }, { label: "Padrão", value: "default" }]
                current: tab.shellValue("windowBorders", "default")
                onPicked: value => Config.setValue("shell", "windowBorders", value)
            }
        }
        SettingRow {
            label: "Iniciar com o Windows"
            section: "Sistema"
            Toggle {
                checked: Shell.autostart
                onToggled: value => Shell.autostart = value
            }
        }
        SettingRow {
            label: "Esconder a barra de tarefas"
            section: "Sistema"
            keywords: "taskbar barra do windows"
            Toggle {
                checked: tab.shellValue("taskbar.takeOver", true)
                onToggled: value => Config.setValue("shell", "taskbar.takeOver", value)
            }
        }
        // A barra escondida ainda reserva a faixa dela: janelas maximizadas
        // param antes da moldura. Só o Configurações do Windows liga o
        // "ocultar automaticamente", que libera o espaço.
        SettingRow {
            id: taskbarGapRow
            property bool reserves: Shell.taskbarReservesSpace()
            available: reserves
            label: "Barra do Windows ocupando espaço"
            section: "Sistema"
            Timer {
                interval: 2000
                repeat: true
                running: true
                onTriggered: taskbarGapRow.reserves = Shell.taskbarReservesSpace()
            }
            Rectangle {
                width: gapLabel.implicitWidth + 24
                height: 28
                radius: 14
                color: gapArea.containsMouse ? Qt.alpha(tab.text.accent, 0.3) : Qt.alpha(tab.text.accent, 0.18)
                Text {
                    id: gapLabel
                    anchors.centerIn: parent
                    text: "Ligar ocultar automaticamente"
                    color: tab.text.primary
                    font.pixelSize: 12
                }
                MouseArea {
                    id: gapArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Shell.openTaskbarSettings()
                }
            }
        }
        SettingRow {
            label: "Enviar feedback"
            section: "Sobre"
            keywords: "bug ideia sugestão problema"
            Rectangle {
                width: feedbackLabel.implicitWidth + 24
                height: 28
                radius: 14
                color: tab.feedbackOpen ? Qt.alpha(tab.text.accent, 0.18)
                     : feedbackArea.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : Qt.alpha(tab.text.primary, 0.03)
                Text {
                    id: feedbackLabel
                    anchors.centerIn: parent
                    text: tab.feedbackOpen ? "Fechar" : "Bug ou ideia"
                    color: tab.feedbackOpen ? tab.text.accent : tab.text.secondary
                    font.pixelSize: 12
                }
                MouseArea {
                    id: feedbackArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        tab.feedbackOpen = !tab.feedbackOpen
                        if (tab.feedbackOpen) {
                            Feedback.reset()
                            feedbackInput.text = ""
                        }
                    }
                }
            }
        }
        // Texto do feedback: tipo, mensagem e enviar.
        Column {
            visible: tab.section === "Sobre" && tab.feedbackOpen && !tab.filtering
            width: column.width
            spacing: 8

            Text {
                visible: Feedback.state === "sent"
                text: "Valeu! Feedback enviado."
                color: tab.text.accent
                font.pixelSize: 13
            }
            Segmented {
                visible: Feedback.state !== "sent"
                options: [{ label: "Bug", value: "bug" }, { label: "Ideia", value: "ideia" }]
                current: tab.feedbackKind
                onPicked: value => tab.feedbackKind = value
            }
            Rectangle {
                visible: Feedback.state !== "sent"
                width: parent.width
                height: 96
                radius: 12
                color: Qt.alpha(tab.text.primary, 0.05)
                border.width: 1
                border.color: feedbackInput.activeFocus ? Qt.alpha(tab.text.accent, 0.5) : Qt.alpha(tab.text.primary, 0.08)
                Flickable {
                    id: feedbackFlick
                    anchors.fill: parent
                    anchors.margins: 10
                    contentHeight: feedbackInput.contentHeight
                    clip: true
                    TextEdit {
                        id: feedbackInput
                        width: feedbackFlick.width
                        wrapMode: TextEdit.Wrap
                        color: tab.text.primary
                        selectionColor: Qt.alpha(tab.text.accent, 0.4)
                        font.pixelSize: 13
                        selectByMouse: true
                        onCursorRectangleChanged: {
                            if (cursorRectangle.y + cursorRectangle.height > feedbackFlick.contentY + feedbackFlick.height)
                                feedbackFlick.contentY = cursorRectangle.y + cursorRectangle.height - feedbackFlick.height
                        }
                        Keys.onEscapePressed: tab.feedbackOpen = false
                    }
                    Text {
                        visible: feedbackInput.text.length === 0
                        text: tab.feedbackKind === "bug" ? "O que aconteceu? Como reproduzir?" : "Conta a sua ideia"
                        color: tab.text.secondary
                        font.pixelSize: 13
                    }
                }
            }
            Row {
                visible: Feedback.state !== "sent"
                spacing: 10
                Rectangle {
                    readonly property bool can: feedbackInput.text.trim().length > 0 && Feedback.state !== "sending"
                    width: sendLabel.implicitWidth + 28
                    height: 30
                    radius: 15
                    opacity: can ? 1 : 0.5
                    color: Qt.alpha(tab.text.accent, sendArea.containsMouse && can ? 0.32 : 0.2)
                    Text {
                        id: sendLabel
                        anchors.centerIn: parent
                        text: Feedback.state === "sending" ? "Enviando…" : "Enviar"
                        color: tab.text.accent
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        id: sendArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: parent.can
                        onClicked: Feedback.send(tab.feedbackKind, feedbackInput.text)
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: Feedback.state === "error"
                    text: "Não deu para enviar. Tente de novo."
                    color: "#ff8a8a"
                    font.pixelSize: 12
                }
            }
        }
        // Desligado, o app não manda nada (ping, crashes nem log); o log e os
        // relatórios continuam só no PC.
        SettingRow {
            label: "Enviar relatórios de erro"
            section: "Sistema"
            keywords: "diagnóstico crash log privacidade dados"
            Toggle {
                checked: tab.shellValue("diagnostics.enabled", true)
                onToggled: value => Config.setValue("shell", "diagnostics.enabled", value)
            }
        }
        SettingRow {
            label: "Reiniciar o Tamashi"
            section: "Sobre"
            Rectangle {
                width: restartLabel.implicitWidth + 24
                height: 28
                radius: 14
                color: restartArea.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : Qt.alpha(tab.text.primary, 0.03)
                Text {
                    id: restartLabel
                    anchors.centerIn: parent
                    text: "Reiniciar"
                    color: tab.text.secondary
                    font.pixelSize: 12
                }
                MouseArea {
                    id: restartArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Shell.restart()
                }
            }
        }
        // Versão instalada e consulta manual de atualização.
        SettingRow {
            label: "Versão " + Updater.currentVersion
            section: "Sobre"
            keywords: "atualização atualizar update"
            Row {
                spacing: 10
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Updater.checking ? "Procurando…"
                        : Updater.state === "available" ? "Nova: " + Updater.latestVersion
                        : Updater.state === "downloading" ? "Baixando " + Math.round(Updater.progress * 100) + "%"
                        : Updater.state === "installing" ? "Instalando…"
                        : Updater.state === "error" ? "Falhou: " + Updater.error
                        : Updater.upToDate ? "Atualizado" : ""
                    color: Updater.state === "available" ? tab.text.accent : tab.text.secondary
                    font.pixelSize: 12
                }
                Rectangle {
                    readonly property bool canInstall: Updater.state === "available" || Updater.state === "error"
                    visible: Updater.state !== "downloading" && Updater.state !== "installing"
                    width: updateLabel.implicitWidth + 24
                    height: 28
                    radius: 14
                    color: canInstall ? Qt.alpha(tab.text.accent, updateArea.containsMouse ? 0.3 : 0.18)
                         : (updateArea.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : Qt.alpha(tab.text.primary, 0.03))
                    Text {
                        id: updateLabel
                        anchors.centerIn: parent
                        text: parent.canInstall ? "Atualizar" : "Procurar atualização"
                        color: parent.canInstall ? tab.text.accent : tab.text.secondary
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: updateArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !Updater.checking
                        onClicked: parent.canInstall ? Updater.install() : Updater.checkNow()
                    }
                }
            }
        }
        SettingRow {
            label: "Abrir com"
            section: "Ilha"
            keywords: "hover clique mouse passar"
            Segmented {
                options: [{ label: "Hover", value: "hover" }, { label: "Clique", value: "click" }]
                current: tab.shellValue("island.mode", "hover")
                onPicked: value => Config.setValue("shell", "island.mode", value)
            }
        }
        SettingRow {
            label: "Ilha recolhida"
            section: "Ilha"
            keywords: "fechada ponto hora relógio"
            // Solta, ela sempre mostra a hora.
            available: tab.shellValue("island.style", "notch") !== "floating"
            Segmented {
                options: [{ label: "Ponto", value: "dot" }, { label: "Hora", value: "clock" }, { label: "Escondida", value: "hidden" }]
                current: tab.shellValue("island.collapsed", "dot")
                onPicked: value => Config.setValue("shell", "island.collapsed", value)
            }
        }
        SettingRow {
            label: "Estilo do som"
            section: "Bolhas"
            keywords: "música visualizer bolha linha onda áudio"
            Segmented {
                options: [{ label: "Formas", value: "orb" }, { label: "Linha", value: "line" }]
                current: tab.shellValue("clock.sound", "orb")
                onPicked: value => Config.setValue("shell", "clock.sound", value)
            }
        }
        SettingRow {
            label: "Cor do som"
            section: "Bolhas"
            keywords: "música visualizer cor roxo tema"
            Segmented {
                options: [{ label: "Roxa", value: "music" }, { label: "Do tema", value: "theme" }]
                current: tab.shellValue("clock.soundColor", "music")
                onPicked: value => Config.setValue("shell", "clock.soundColor", value)
            }
        }
        SettingRow {
            label: "Adicionar widget à esquerda"
            section: "Bolhas"
            keywords: "bolha fixar widget cpu memória ram bateria mídia esquerda"
            Segmented {
                options: [{ label: "CPU", value: "cpu" }, { label: "Memória", value: "ram" },
                          { label: "Bateria", value: "battery" }, { label: "Mídia", value: "media" }]
                current: ""
                onPicked: value => Pins.addWidget(value)
            }
        }
        SettingRow {
            id: dockRow
            // Lugar -> painel (IslandWindow.corners); a Config não tem a janela.
            readonly property var corners: tab.shellValue("widgets.corners", {})
            // Um chip por painel fora (lugar + painel), também os empilhados.
            readonly property var entries: Object.keys(corners).reduce((all, k) => {
                const list = Array.isArray(corners[k]) ? corners[k] : corners[k] ? [corners[k]] : []
                return all.concat(list.map(p => ({ spot: k, panel: p })))
            }, [])
            readonly property var names: ({ media: "Mídia", claude: "Claude", notifications: "Notificações", tray: "Bandeja",
                                            calendar: "Calendário", power: "Energia", controls: "Controles" })
            readonly property var glyphs: ({ "top-left": "↖", "top": "↑", "top-right": "↗", "left": "←", "right": "→",
                                             "bottom-left": "↙", "bottom": "↓", "bottom-right": "↘" })
            label: "Fora da ilha"
            section: "Bolhas"
            keywords: "widget canto lateral borda desacoplar enviar mídia claude notificações bandeja calendário energia controles"
            available: entries.length > 0
            // Cada painel fora vira um chip com o lugar; o × traz de volta.
            Flow {
                width: Math.min(360, tab.layoutWidth - (tab.compact ? 0 : 160))
                spacing: 4
                layoutDirection: tab.compact ? Qt.LeftToRight : Qt.RightToLeft
                Repeater {
                    model: dockRow.entries
                    delegate: Rectangle {
                        required property var modelData
                        width: dockText.implicitWidth + 32
                        height: 26
                        radius: 13
                        color: dockArea.containsMouse ? Qt.alpha(tab.text.primary, 0.1) : Qt.alpha(tab.text.primary, 0.05)
                        Text {
                            id: dockText
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: (dockRow.glyphs[modelData.spot] || "") + "  " + (dockRow.names[modelData.panel] || modelData.panel)
                            color: tab.text.primary
                            font.pixelSize: 12
                        }
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 9
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uE711"
                            font.family: "Segoe Fluent Icons"
                            font.pixelSize: 9
                            color: dockArea.containsMouse ? tab.text.accent : tab.text.secondary
                        }
                        MouseArea {
                            id: dockArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const m = {}
                                for (const k in dockRow.corners) {
                                    const list = (Array.isArray(dockRow.corners[k]) ? dockRow.corners[k] : [dockRow.corners[k]])
                                        .filter(p => p && !(k === parent.modelData.spot && p === parent.modelData.panel))
                                    if (list.length > 0)
                                        m[k] = list
                                }
                                Config.setValue("shell", "widgets.corners", m)
                            }
                        }
                    }
                }
            }
        }
        // Como mandar um painel para fora.
        Text {
            visible: !tab.filtering && tab.section === "Bolhas"
            width: column.width
            wrapMode: Text.WordWrap
            text: "Botão direito no sino, na bandeja, no Claude, na hora (Calendário), na energia, nos controles ou "
                + "no botão da mídia (ou na bolha do som): Enviar para um canto ou para o meio de uma lateral da tela. Lá ele fica "
                + "guardado na moldura (um traço) e abre com o mouse naquele trecho da borda."
            color: tab.text.secondary
            font.pixelSize: 11
            lineHeight: 1.2
            bottomPadding: 6
        }
        SettingRow {
            id: pinsRow
            readonly property var items: tab.shellValue("island.bubbles.left", [])
            label: "Fixados à esquerda"
            section: "Bolhas"
            keywords: "bolha fixar app script pasta esquerda remover"
            available: items.length > 0
            // Cada fixado vira um chip; o × tira.
            Flow {
                width: Math.min(360, tab.layoutWidth - (tab.compact ? 0 : 160))
                spacing: 4
                layoutDirection: tab.compact ? Qt.LeftToRight : Qt.RightToLeft
                Repeater {
                    model: pinsRow.items
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        // Seta para trazer para perto da ilha (antes na fila);
                        // na ilha, dá para arrastar a bolha também.
                        readonly property bool canMove: index > 0
                        width: chipText.implicitWidth + 32 + (canMove ? 18 : 0)
                        height: 26
                        radius: 13
                        color: chipArea.containsMouse || moveArea.containsMouse ? Qt.alpha(tab.text.primary, 0.1) : Qt.alpha(tab.text.primary, 0.05)
                        Text {
                            id: moveGlyph
                            // Por cima da área do chip (que tira o item).
                            z: 2
                            visible: parent.canMove
                            x: 9
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uE76B"
                            font.family: "Segoe Fluent Icons"
                            font.pixelSize: 9
                            color: moveArea.containsMouse ? tab.text.accent : tab.text.secondary
                            MouseArea {
                                id: moveArea
                                anchors.fill: parent
                                anchors.margins: -5
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Pins.move(index, index - 1)
                            }
                        }
                        Text {
                            id: chipText
                            x: parent.canMove ? 27 : 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name || modelData.target
                            width: Math.min(implicitWidth, 160)
                            elide: Text.ElideMiddle
                            color: tab.text.primary
                            font.pixelSize: 12
                        }
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 9
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\uE711"
                            font.family: "Segoe Fluent Icons"
                            font.pixelSize: 9
                            color: chipArea.containsMouse ? tab.text.accent : tab.text.secondary
                        }
                        MouseArea {
                            id: chipArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Pins.remove(index)
                        }
                    }
                }
            }
        }
        SettingRow {
            label: "\"Fixar no Tamashi\" no Explorer"
            section: "Bolhas"
            keywords: "botão direito menu contexto explorer fixar arquivo pasta app script"
            Toggle {
                checked: Pins.explorerMenu
                onToggled: value => Pins.explorerMenu = value
            }
        }
        SettingRow {
            label: "Segundos no relógio"
            section: "Ilha"
            Toggle {
                checked: tab.shellValue("clock.seconds", false)
                onToggled: value => Config.setValue("shell", "clock.seconds", value)
            }
        }
        SettingRow {
            label: "Notificações do Windows"
            section: "Notificações"
            Toggle {
                checked: tab.shellValue("notifications.enabled", true)
                onToggled: value => Config.setValue("shell", "notifications.enabled", value)
            }
        }
        SettingRow {
            label: "Resumo numa linha na ilha"
            section: "Notificações"
            keywords: "notificação resumo linha pílula aviso"
            Toggle {
                checked: tab.shellValue("notifications.summary", true)
                onToggled: value => Config.setValue("shell", "notifications.summary", value)
            }
        }
        SettingRow {
            label: "Bolinha do Claude ao lado da hora"
            section: "Claude"
            keywords: "claude uso tokens gráfico bolinha anthropic"
            Toggle {
                checked: tab.shellValue("claude.button", true)
                onToggled: value => Config.setValue("shell", "claude.button", value)
            }
        }
        SettingRow {
            label: "Limites de 5 h e da semana"
            section: "Claude"
            keywords: "claude limite plano sessão semana login anthropic api"
            Toggle {
                checked: tab.shellValue("claude.limits", false)
                onToggled: value => {
                    Config.setValue("shell", "claude.limits", value)
                    ClaudeUsage.refresh()
                }
            }
        }
        // O que ligar os limites faz com o login.
        Text {
            visible: !tab.filtering && tab.section === "Claude"
            width: column.width
            wrapMode: Text.WordWrap
            text: "Os tokens vêm do histórico que o Claude grava neste PC. Os limites usam o login do Claude "
                + "(~/.claude/.credentials.json) numa consulta só para api.anthropic.com, a mesma do /usage, "
                + "no máximo uma vez por minuto com a ilha aberta. O Tamashi não guarda nem renova o login."
            color: tab.text.secondary
            font.pixelSize: 11
            lineHeight: 1.2
            bottomPadding: 6
        }
        SettingRow {
            label: "Volume do som"
            section: "Notificações"
            keywords: "som volume tama notificação mudo alto baixo"
            Row {
                spacing: 8
                Stepper {
                    anchors.verticalCenter: parent.verticalCenter
                    value: tab.shellValue("notifications.volume", 100)
                    step: 10
                    from: 0
                    to: 100
                    unit: "%"
                    zeroText: "Mudo"
                    onChanged: value => {
                        Config.setValue("shell", "notifications.volume", value)
                        Notifications.previewSound()
                    }
                }
                // Ouvir de novo sem mudar o volume.
                StepButton {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "\u25B6"
                    onPressed: Notifications.previewSound()
                }
            }
        }
        SettingRow {
            label: "Janelas abertas"
            section: "Ilha"
            keywords: "apps grade rolagem layout"
            Segmented {
                options: [{ label: "Grade", value: "grid" }, { label: "Rolagem", value: "row" }]
                current: tab.shellValue("apps.layout", "row")
                onPicked: value => Config.setValue("shell", "apps.layout", value)
            }
        }
        // Só na rolagem: quantas fileiras à mostra e quantos blocos em cada.
        SettingRow {
            label: "Fileiras à mostra"
            section: "Ilha"
            keywords: "janelas apps rolagem linhas"
            available: tab.shellValue("apps.layout", "row") === "row"
            Stepper {
                value: tab.shellValue("apps.rows", 2)
                step: 1
                from: 1
                to: 6
                unit: ""
                onChanged: value => Config.setValue("shell", "apps.rows", value)
            }
        }
        SettingRow {
            label: "Janelas por fileira"
            section: "Ilha"
            keywords: "apps rolagem itens colunas linha"
            available: tab.shellValue("apps.layout", "row") === "row"
            Stepper {
                value: tab.shellValue("apps.perRow", 0)
                step: 1
                from: 0
                to: 16
                unit: ""
                zeroText: "Auto"
                onChanged: value => Config.setValue("shell", "apps.perRow", value)
            }
        }
        SettingRow {
            label: "Janelas só com ícones"
            section: "Ilha"
            keywords: "apps compacto título"
            Toggle {
                checked: tab.shellValue("apps.iconsOnly", false)
                onToggled: value => Config.setValue("shell", "apps.iconsOnly", value)
            }
        }
        SettingRow {
            label: "Tama-chan"
            section: "Aparência"
            keywords: "mascote alma"
            Toggle {
                checked: tab.shellValue("mascot.enabled", false)
                onToggled: value => Config.setValue("shell", "mascot.enabled", value)
            }
        }
        SettingRow {
            label: "Tamanho da Tama-chan"
            section: "Aparência"
            Stepper {
                // Valores antigos (até 160) caem na faixa nova, como na ilha.
                value: Math.max(28, Math.min(48, tab.shellValue("mascot.size", 36)))
                step: 4
                from: 28
                to: 48
                onChanged: value => Config.setValue("shell", "mascot.size", value)
            }
        }
        SettingRow {
            label: "Estilo da ilha"
            section: "Aparência"
            keywords: "notch flutuante pílula solta windows island aro"
            Segmented {
                options: [{ label: "Presa à moldura", value: "notch" }, { label: "Flutuante", value: "floating" }]
                current: tab.shellValue("island.style", "notch")
                onPicked: value => Config.setValue("shell", "island.style", value)
            }
        }
        SettingRow {
            id: rimRow
            readonly property bool floating: tab.shellValue("island.style", "notch") === "floating"
            // Um traço, cinza, os degradês prontos (tokens.rimPresets) ou duas
            // cores próprias (island.rim.color: ["#..", "#.."] no shell.json).
            readonly property var choices: ["hairline", "gray"].concat(Object.keys(tab.tokens.rimPresets || {}))
            readonly property var names: ({ hairline: "Traço", gray: "Cinza", apple: "Apple Intelligence", aurora: "Aurora",
                                            sunset: "Sunset", ocean: "Ocean", claude: "Claude", neon: "Neon", mono: "Mono" })
            readonly property var current: tab.shellValue("island.rim.color", "hairline")
            label: "Aro"
            section: "Aparência"
            keywords: "aro borda degradê gradiente cor apple aurora sunset ocean claude neon mono"
            available: floating
            Row {
                spacing: 6
                Repeater {
                    model: rimRow.choices
                    delegate: Rectangle {
                        required property string modelData
                        readonly property var colors: modelData === "hairline" ? [Qt.alpha(tab.text.primary, 0.35)]
                                                    : modelData === "gray" ? ["#6b6b78"]
                                                    : tab.tokens.rimPresets[modelData]
                        readonly property bool on: rimRow.current === modelData
                        width: 22
                        height: 22
                        radius: 11
                        color: "transparent"
                        border.width: on ? 2 : 0
                        border.color: tab.text.primary
                        // O disco mostra as cores do aro em degradê.
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: parent.on ? 4 : 2
                            radius: width / 2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: colors[0] }
                                GradientStop { position: 0.5; color: colors[Math.min(1, colors.length - 1)] }
                                GradientStop { position: 1; color: colors[colors.length - 1] }
                            }
                        }
                        MouseArea {
                            id: rimArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.setValue("shell", "island.rim.color", parent.modelData)
                        }
                        IconTip { text: rimRow.names[modelData] || modelData; hovered: rimArea.containsMouse; tokens: tab.tokens }
                    }
                }
            }
        }
        SettingRow {
            label: "Espessura do aro"
            section: "Aparência"
            keywords: "aro borda fino médio grosso"
            available: tab.shellValue("island.style", "notch") === "floating"
            Segmented {
                options: [{ label: "Fino", value: "thin" }, { label: "Médio", value: "medium" }, { label: "Grosso", value: "thick" }]
                current: tab.shellValue("island.rim.width", "thin")
                onPicked: value => Config.setValue("shell", "island.rim.width", value)
            }
        }
        SettingRow {
            label: "Degradê girando"
            section: "Aparência"
            keywords: "aro animação girar movimento"
            available: tab.shellValue("island.style", "notch") === "floating"
            Toggle {
                checked: tab.shellValue("island.rim.animated", true)
                onToggled: value => Config.setValue("shell", "island.rim.animated", value)
            }
        }
        SettingRow {
            label: "Brilho do aro"
            section: "Aparência"
            keywords: "aro glow brilho halo"
            available: tab.shellValue("island.style", "notch") === "floating"
            Toggle {
                checked: tab.shellValue("island.rim.glow", false)
                onToggled: value => Config.setValue("shell", "island.rim.glow", value)
            }
        }
        SettingRow {
            label: "Cor de destaque"
            section: "Aparência"
            keywords: "tema cor acento branco vermelho azul roxo verde"
            Row {
                spacing: 8
                Repeater {
                    model: ["branco", "vermelho", "azul", "roxo", "verde"]
                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool on: tab.shellValue("mascot.theme", "branco") === modelData
                        width: 22
                        height: 22
                        radius: 11
                        color: tab.tokens.themes[modelData].accent
                        border.width: on ? 2 : 0
                        border.color: tab.text.primary
                        MouseArea {
                            anchors.fill: parent
                            onClicked: Config.setValue("shell", "mascot.theme", parent.modelData)
                        }
                    }
                }
            }
        }
        SettingRow {
            label: "Moldura nos lados"
            section: "Aparência"
            keywords: "moldura borda lados cima baixo esquerda direita esconder"
            // Cada lado liga e desliga; sem moldura num lado, as janelas
            // maximizadas vão até a borda ali.
            Row {
                spacing: 4
                Repeater {
                    model: [{ side: "top", label: "Cima" }, { side: "bottom", label: "Baixo" },
                            { side: "left", label: "Esquerda" }, { side: "right", label: "Direita" }]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool on: tab.shellValue("frame.sides." + modelData.side, true) !== false
                        width: sideLabel.implicitWidth + 24
                        height: 28
                        radius: 14
                        color: on ? Qt.alpha(tab.text.accent, 0.18)
                                  : (sideArea.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : Qt.alpha(tab.text.primary, 0.03))
                        Text {
                            id: sideLabel
                            anchors.centerIn: parent
                            text: parent.modelData.label
                            color: parent.on ? tab.text.accent : tab.text.secondary
                            font.pixelSize: 12
                            font.weight: parent.on ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            id: sideArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.setValue("shell", "frame.sides." + parent.modelData.side, !parent.on)
                        }
                    }
                }
            }
        }
        SettingRow {
            label: "Espessura da moldura"
            section: "Aparência"
            Stepper {
                value: tab.tokens.frame.thickness
                onChanged: value => Config.setValue("tokens", "frame.thickness", value)
            }
        }
        SettingRow {
            label: "Transparência"
            section: "Aparência"
            keywords: "opacidade"
            Stepper {
                value: Math.round((1 - (tab.tokens.frame.opacity === undefined ? 1 : tab.tokens.frame.opacity)) * 100)
                step: 2
                to: 70
                unit: "%"
                onChanged: value => Config.setValue("tokens", "frame.opacity", Math.round(100 - value) / 100)
            }
        }
        SettingRow {
            label: "Raio dos cantos"
            section: "Aparência"
            keywords: "arredondado borda"
            Stepper {
                value: tab.tokens.frame.radius
                step: 5
                to: 60
                onChanged: value => Config.setValue("tokens", "frame.radius", value)
            }
        }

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
