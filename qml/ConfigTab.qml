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

    readonly property var sections: ["Ilha", "Teclado", "Sistema", "Moldura"]
    // Abas só com ícone (Config > Ilha): as seções também viram ícone.
    readonly property bool iconTabs: shellValue("island.iconTabs", false)
    readonly property var sectionGlyphs: ({
        "Ilha": "\uE7F4",
        "Teclado": "\uE765",
        "Sistema": "\uE770",
        "Moldura": "\uE790"
    })
    property string section: "Ilha"

    // Altura máxima que a ilha consegue dar (Island.maxContentHeight): a
    // lista passa disso e rola.
    property real maxHeight: 100000
    readonly property real listHeight: Math.min(column.implicitHeight, Math.max(120, maxHeight - sectionBar.height - 10))
    implicitHeight: sectionBar.height + 10 + listHeight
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
        signal changed(int value)
        spacing: 8
        StepButton { glyph: "−"; onPressed: stepper.changed(Math.max(stepper.from, stepper.value - stepper.step)) }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            horizontalAlignment: Text.AlignHCenter
            text: stepper.value + stepper.unit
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
    readonly property bool wantsKeyboard: feedbackOpen && Feedback.state !== "sent"
    function focusInput() { feedbackInput.forceActiveFocus() }
    onSectionChanged: feedbackOpen = false

    component SettingRow: Item {
        id: settingRow
        required property string label
        // Seção da aba onde a opção aparece.
        required property string section
        // Com o feedback aberto, o Sistema mostra só ele: a lista inteira mais
        // o texto passava da altura da ilha e o botão Enviar era cortado.
        visible: section === tab.section && !(tab.feedbackOpen && label !== "Enviar feedback")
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
        Item {
            id: holder
            x: tab.compact ? 0 : parent.width - width
            y: tab.compact ? 22 : (parent.height - height) / 2
            width: childrenRect.width
            height: childrenRect.height
        }
    }

    // Seções da Config, no mesmo estilo das abas da ilha.
    Row {
        id: sectionBar
        z: 2 // a dica passa por cima da lista
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4
        Repeater {
            model: tab.sections
            delegate: Rectangle {
                required property string modelData
                readonly property bool on: modelData === tab.section
                width: tab.iconTabs ? 34 : sectionLabel.implicitWidth + 22
                height: 26
                radius: 13
                color: on ? Qt.alpha(tab.text.accent, 0.18)
                          : (sectionArea.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : "transparent")
                border.width: 1
                border.color: on ? Qt.alpha(tab.text.accent, 0.4) : Qt.alpha(tab.text.primary, 0.08)
                Text {
                    id: sectionLabel
                    anchors.centerIn: parent
                    text: tab.iconTabs ? tab.sectionGlyphs[modelData] : modelData
                    color: parent.on ? tab.text.accent : tab.text.secondary
                    font.family: tab.iconTabs ? "Segoe Fluent Icons" : Qt.application.font.family
                    font.pixelSize: tab.iconTabs ? 13 : 12
                    font.weight: parent.on ? Font.DemiBold : Font.Normal
                }
                IconTip {
                    text: tab.iconTabs ? modelData : ""
                    hovered: sectionArea.containsMouse
                    tokens: tab.tokens
                }
                MouseArea {
                    id: sectionArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: tab.section = parent.modelData
                }
            }
        }
    }

    // Opções numa área com rolagem: na seção cheia (Ilha) ou com a ilha
    // baixa, o fim da lista era cortado.
    Flickable {
        id: flick
        anchors.top: sectionBar.bottom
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

        SettingRow {
            label: "Posição da ilha"
            section: "Ilha"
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
            Segmented {
                options: [{ label: "Abre a ilha", value: "island" }, { label: "Do Windows", value: "windows" }]
                current: tab.shellValue("hotkeys.winTab", "island")
                onPicked: value => Config.setValue("shell", "hotkeys.winTab", value)
            }
        }
        SettingRow {
            label: "Tecla Windows"
            section: "Teclado"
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
            visible: reserves && section === tab.section && !tab.feedbackOpen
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
            section: "Sistema"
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
            visible: tab.section === "Sistema" && tab.feedbackOpen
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
        SettingRow {
            label: "Reiniciar o Tamashi"
            section: "Sistema"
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
            section: "Sistema"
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
            Segmented {
                options: [{ label: "Hover", value: "hover" }, { label: "Clique", value: "click" }]
                current: tab.shellValue("island.mode", "hover")
                onPicked: value => Config.setValue("shell", "island.mode", value)
            }
        }
        SettingRow {
            label: "Ilha recolhida"
            section: "Ilha"
            Segmented {
                options: [{ label: "Ponto", value: "dot" }, { label: "Hora", value: "clock" }]
                current: tab.shellValue("island.collapsed", "dot")
                onPicked: value => Config.setValue("shell", "island.collapsed", value)
            }
        }
        SettingRow {
            label: "Abas só com ícones"
            section: "Ilha"
            Toggle {
                checked: tab.shellValue("island.iconTabs", false)
                onToggled: value => Config.setValue("shell", "island.iconTabs", value)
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
            section: "Ilha"
            Toggle {
                checked: tab.shellValue("notifications.enabled", true)
                onToggled: value => Config.setValue("shell", "notifications.enabled", value)
            }
        }
        SettingRow {
            label: "Janelas abertas"
            section: "Ilha"
            Segmented {
                options: [{ label: "Grade", value: "grid" }, { label: "Rolagem", value: "row" }]
                current: tab.shellValue("apps.layout", "row")
                onPicked: value => Config.setValue("shell", "apps.layout", value)
            }
        }
        SettingRow {
            label: "Tama-chan"
            section: "Ilha"
            Toggle {
                checked: tab.shellValue("mascot.enabled", false)
                onToggled: value => Config.setValue("shell", "mascot.enabled", value)
            }
        }
        SettingRow {
            label: "Tamanho da Tama-chan"
            section: "Ilha"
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
            label: "Cor de destaque"
            section: "Ilha"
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
            label: "Espessura da moldura"
            section: "Moldura"
            Stepper {
                value: tab.tokens.frame.thickness
                onChanged: value => Config.setValue("tokens", "frame.thickness", value)
            }
        }
        SettingRow {
            label: "Transparência"
            section: "Moldura"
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
            section: "Moldura"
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
