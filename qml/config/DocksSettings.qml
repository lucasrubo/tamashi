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
        id: docksRow
        label: qsTr("Docks")
        section: sec.key
        keywords: "dock docks barra tarefas janelas ligar desligar"
        Toggle {
            checked: Docks.enabled
            onToggled: value => Docks.setEnabled(value)
        }
    }
    // Uma aba por dock (a das janelas com o ícone da visão de tarefas), + cria
    // outra; o × da aba escolhida apaga. As opções abaixo são da aba escolhida.
    SettingRow {
        label: ""
        section: sec.key
        keywords: "dock docks suas lista abas nova apagar"
        available: Docks.enabled
        Flow {
            width: sec.tab.listWidth
            spacing: 4
            Repeater {
                model: Docks.list.filter(d => d)
                delegate: Rectangle {
                    id: dockTab
                    required property var modelData
                    readonly property bool on: modelData.id === sec.dockId
                    readonly property bool canRemove: on && Docks.list.length > 1
                    width: tabRow.implicitWidth + 24
                    height: 30
                    radius: 15
                    color: on ? Qt.alpha(sec.text.accent, 0.18)
                       : tabArea.containsMouse ? Qt.alpha(sec.text.primary, 0.07) : Qt.alpha(sec.text.primary, 0.03)
                    border.width: on ? 1 : 0
                    border.color: Qt.alpha(sec.text.accent, 0.45)
                    MouseArea {
                        id: tabArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sec.selectedId = dockTab.modelData.id
                    }
                    Row {
                        id: tabRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            visible: dockTab.modelData.id === Docks.windowsDock
                            anchors.verticalCenter: parent.verticalCenter
                            text: ""
                            font.family: "Segoe Fluent Icons"
                            font.pixelSize: 11
                            color: dockTab.on ? sec.text.accent : sec.text.secondary
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetRegistry.dockName(dockTab.modelData)
                            color: dockTab.on ? sec.text.accent : sec.text.primary
                            font.pixelSize: 12
                            font.weight: dockTab.on ? Font.DemiBold : Font.Normal
                        }
                        Rectangle {
                            visible: dockTab.canRemove
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18
                            height: 18
                            radius: 9
                            color: removeArea.containsMouse ? Qt.alpha(sec.text.primary, 0.14) : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                color: removeArea.containsMouse ? sec.text.primary : sec.text.secondary
                                font.pixelSize: 9
                            }
                            MouseArea {
                                id: removeArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const id = sec.dockId
                                    sec.selectedId = ""
                                    Qt.callLater(() => Docks.remove(id))
                                }
                            }
                        }
                    }
                }
            }
            // Nova: na mesma borda e tela da escolhida, no quarto mais longe dela
            // (como no menu da dock), para não nascer em cima.
            Rectangle {
                width: 30
                height: 30
                radius: 15
                color: addArea.containsMouse ? Qt.alpha(sec.text.accent, 0.3) : Qt.alpha(sec.text.accent, 0.12)
                Text {
                    anchors.centerIn: parent
                    text: ""
                    font.family: "Segoe Fluent Icons"
                    font.pixelSize: 11
                    color: sec.text.accent
                }
                IconTip { anchors.fill: parent; text: qsTr("Nova dock"); hovered: addArea.containsMouse; tokens: Config.tokens }
                MouseArea {
                    id: addArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const d = sec.dock
                        const o = d.offset === undefined ? 0.5 : d.offset
                        const init = { edge: d.edge || "bottom", screen: d.screen || "",
                                       offset: Math.abs(0.25 - o) >= Math.abs(0.75 - o) ? 0.25 : 0.75 }
                        Qt.callLater(() => { sec.selectedId = Docks.add(init) })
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
                text: sec.dock.name ? WidgetRegistry.dockName(sec.dock) : ""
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
                Keys.onEscapePressed: { text = Qt.binding(() => sec.dock.name ? WidgetRegistry.dockName(sec.dock) : ""); focus = false; sec.tab.editingField = false }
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
        // Mini tela, como a Posição da ilha: clica na borda onde a dock mora
        // (nas laterais o traço fica em pé, como a dock).
        Rectangle {
            width: 3 * 26 + 8
            height: 3 * 18 + 8
            radius: 8
            color: Qt.alpha(sec.text.primary, 0.04)
            border.width: 1
            border.color: Qt.alpha(sec.text.primary, 0.12)
            Grid {
                anchors.centerIn: parent
                columns: 3
                Repeater {
                    model: ["", "top", "", "left", "", "right", "", "bottom", ""]
                    delegate: Item {
                        required property string modelData
                        readonly property bool on: modelData === (sec.dock.edge || "bottom")
                        readonly property bool side: modelData === "left" || modelData === "right"
                        width: 26
                        height: 18
                        // Cantos e meio vazios, mas ocupando a casa: o Grid pula
                        // itens invisíveis e desalinharia a mini tela.
                        readonly property bool slot: modelData !== ""
                        Rectangle {
                            visible: parent.slot
                            anchors.centerIn: parent
                            readonly property real major: parent.on ? 14 : 8
                            readonly property real minor: parent.on ? 8 : 6
                            width: parent.side ? minor : major
                            height: parent.side ? major : minor
                            radius: Math.min(width, height) / 2
                            color: parent.on ? sec.text.accent
                                 : (edgeArea.containsMouse ? Qt.alpha(sec.text.primary, 0.5) : Qt.alpha(sec.text.primary, 0.2))
                        }
                        MouseArea {
                            id: edgeArea
                            anchors.fill: parent
                            enabled: parent.slot
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sec.setField("edge", parent.modelData)
                        }
                    }
                }
            }
        }
    }
    SettingRow {
        label: qsTr("Encaixe")
        section: sec.key
        keywords: "dock presa solta colada flutuante"
        available: Docks.enabled
        Choice {
            options: [{ label: qsTr("Presa"), value: "glued" }, { label: qsTr("Solta"), value: "floating" }]
            current: sec.dock.attach || "glued"
            onPicked: value => sec.setField("attach", value)
        }
    }
    SettingRow {
        label: qsTr("Mostrar apps")
        section: sec.key
        disabledReason: sec.isWindowsDock ? qsTr("A dock das janelas sempre mostra os apps. Para tirar, escolha outra como \"Dock das janelas\".") : ""
        keywords: "dock apps aplicativos widgets só ações rápidas"
        available: Docks.enabled
        // Desligado: dock só de widgets. A dock das janelas sempre mostra os apps.
        Toggle {
            checked: sec.isWindowsDock || sec.dock.apps !== false
            onToggled: value => sec.setField("apps", value)
        }
    }
    SettingRow {
        label: qsTr("Agrupar janelas do mesmo app")
        section: sec.key
        keywords: "dock agrupar programa janelas juntar combinar abas"
        available: Docks.enabled && (sec.isWindowsDock || sec.dock.apps !== false)
        Toggle {
            checked: sec.dock.group === true
            onToggled: value => sec.setField("group", value)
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
        Choice {
            options: [{ label: qsTr("Sempre aberta"), value: "always" },
                      { label: qsTr("Esconder sempre"), value: "autohide" },
                      { label: qsTr("Esconder com janela maximizada"), value: "maximized" }]
            current: sec.dock.behavior || "maximized"
            onPicked: value => sec.setField("behavior", value)
        }
    }
    SettingRow {
        label: qsTr("Estilo")
        section: sec.key
        keywords: "dock estilo moldura escuro claro vidro cor"
        available: Docks.enabled
        Choice {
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
        Choice {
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
        Choice {
            options: [{ label: qsTr("Pequeno"), value: 32 }, { label: qsTr("Médio"), value: 40 },
                      { label: qsTr("Grande"), value: 48 }]
            current: sec.dock.iconSize || 40
            onPicked: value => sec.setField("iconSize", value)
        }
    }
    // Uma cópia da dock em cada monitor, cada uma com as janelas que estão
    // nele; os fixados aparecem em todas.
    SettingRow {
        label: qsTr("Em todas as telas")
        section: sec.key
        keywords: "dock telas monitores todos vários segunda tela cópia"
        available: Docks.enabled && sec.screenOptions.length > 2
        Toggle {
            checked: sec.dock.allScreens === true
            onToggled: value => sec.setField("allScreens", value)
        }
    }
    SettingRow {
        label: qsTr("Janelas em cada tela")
        section: sec.key
        keywords: "dock telas monitores janelas abertas naquela tela todas"
        available: Docks.enabled && sec.screenOptions.length > 2 && sec.dock.allScreens === true
        Choice {
            options: [{ label: qsTr("As daquela tela"), value: "screen" }, { label: qsTr("Todas"), value: "all" }]
            current: sec.dock.screenApps || "screen"
            onPicked: value => sec.setField("screenApps", value)
        }
    }
    SettingRow {
        label: qsTr("Tela")
        section: sec.key
        keywords: "dock tela monitor principal segunda"
        available: Docks.enabled && sec.screenOptions.length > 2 && sec.dock.allScreens !== true
        Choice {
            options: sec.screenOptions
            current: sec.dock.screen || ""
            onPicked: value => sec.setField("screen", value)
        }
    }
    SettingNote {
        target: docksRow
        section: sec.key
        text: Docks.enabled
            ? qsTr("As mesmas opções ficam no botão direito no fundo de cada dock. Presa e sempre aberta, "
                   + "a dock reserva a borda (com o Tamashi assumindo a barra do Windows): as janelas "
                   + "maximizadas terminam antes dela.")
            : qsTr("Ligadas, as docks mostram as janelas abertas e os apps fixados nas bordas da tela, "
                   + "e a aba Apps sai da ilha (o Win+Tab continua abrindo a visão das janelas).")
    }
}
