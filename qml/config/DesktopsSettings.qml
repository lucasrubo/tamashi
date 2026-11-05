import QtQuick
import Tamashi

// Config > Funcionalidades > Áreas de trabalho: o painel das áreas
// virtuais do Windows, na ilha (aba) ou num lugar da borda.
ConfigSection {
    id: sec

    // Onde mora, pelo mesmo registro do Organizar widgets: na ilha (aba),
    // num lugar da borda, numa dock ou desligado.
    readonly property var place: WidgetRegistry.placeOf("desktops")
    readonly property bool shown: place.where !== "off"
    // Lugar da borda onde está ("" = na ilha, numa dock ou desligado).
    readonly property string spot: place.where === "edge" ? place.spot : ""
    readonly property string dockName: {
        if (place.where !== "dock")
            return ""
        const d = WidgetRegistry.dockList.find(x => x && x.id === place.dock)
        return d ? WidgetRegistry.dockName(d) : place.dock
    }
    // Num lugar da borda ou, com "", na ilha (sai da dock, se estava numa).
    function placeAt(to) {
        if (to === "")
            WidgetRegistry.moveTo("desktops", "island")
        else
            WidgetRegistry.moveTo("desktops", "edge", { spot: to, screen: "" })
    }
    function show(on) {
        if (on)
            WidgetRegistry.moveTo("desktops", "island")
        else
            WidgetRegistry.turnOff("desktops")
    }
    SettingRow {
        id: showRow
        label: qsTr("Mostrar áreas de trabalho")
        section: "Funcionalidades · Áreas de trabalho"
        keywords: "área de trabalho virtual desktops visão de tarefas trocar nova"
        Toggle {
            checked: sec.shown
            onToggled: value => sec.show(value)
        }
    }
    SettingRow {
        id: whereRow
        label: qsTr("Onde")
        section: "Funcionalidades · Áreas de trabalho"
        keywords: "área de trabalho lugar borda canto ilha aba widget"
        available: sec.shown
        // Mini tela: o meio é a ilha (uma aba); as bordas e os cantos, um
        // lugar da borda da tela.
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
                    model: ["top-left", "top", "top-right", "left", "", "right",
                            "bottom-left", "bottom", "bottom-right"]
                    delegate: Item {
                        required property string modelData
                        readonly property bool island: modelData === ""
                        // O lugar da ilha e os cobertos por uma dock não recebem o painel.
                        readonly property bool blocked: !island && (modelData === WidgetRegistry.islandPosition
                                                                    || WidgetRegistry.spotBlocked(modelData, ""))
                        readonly property bool on: island ? sec.place.where === "island" : modelData === sec.spot
                        width: 26
                        height: 18
                        Rectangle {
                            visible: !parent.blocked
                            anchors.centerIn: parent
                            width: parent.on ? 14 : parent.island ? 12 : 8
                            height: parent.on ? 8 : 6
                            radius: height / 2
                            color: parent.on ? sec.text.accent
                                 : (spotArea.containsMouse ? Qt.alpha(sec.text.primary, 0.5)
                                                           : Qt.alpha(sec.text.primary, parent.island ? 0.35 : 0.2))
                        }
                        MouseArea {
                            id: spotArea
                            anchors.fill: parent
                            enabled: !parent.blocked
                            hoverEnabled: true
                            onClicked: sec.placeAt(parent.modelData)
                        }
                        IconTip {
                            text: parent.island ? qsTr("Na ilha") : ""
                            hovered: spotArea.containsMouse && parent.island
                            tokens: Config.tokens
                        }
                    }
                }
            }
        }
    }
    SettingNote {
        target: whereRow
        section: "Funcionalidades · Áreas de trabalho"
        shownWhen: sec.dockName !== "" && !sec.tab.filtering && sec.tab.section === section
        text: qsTr("Agora está na dock \"%1\". Clicar na mini tela tira de lá.").arg(sec.dockName)
        color: sec.text.accent
    }
    SettingNote {
        target: showRow
        section: "Funcionalidades · Áreas de trabalho"
        text: qsTr("As áreas são as do Windows (Win+Tab): clicar numa troca, o + cria outra. "
            + "O meio da mini tela é a ilha; o resto, um lugar da borda. Na borda, o traço mostra o número da área atual.")
    }
}
