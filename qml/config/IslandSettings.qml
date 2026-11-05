import QtQuick
import Tamashi

// Config > Funcionalidades > Ilha: onde ela mora, como abre e como mostra
// as janelas.
ConfigSection {
    id: sec
    // Docks ligadas e sem a aba Apps de volta: as janelas moram na dock e o
    // Win+Tab/Alt+Tab também é dela, então as opções das janelas da ilha não valem.
    readonly property string appsInDock: Docks.enabled && sec.value("island.appsTab", false) !== true
        ? qsTr("As janelas estão na dock. Ligue \"Mostrar a aba Apps na ilha\" para usar aqui; a dock tem as opções dela em Docks.")
        : ""

    SettingRow {
        label: qsTr("Posição da ilha")
        section: "Funcionalidades · Ilha"
        keywords: "lugar borda canto topo cima baixo esquerda direita lateral"
        // Mini tela: clica na borda ou no canto onde a ilha deve morar.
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
                        readonly property bool on: modelData === sec.value("island.position", sec.value("island.edge", "top"))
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
                            color: parent.on ? sec.text.accent
                                 : (posArea.containsMouse ? Qt.alpha(sec.text.primary, 0.5) : Qt.alpha(sec.text.primary, 0.2))
                        }
                        MouseArea {
                            id: posArea
                            anchors.fill: parent
                            enabled: parent.slot
                            hoverEnabled: true
                            onClicked: sec.set("island.position", parent.modelData)
                        }
                    }
                }
            }
        }
    }
    SettingRow {
        label: qsTr("Abrir com")
        section: "Funcionalidades · Ilha"
        keywords: "hover clique mouse passar widgets borda painéis"
        Choice {
            options: [{ label: qsTr("Hover"), value: "hover" }, { label: qsTr("Clique"), value: "click" }]
            current: sec.value("island.mode", "hover")
            onPicked: value => sec.set("island.mode", value)
        }
    }
    // Com as docks ligadas a aba Apps sai da barra (o Win+Tab continua abrindo a visão).
    SettingRow {
        label: qsTr("Mostrar a aba Apps na ilha")
        section: "Funcionalidades · Ilha"
        keywords: "apps aba janelas docks barra win tab"
        available: Docks.enabled
        Toggle {
            checked: sec.value("island.appsTab", false) === true
            onToggled: value => sec.set("island.appsTab", value)
        }
    }
    SettingRow {
        label: qsTr("Janelas abertas")
        section: "Funcionalidades · Ilha"
        disabledReason: sec.appsInDock
        keywords: "apps grade rolagem layout"
        Choice {
            options: [{ label: qsTr("Grade"), value: "grid" }, { label: qsTr("Rolagem"), value: "row" }]
            current: sec.value("apps.layout", "row")
            onPicked: value => sec.set("apps.layout", value)
        }
    }
    // Só na rolagem: quantas fileiras à mostra e quantos blocos em cada.
    SettingRow {
        label: qsTr("Fileiras à mostra")
        section: "Funcionalidades · Ilha"
        disabledReason: sec.appsInDock
        keywords: "janelas apps rolagem linhas"
        available: sec.value("apps.layout", "row") === "row"
        Stepper {
            value: sec.value("apps.rows", 2)
            step: 1
            from: 1
            to: 6
            unit: ""
            onChanged: value => sec.set("apps.rows", value)
        }
    }
    SettingRow {
        label: qsTr("Janelas por fileira")
        section: "Funcionalidades · Ilha"
        disabledReason: sec.appsInDock
        keywords: "apps rolagem itens colunas linha"
        available: sec.value("apps.layout", "row") === "row"
        Stepper {
            value: sec.value("apps.perRow", 0)
            step: 1
            from: 0
            to: 16
            unit: ""
            zeroText: qsTr("Auto")
            onChanged: value => sec.set("apps.perRow", value)
        }
    }
    SettingRow {
        label: qsTr("Agrupar janelas do mesmo app")
        section: "Funcionalidades · Ilha"
        disabledReason: sec.appsInDock
        keywords: "apps agrupar programa janelas juntar combinar abas explorer pastas"
        Toggle {
            checked: sec.value("apps.group", false)
            onToggled: value => sec.set("apps.group", value)
        }
    }
    SettingRow {
        label: qsTr("Janelas só com ícones")
        section: "Funcionalidades · Ilha"
        disabledReason: sec.appsInDock
        keywords: "apps compacto título"
        Toggle {
            checked: sec.value("apps.iconsOnly", false)
            onToggled: value => sec.set("apps.iconsOnly", value)
        }
    }
}
