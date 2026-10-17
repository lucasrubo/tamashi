import QtQuick
import Tamashi

// Config > Bolhas: o som, os fixados à esquerda, os widgets e os painéis
// mandados para a borda.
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
        label: "Estilo do som"
        section: "Bolhas"
        keywords: "música visualizer bolha linha onda áudio"
        Segmented {
            options: [{ label: "Formas", value: "orb" }, { label: "Linha", value: "line" }]
            current: sec.value("clock.sound", "orb")
            onPicked: value => sec.set("clock.sound", value)
        }
    }
    SettingRow {
        label: "Cor do som"
        section: "Bolhas"
        keywords: "música visualizer cor roxo tema"
        Segmented {
            options: [{ label: "Roxa", value: "music" }, { label: "Do tema", value: "theme" }]
            current: sec.value("clock.soundColor", "music")
            onPicked: value => sec.set("clock.soundColor", value)
        }
    }
    SettingRow {
        label: "Adicionar widget à esquerda"
        section: "Bolhas"
        keywords: "bolha fixar widget cpu memória ram bateria mídia esquerda"
        Segmented {
            options: [{ label: "CPU", value: "cpu" }, { label: "Memória", value: "ram" },
                      { label: "Bateria", value: "battery" }, { label: "Mídia", value: "media" }]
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
            const list = sec.nameList(corners[k])
            return all.concat(list.map(p => ({ spot: k, panel: p })))
        }, [])
        readonly property var names: ({ media: "Mídia", claude: "Claude", notifications: "Notificações", tray: "Bandeja",
                                        calendar: "Calendário", power: "Energia", controls: "Controles", notes: "Notas" })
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
        label: "Fora da ilha"
        section: "Bolhas"
        keywords: "widget canto lateral borda desacoplar enviar mídia claude notificações bandeja calendário energia controles"
        available: entries.length > 0
        // Cada painel fora vira um chip com o lugar; o × traz de volta.
        Flow {
            width: Math.min(360, sec.tab.layoutWidth - (sec.tab.compact ? 0 : 160))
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
        section: "Bolhas"
        text: "Botão direito no sino, na bandeja, no Claude, na hora (Calendário), na energia, nos controles ou "
            + "no botão da mídia (ou na bolha do som): Enviar para um canto ou para o meio de uma lateral da tela. Lá ele fica "
            + "guardado na moldura (um traço) e abre com o mouse naquele trecho da borda."
    }
    SettingRow {
        id: pinsRow
        readonly property var items: sec.value("island.bubbles.left", [])
        label: "Fixados à esquerda"
        section: "Bolhas"
        keywords: "bolha fixar app script pasta esquerda remover"
        available: items.length > 0
        // Cada fixado vira um chip; a seta traz para perto da ilha (na
        // ilha, dá para arrastar a bolha também) e o × tira.
        Flow {
            width: Math.min(360, sec.tab.layoutWidth - (sec.tab.compact ? 0 : 160))
            spacing: 4
            layoutDirection: sec.tab.compact ? Qt.LeftToRight : Qt.RightToLeft
            Repeater {
                model: pinsRow.items
                delegate: RemovableChip {
                    required property var modelData
                    required property int index
                    label: modelData.name || modelData.target
                    canMove: index > 0
                    onMovedUp: Pins.move(index, index - 1)
                    onRemoved: Pins.remove(index)
                }
            }
        }
    }
    SettingRow {
        label: "\"Fixar no Tamashi\" no Explorer"
        section: "Bolhas"
        keywords: "botão direito menu contexto explorer fixar arquivo pasta app script"
        Toggle {
            checked: Pins.explorerMenu
            onToggled: value => Pins.explorerMenu = value
        }
    }
}
