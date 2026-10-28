pragma Singleton

import QtQuick
import Tamashi

// Os painéis da ilha que podem sair dela (lugar da borda ou dock): nome e
// glifo num lugar só, para a ilha, a borda e as docks não divergirem.
QtObject {
    readonly property var names: ({ media: qsTr("Mídia"), claude: "Claude", notifications: qsTr("Notificações"), tray: qsTr("Bandeja"),
                                    calendar: qsTr("Calendário"), power: qsTr("Energia"), controls: qsTr("Controles"), notes: qsTr("Notas"),
                                    desktops: qsTr("Áreas de trabalho"), config: qsTr("Config"), presets: qsTr("Presets") })
    readonly property var glyphs: ({ media: "", notifications: "", tray: "",
                                     calendar: "", power: "", controls: "", notes: "",
                                     desktops: "", config: "\uE713", presets: "\uE81E" })
    // Os que só existem na dock: número (CPU, memória, bateria) ou a Pesquisa.
    readonly property var dockNames: ({ cpu: "CPU", ram: qsTr("Memória"), battery: qsTr("Bateria"), search: qsTr("Pesquisa") })
    readonly property var dockGlyphs: ({ search: "" })
    function nameOf(panel) {
        return names[panel] || dockNames[panel] || ""
    }
    // Painéis que moram numa dock (docks ligadas): saem da ilha e da borda.
    readonly property var inDocks: Docks.enabled
        ? Docks.list.reduce((all, d) => all.concat(d && d.widgets ? Array.from(d.widgets) : []), [])
        : []
}
