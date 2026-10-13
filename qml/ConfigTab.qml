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

    implicitHeight: column.implicitHeight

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

    component SettingRow: Item {
        id: settingRow
        required property string label
        default property alias control: holder.data
        width: column.width
        height: tab.rowHeight
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: settingRow.label
            color: tab.text.primary
            font.pixelSize: 13
        }
        Item {
            id: holder
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: childrenRect.width
            height: childrenRect.height
        }
    }

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(520, tab.layoutWidth)

        SettingRow {
            label: "Posição da ilha"
            Segmented {
                options: [{ label: "Topo", value: "top" }, { label: "Baixo", value: "bottom" },
                          { label: "Esquerda", value: "left" }, { label: "Direita", value: "right" }]
                current: tab.shellValue("island.edge", "top")
                onPicked: value => Config.setValue("shell", "island.edge", value)
            }
        }
        SettingRow {
            label: "Tecla Windows"
            Segmented {
                options: [{ label: "Abre a ilha", value: "island" }, { label: "Menu Iniciar", value: "start" }]
                current: tab.shellValue("hotkeys.winKey", "start")
                onPicked: value => Config.setValue("shell", "hotkeys.winKey", value)
            }
        }
        SettingRow {
            label: "Bordas das janelas"
            Segmented {
                options: [{ label: "Sem borda", value: "none" }, { label: "Padrão", value: "default" }]
                current: tab.shellValue("windowBorders", "default")
                onPicked: value => Config.setValue("shell", "windowBorders", value)
            }
        }
        SettingRow {
            label: "Esconder a barra de tarefas"
            Toggle {
                checked: tab.shellValue("taskbar.takeOver", true)
                onToggled: value => Config.setValue("shell", "taskbar.takeOver", value)
            }
        }
        SettingRow {
            label: "Tama-chan"
            Toggle {
                checked: tab.shellValue("mascot.enabled", true)
                onToggled: value => Config.setValue("shell", "mascot.enabled", value)
            }
        }
        SettingRow {
            label: "Tema da Tama-chan"
            Row {
                spacing: 8
                Repeater {
                    model: ["vermelho", "azul", "roxo", "verde"]
                    delegate: Rectangle {
                        required property string modelData
                        readonly property bool on: tab.shellValue("mascot.theme", "vermelho") === modelData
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
            Stepper {
                value: tab.tokens.frame.thickness
                onChanged: value => Config.setValue("tokens", "frame.thickness", value)
            }
        }
        SettingRow {
            label: "Raio dos cantos"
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
