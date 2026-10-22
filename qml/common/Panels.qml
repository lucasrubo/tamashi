pragma Singleton

import QtQuick
import Tamashi

// Os painéis da ilha que podem sair dela (lugar da borda ou dock): nome e
// glifo num lugar só, para a ilha, a borda e as docks não divergirem.
QtObject {
    readonly property var names: ({ media: "Mídia", claude: "Claude", notifications: "Notificações", tray: "Bandeja",
                                    calendar: "Calendário", power: "Energia", controls: "Controles", notes: "Notas",
                                    desktops: "Áreas de trabalho" })
    readonly property var glyphs: ({ media: "", notifications: "", tray: "",
                                     calendar: "", power: "", controls: "", notes: "",
                                     desktops: "" })
    // Os que só existem na dock: número (CPU, memória, bateria) ou a Pesquisa.
    readonly property var dockNames: ({ cpu: "CPU", ram: "Memória", battery: "Bateria", search: "Pesquisa" })
    readonly property var dockGlyphs: ({ search: "" })
    function nameOf(panel) {
        return names[panel] || dockNames[panel] || ""
    }
    // Painéis que moram numa dock (docks ligadas): saem da ilha e da borda.
    readonly property var inDocks: Docks.enabled
        ? Docks.list.reduce((all, d) => all.concat(d && d.widgets ? Array.from(d.widgets) : []), [])
        : []
}
