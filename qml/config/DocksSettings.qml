pragma ComponentBehavior: Bound

import QtQuick
import Tamashi

// Config > Funcionalidades > Docks: liga as docks, lista as que existem (nova, apagar) e
// as opções da escolhida, as mesmas do menu do fundo dela. Toda gravação passa pelo Docks;
// cada uma refaz Docks.list (e as linhas daqui), então vai depois do clique (Qt.callLater).
ConfigSection {
    id: sec

    readonly property string key: "Funcionalidades · Docks"
    // Dock escolhida na lista; sumiu (apagada) ou nenhuma: a das janelas, senão a primeira.
    property string selectedId: ""
    readonly property var dock: Docks.list.find(d => d && d.id === selectedId)
                                || Docks.list.find(d => d && d.id === Docks.windowsDock)
                                || Docks.list[0] || ({})
    readonly property string dockId: dock.id || ""
    readonly property bool isWindowsDock: dockId !== "" && dockId === Docks.windowsDock

    function setField(field, value) {
        const id = dockId
        if (id !== "")
            Qt.callLater(() => Docks.set(id, field, value))
    }

    // Telas da esquerda para a direita (como no menu da dock); "" = a principal (a que for).
    readonly property var screenOptions: {
        const list = Qt.application.screens.filter(s => s).sort((a, b) => a.virtualX - b.virtualX || a.virtualY - b.virtualY)
        return [{ label: qsTr("Principal"), value: "" }].concat(list.map((sc, i) => ({
            value: sc.name,
            label: sc.name === Shell.primaryScreen ? qsTr("Tela %1 (principal)").arg(i + 1) : qsTr("Tela %1").arg(i + 1)
        })))
    }

    SettingRow {
        label: qsTr("Docks")
        section: sec.key
        keywords: "dock docks barra tarefas janelas ligar desligar"
        Toggle {
            checked: Docks.enabled
            onToggled: value => Docks.setEnabled(value)
        }
    }
    SettingRow {
        label: qsTr("Suas docks")
        section: sec.key
        keywords: "dock docks lista nova apagar"
        available: Docks.enabled
        Column {
            spacing: 4
            Repeater {
                model: Docks.list
                delegate: Rectangle {
                    id: dockRow
                    required property var modelData
                    readonly property bool on: modelData.id === sec.dockId
                    width: 220
                    height: 28
                    radius: 14
                    color: on ? Qt.alpha(sec.text.accent, 0.18)
                       : rowArea.containsMouse ? Qt.alpha(sec.text.primary, 0.07) : Qt.alpha(sec.text.primary, 0.03)
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.right: badge.visible ? badge.left : parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: dockRow.modelData.name || qsTr("Dock")
                        elide: Text.ElideRight
                        color: dockRow.on ? sec.text.accent : sec.text.primary
                        font.pixelSize: 12
                        font.weight: dockRow.on ? Font.DemiBold : Font.Normal
                    }
                    // A dock das janelas.
                    Rectangle {
                        id: badge
                        visible: dockRow.modelData.id === Docks.windowsDock
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        width: badgeText.implicitWidth + 14
                        height: 18
                        radius: 9
                        color: Qt.alpha(sec.text.accent, 0.2)
                        Text {
                            id: badgeText
                            anchors.centerIn: parent
                            text: qsTr("Janelas")
                            color: sec.text.accent
                            font.pixelSize: 10
                        }
                    }
                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sec.selectedId = dockRow.modelData.id
                    }
                }
            }
            Row {
                spacing: 6
                PillButton {
                    label: qsTr("Nova dock")
                    accent: true
                    // Na mesma borda e tela da escolhida, no quarto mais longe dela (como no
                    // menu da dock), para não nascer em cima.
                    onClicked: {
                        const d = sec.dock
                        const o = d.offset === undefined ? 0.5 : d.offset
                        const init = { edge: d.edge || "bottom", screen: d.screen || "",
                                       offset: Math.abs(0.25 - o) >= Math.abs(0.75 - o) ? 0.25 : 0.75 }
                        Qt.callLater(() => { sec.selectedId = Docks.add(init) })
                    }
                }
                PillButton {
                    label: qsTr("Apagar")
                    enabled: Docks.list.length > 1
                    onClicked: {
                        const id = sec.dockId
                        sec.selectedId = ""
                        Qt.callLater(() => Docks.remove(id))
                    }
                }
            }
        }
    }
    SettingRow {
        label: qsTr("Nome")
        section: sec.key
        keywords: "dock nome renomear"
        available: Docks.enabled
        Rectangle {
            width: 220
            height: 28
            radius: 14
            color: Qt.alpha(sec.text.primary, 0.05)
            border.width: 1
            border.color: nameInput.activeFocus ? Qt.alpha(sec.text.accent, 0.5) : Qt.alpha(sec.text.primary, 0.08)
            TextInput {
                id: nameInput
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                verticalAlignment: TextInput.AlignVCenter
                text: sec.dock.name || ""
                color: sec.text.primary
                selectionColor: Qt.alpha(sec.text.accent, 0.4)
                font.pixelSize: 12
                clip: true
                selectByMouse: true
                maximumLength: 40
                // Enter grava; Esc desiste.
                onAccepted: {
                    if (text.trim() !== "")
                        sec.setField("name", text.trim())
                    focus = false
                    sec.tab.editingField = false
                }
                Keys.onEscapePressed: { text = Qt.binding(() => sec.dock.name || ""); focus = false; sec.tab.editingField = false }
            }
            // Até o clique a ilha não aceita teclado: pede como na pesquisa.
            MouseArea {
                anchors.fill: parent
                enabled: !nameInput.activeFocus
                cursorShape: Qt.IBeamCursor
                onClicked: {
                    sec.tab.fieldItem = nameInput
                    sec.tab.editingField = true
                    nameInput.forceActiveFocus()
                }
            }
        }
    }
    SettingRow {
        label: qsTr("Dock das janelas")
        section: sec.key
        keywords: "dock janelas abertas principal"
        available: Docks.enabled
        PillButton {
            label: sec.isWindowsDock ? qsTr("É esta") : qsTr("Usar esta")
            on: sec.isWindowsDock
            enabled: !sec.isWindowsDock
            onClicked: {
                const id = sec.dockId
                Qt.callLater(() => Docks.setWindowsDock(id))
            }
        }
    }
    SettingRow {
        label: qsTr("Borda")
        section: sec.key
        keywords: "dock borda lado posição cima baixo esquerda direita"
        available: Docks.enabled
        Segmented {
            options: [{ label: qsTr("Em cima"), value: "top" }, { label: qsTr("Embaixo"), value: "bottom" },
                      { label: qsTr("Esquerda"), value: "left" }, { label: qsTr("Direita"), value: "right" }]
            current: sec.dock.edge || "bottom"
            onPicked: value => sec.setField("edge", value)
        }
    }
    SettingRow {
        label: qsTr("Encaixe")
        section: sec.key
        keywords: "dock presa solta colada flutuante"
        available: Docks.enabled
        Segmented {
            options: [{ label: qsTr("Presa"), value: "glued" }, { label: qsTr("Solta"), value: "floating" }]
            current: sec.dock.attach || "glued"
            onPicked: value => sec.setField("attach", value)
        }
    }
    SettingRow {
        label: qsTr("Mostrar apps")
        section: sec.key
        keywords: "dock apps aplicativos widgets só ações rápidas"
        available: Docks.enabled
        // Desligado: dock só de widgets. A dock das janelas sempre mostra os apps.
        Toggle {
            checked: sec.isWindowsDock || sec.dock.apps !== false
            enabled: !sec.isWindowsDock
            opacity: enabled ? 1 : 0.45
            onToggled: value => sec.setField("apps", value)
        }
    }
    SettingRow {
        label: qsTr("Travar posição")
        section: sec.key
        keywords: "dock travar trava posição mover arrastar fixa"
        available: Docks.enabled
        Toggle {
            checked: sec.dock.locked === true
            onToggled: value => sec.setField("locked", value)
        }
    }
    SettingRow {
        label: qsTr("Comportamento")
        section: sec.key
        keywords: "dock esconder sempre aberta maximizada autohide reservar"
        available: Docks.enabled
        // Uma embaixo da outra: lado a lado passava da largura da lista.
        Column {
            spacing: 4
            Repeater {
                model: [{ label: qsTr("Sempre aberta"), value: "always" },
                        { label: qsTr("Esconder sempre"), value: "autohide" },
                        { label: qsTr("Esconder com janela maximizada"), value: "maximized" }]
                delegate: PillButton {
                    required property var modelData
                    label: modelData.label
                    on: modelData.value === (sec.dock.behavior || "maximized")
                    onClicked: sec.setField("behavior", modelData.value)
                }
            }
        }
    }
    SettingRow {
        label: qsTr("Estilo")
        section: sec.key
        keywords: "dock estilo moldura escuro claro vidro cor"
        available: Docks.enabled
        Segmented {
            options: [{ label: qsTr("Moldura"), value: "frame" }, { label: qsTr("Escuro"), value: "dark" },
                      { label: qsTr("Claro"), value: "light" }, { label: qsTr("Vidro"), value: "glass" }]
            current: sec.dock.style || "frame"
            onPicked: value => sec.setField("style", value)
        }
    }
    SettingRow {
        label: qsTr("Forma")
        section: sec.key
        keywords: "dock forma pílula borda inteira"
        available: Docks.enabled
        Segmented {
            options: [{ label: qsTr("Pílula"), value: "pill" }, { label: qsTr("Borda inteira"), value: "full" }]
            current: sec.dock.shape || "pill"
            onPicked: value => sec.setField("shape", value)
        }
    }
    SettingRow {
        label: qsTr("Tamanho dos ícones")
        section: sec.key
        keywords: "dock ícones tamanho pequeno médio grande"
        available: Docks.enabled
        Segmented {
            options: [{ label: qsTr("Pequeno"), value: 32 }, { label: qsTr("Médio"), value: 40 },
                      { label: qsTr("Grande"), value: 48 }]
            current: sec.dock.iconSize || 40
            onPicked: value => sec.setField("iconSize", value)
        }
    }
    SettingRow {
        label: qsTr("Tela")
        section: sec.key
        keywords: "dock tela monitor principal segunda"
        available: Docks.enabled && sec.screenOptions.length > 2
        Segmented {
            options: sec.screenOptions
            current: sec.dock.screen || ""
            onPicked: value => sec.setField("screen", value)
        }
    }
    SettingNote {
        section: sec.key
        text: Docks.enabled
            ? qsTr("As mesmas opções ficam no botão direito no fundo de cada dock. Presa e sempre aberta, "
                   + "a dock reserva a borda (com o Tamashi assumindo a barra do Windows): as janelas "
                   + "maximizadas terminam antes dela.")
            : qsTr("Ligadas, as docks mostram as janelas abertas e os apps fixados nas bordas da tela, "
                   + "e a aba Apps sai da ilha (o Win+Tab continua abrindo a visão das janelas).")
    }
}
