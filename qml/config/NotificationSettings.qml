import QtQuick
import Tamashi

// Config > Funcionalidades > Notificações: as do Windows na ilha, o resumo e o som.
ConfigSection {
    id: sec
    readonly property bool on: sec.value("notifications.enabled", true) !== false

    SettingRow {
        label: qsTr("Notificações do Windows")
        section: "Funcionalidades · Notificações"
        Toggle {
            checked: sec.value("notifications.enabled", true)
            onToggled: value => sec.set("notifications.enabled", value)
        }
    }
    SettingRow {
        label: qsTr("Resumo numa linha na ilha")
        section: "Funcionalidades · Notificações"
        available: sec.on
        keywords: "notificação resumo linha pílula aviso"
        Toggle {
            checked: sec.value("notifications.summary", true)
            onToggled: value => sec.set("notifications.summary", value)
        }
    }
    SettingRow {
        label: qsTr("Volume do som")
        section: "Funcionalidades · Notificações"
        available: sec.on
        keywords: "som volume tama notificação mudo alto baixo"
        Row {
            spacing: 8
            Stepper {
                anchors.verticalCenter: parent.verticalCenter
                value: sec.value("notifications.volume", 100)
                step: 10
                from: 0
                to: 100
                unit: "%"
                zeroText: qsTr("Mudo")
                onChanged: value => {
                    sec.set("notifications.volume", value)
                    Notifications.previewSound()
                }
            }
            // Ouvir de novo sem mudar o volume.
            StepButton {
                anchors.verticalCenter: parent.verticalCenter
                glyph: "▶"
                onPressed: Notifications.previewSound()
            }
        }
    }
}
