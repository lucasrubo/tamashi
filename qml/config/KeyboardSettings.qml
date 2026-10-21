import QtQuick
import Tamashi

// Config > Teclado: quais atalhos a ilha pega para si.
ConfigSection {
    id: sec

    SettingRow {
        label: "Win+Tab"
        section: "Teclado"
        keywords: "atalho visão de tarefas alternar janelas"
        Segmented {
            options: [{ label: qsTr("Abre a ilha"), value: "island" }, { label: qsTr("Do Windows"), value: "windows" }]
            current: sec.value("hotkeys.winTab", "island")
            onPicked: value => sec.set("hotkeys.winTab", value)
        }
    }
    SettingRow {
        label: qsTr("Alt+Tab")
        section: "Teclado"
        keywords: "atalho alternar janelas trocar"
        Segmented {
            options: [{ label: qsTr("Abre a ilha"), value: "island" }, { label: qsTr("Do Windows"), value: "windows" }]
            current: sec.value("hotkeys.altTab", "island")
            onPicked: value => sec.set("hotkeys.altTab", value)
        }
    }
    SettingRow {
        label: qsTr("Tecla Windows")
        section: "Teclado"
        keywords: "win atalho menu iniciar start"
        Segmented {
            options: [{ label: qsTr("Abre a ilha"), value: "island" }, { label: qsTr("Menu Iniciar"), value: "start" }]
            current: sec.value("hotkeys.winKey", "start")
            onPicked: value => sec.set("hotkeys.winKey", value)
        }
    }
}
