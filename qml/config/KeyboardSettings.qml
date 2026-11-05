import QtQuick
import Tamashi

// Config > Teclado: quais atalhos a ilha pega para si.
ConfigSection {
    id: sec
    // Docks ligadas: o Win+Tab e o Alt+Tab andam pela dock das janelas
    // (DockTaskView), não abrem a ilha. Mesmo valor gravado, outro nome.
    readonly property string switcher: Docks.enabled ? qsTr("Abre a dock") : qsTr("Abre a ilha")

    SettingRow {
        id: winTabRow
        label: "Win+Tab"
        section: "Teclado"
        keywords: "atalho visão de tarefas alternar janelas"
        Choice {
            options: [{ label: sec.switcher, value: "island" }, { label: qsTr("Do Windows"), value: "windows" }]
            current: sec.value("hotkeys.winTab", "island")
            onPicked: value => sec.set("hotkeys.winTab", value)
        }
    }
    SettingRow {
        label: qsTr("Alt+Tab")
        section: "Teclado"
        keywords: "atalho alternar janelas trocar"
        Choice {
            options: [{ label: sec.switcher, value: "island" }, { label: qsTr("Do Windows"), value: "windows" }]
            current: sec.value("hotkeys.altTab", "island")
            onPicked: value => sec.set("hotkeys.altTab", value)
        }
    }
    SettingRow {
        label: qsTr("Ordem ao alternar")
        section: "Teclado"
        keywords: "alt+tab win+tab recentes mru ordem uso alternar janelas"
        Choice {
            options: [{ label: Docks.enabled ? qsTr("Da dock") : qsTr("Da ilha"), value: "island" }, { label: qsTr("Mais recentes primeiro"), value: "recent" }]
            current: sec.value("hotkeys.switchOrder", "island")
            onPicked: value => sec.set("hotkeys.switchOrder", value)
        }
    }
    SettingRow {
        label: qsTr("Tecla Windows")
        section: "Teclado"
        keywords: "win atalho menu iniciar start"
        Choice {
            options: [{ label: qsTr("Abre a ilha"), value: "island" }, { label: qsTr("Menu Iniciar"), value: "start" }]
            current: sec.value("hotkeys.winKey", "start")
            onPicked: value => sec.set("hotkeys.winKey", value)
        }
    }
    SettingNote {
        target: winTabRow
        section: "Teclado"
        shownWhen: Docks.enabled && !sec.tab.filtering && sec.tab.section === section
        text: qsTr("Com as docks ligadas, o Win+Tab e o Alt+Tab andam pelos apps da dock das janelas, no lugar de abrir a ilha.")
    }
}
