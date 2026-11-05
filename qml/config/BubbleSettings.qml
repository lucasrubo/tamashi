import QtQuick
import Tamashi

// Config > Funcionalidades > Bolhas e widgets: os fixados à esquerda, os
// widgets e os painéis mandados para a borda.
ConfigSection {
    id: sec

    // Lista de nomes vinda da config: lista, texto ou (gravado com o bug de
    // antes) listas dentro de listas. Listas do C++ não passam no
    // Array.isArray, por isso o length.
    function nameList(v) {
        const out = []
        const walk = x => {
            if (typeof x === "string") {
                if (x !== "" && out.indexOf(x) < 0)
                    out.push(x)
            } else if (x && typeof x === "object" && typeof x.length === "number") {
                for (let i = 0; i < x.length; ++i)
                    walk(x[i])
            }
        }
        walk(v)
        return out
    }

    SettingRow {
        id: organizeRow
        label: qsTr("Organizar widgets")
        section: "Funcionalidades · Bolhas e widgets"
        keywords: "organizar widgets mapa arrastar ligar desligar mover borda dock canto"
        PillButton {
            label: qsTr("Abrir")
            accent: true
            onClicked: sec.tab.openSection(sec.tab.organizeKey)
        }
    }
    SettingRow {
        label: qsTr("Adicionar widget à esquerda")
        section: "Funcionalidades · Bolhas e widgets"
        keywords: "bolha fixar widget cpu memória ram bateria mídia esquerda"
        Choice {
            options: [{ label: "CPU", value: "cpu" }, { label: qsTr("Memória"), value: "ram" },
                      { label: qsTr("Bateria"), value: "battery" }, { label: qsTr("Mídia"), value: "media" }]
            current: ""
            onPicked: value => Pins.addWidget(value)
        }
    }
    SettingRow {
        id: dockRow
        // Lugar -> painéis (IslandWindow.corners); a Config não tem a janela.
        readonly property var corners: sec.value("widgets.corners", {})
        // Um chip por painel fora (lugar + painel), também os empilhados.
        readonly property var entries: Object.keys(corners).reduce((all, k) => {
            // Os que moram numa dock não estão na borda (Docks.corners tira).
            const list = sec.nameList(corners[k]).filter(p => Panels.inDocks.indexOf(p) < 0)
            return all.concat(list.map(p => ({ spot: k, panel: p })))
        }, [])
        readonly property var names: ({ media: qsTr("Mídia"), claude: "Claude", notifications: qsTr("Notificações"), tray: qsTr("Bandeja"),
                                        calendar: qsTr("Calendário"), power: qsTr("Energia"), controls: qsTr("Controles"), notes: qsTr("Notas"),
                                        desktops: qsTr("Áreas de trabalho") })
        readonly property var glyphs: ({ "top-left": "↖", "top": "↑", "top-right": "↗", "left": "←", "right": "→",
                                         "bottom-left": "↙", "bottom": "↓", "bottom-right": "↘" })
        // Tira um painel do lugar (volta para a ilha).
        function undock(spot, panel) {
            const m = {}
            for (const k in corners) {
                const list = sec.nameList(corners[k]).filter(p => !(k === spot && p === panel))
                if (list.length > 0)
                    m[k] = list
            }
            sec.set("widgets.corners", m)
        }
        label: qsTr("Fora da ilha")
        section: "Funcionalidades · Bolhas e widgets"
        keywords: "widget canto lateral borda desacoplar enviar mídia claude notificações bandeja calendário energia controles"
        available: entries.length > 0
        // Cada painel fora vira um chip com o lugar; o × traz de volta.
        Flow {
            width: Math.min(360, sec.tab.listWidth - (sec.tab.compact ? 0 : 160))
            spacing: 4
            layoutDirection: sec.tab.compact ? Qt.LeftToRight : Qt.RightToLeft
            Repeater {
                model: dockRow.entries
                delegate: RemovableChip {
                    required property var modelData
                    label: (dockRow.glyphs[modelData.spot] || "") + "  " + (dockRow.names[modelData.panel] || modelData.panel)
                    onRemoved: dockRow.undock(modelData.spot, modelData.panel)
                }
            }
        }
    }
    // Como mandar um painel para fora.
    SettingNote {
        target: organizeRow
        section: "Funcionalidades · Bolhas e widgets"
        text: qsTr("Em Organizar widgets, arraste cada widget para a ilha, um lugar da borda ou para fora (desliga). "
            + "Atalho: botão direito no sino, na bandeja, na hora, na energia, nos controles ou na mídia. "
            + "Na borda ele fica guardado na moldura (um traço) e abre com o mouse naquele trecho.")
    }
    SettingRow {
        id: pinsRow
        readonly property var items: sec.value("island.bubbles.left", [])
        label: qsTr("Fixados à esquerda")
        section: "Funcionalidades · Bolhas e widgets"
        keywords: "bolha fixar app script pasta esquerda remover"
        available: items.length > 0
        // Cada fixado vira um chip; a seta traz para perto da ilha (na
        // ilha, dá para arrastar a bolha também) e o × tira.
        Flow {
            width: Math.min(360, sec.tab.listWidth - (sec.tab.compact ? 0 : 160))
            spacing: 4
            layoutDirection: sec.tab.compact ? Qt.LeftToRight : Qt.RightToLeft
            Repeater {
                model: pinsRow.items
                delegate: RemovableChip {
                    required property var modelData
                    required property int index
                    // Widget: o nome no idioma de agora (o gravado é o português de quando fixou).
                    label: modelData.type === "widget" ? Panels.nameOf(modelData.target) || modelData.name || modelData.target
                                                       : modelData.name || modelData.target
                    canMove: index > 0
                    onMovedUp: Pins.move(index, index - 1)
                    onRemoved: Pins.remove(index)
                }
            }
        }
    }
    SettingRow {
        label: qsTr("\"Fixar no Tamashi\" no Explorer")
        section: "Funcionalidades · Bolhas e widgets"
        keywords: "botão direito menu contexto explorer fixar arquivo pasta app script"
        Toggle {
            checked: Pins.explorerMenu
            onToggled: value => Pins.explorerMenu = value
        }
    }
}
