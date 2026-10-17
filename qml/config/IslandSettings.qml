import QtQuick
import Tamashi

// Config > Ilha: onde ela mora, como abre e como mostra as janelas.
ConfigSection {
    id: sec

    SettingRow {
        label: "Posição da ilha"
        section: "Ilha"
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
        label: "Abrir com"
        section: "Ilha"
        keywords: "hover clique mouse passar widgets borda painéis"
        Segmented {
            options: [{ label: "Hover", value: "hover" }, { label: "Clique", value: "click" }]
            current: sec.value("island.mode", "hover")
            onPicked: value => sec.set("island.mode", value)
        }
    }
    SettingRow {
        label: "Ilha recolhida"
        section: "Ilha"
        keywords: "fechada ponto hora relógio"
        // Solta, ela sempre mostra a hora.
        available: sec.value("island.style", "notch") !== "floating"
        Segmented {
            options: [{ label: "Ponto", value: "dot" }, { label: "Hora", value: "clock" }, { label: "Escondida", value: "hidden" }]
            current: sec.value("island.collapsed", "dot")
            onPicked: value => sec.set("island.collapsed", value)
        }
    }
    SettingRow {
        label: "Segundos no relógio"
        section: "Ilha"
        Toggle {
            checked: sec.value("clock.seconds", false)
            onToggled: value => sec.set("clock.seconds", value)
        }
    }
    SettingRow {
        label: "Janelas abertas"
        section: "Ilha"
        keywords: "apps grade rolagem layout"
        Segmented {
            options: [{ label: "Grade", value: "grid" }, { label: "Rolagem", value: "row" }]
            current: sec.value("apps.layout", "row")
            onPicked: value => sec.set("apps.layout", value)
        }
    }
    // Só na rolagem: quantas fileiras à mostra e quantos blocos em cada.
    SettingRow {
        label: "Fileiras à mostra"
        section: "Ilha"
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
        label: "Janelas por fileira"
        section: "Ilha"
        keywords: "apps rolagem itens colunas linha"
        available: sec.value("apps.layout", "row") === "row"
        Stepper {
            value: sec.value("apps.perRow", 0)
            step: 1
            from: 0
            to: 16
            unit: ""
            zeroText: "Auto"
            onChanged: value => sec.set("apps.perRow", value)
        }
    }
    SettingRow {
        label: "Janelas só com ícones"
        section: "Ilha"
        keywords: "apps compacto título"
        Toggle {
            checked: sec.value("apps.iconsOnly", false)
            onToggled: value => sec.set("apps.iconsOnly", value)
        }
    }
}
