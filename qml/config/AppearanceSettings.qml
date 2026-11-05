import QtQuick
import Tamashi

// Config > Aparência: tema e cores, o visual da ilha e do aro, a moldura,
// a Tama e o som nas bolhas.
ConfigSection {
    id: sec
    readonly property bool floating: value("island.style", "notch") === "floating"
    function setToken(path, v) {
        Config.setValue("tokens", path, v)
    }

    // ---- Tema e cores ----------------------------------------------------
    SettingRow {
        label: qsTr("Tema")
        section: "Aparência · Tema e cores"
        keywords: "claro escuro light dark branco preto modo sistema windows beta"
        // Escuro por padrão. O claro ainda é beta; "Do Windows" segue o modo
        // de apps do Windows (claro ou escuro).
        Choice {
            options: [{ label: qsTr("Escuro"), value: "dark" }, { label: qsTr("Claro (beta)"), value: "light" }, { label: qsTr("Do Windows (beta)"), value: "system" }]
            current: sec.value("appearance.theme", "dark")
            onPicked: value => sec.set("appearance.theme", value)
        }
    }
    SettingRow {
        id: baseRow
        // Fundo da ilha, um por modo (claro e escuro guardam cada um o seu).
        // O primeiro tom é o padrão: escolher ele limpa a opção.
        readonly property string scheme: sec.tab.tokens.scheme === "light" ? "light" : "dark"
        readonly property var choices: Object.keys((sec.tab.tokens.bases || {})[scheme] || {})
        readonly property var names: ({ grafite: qsTr("Grafite"), preto: qsTr("Preto"), azulado: qsTr("Azulado"), ameixa: qsTr("Ameixa"), musgo: qsTr("Musgo"),
                                        branco: qsTr("Branco"), creme: qsTr("Creme"), rosa: qsTr("Rosa"), menta: qsTr("Menta"), lavanda: qsTr("Lavanda") })
        readonly property string current: sec.value("appearance.base." + scheme, "") || choices[0] || ""
        label: qsTr("Cor da ilha")
        section: "Aparência · Tema e cores"
        keywords: "fundo preto escuro grafite creme rosa branco menta lavanda azulado cor ilha base"
        Row {
            spacing: 8
            Repeater {
                model: baseRow.choices
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    readonly property bool on: baseRow.current === modelData
                    width: 22
                    height: 22
                    radius: 11
                    color: sec.tab.tokens.bases[baseRow.scheme][modelData].frame.color
                    // Contorno fino para o tom não sumir no fundo igual.
                    border.width: on ? 2 : 1
                    border.color: on ? sec.text.primary : Qt.alpha(sec.text.primary, 0.25)
                    MouseArea {
                        id: baseArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sec.set("appearance.base." + baseRow.scheme, parent.index === 0 ? "" : parent.modelData)
                    }
                    IconTip { text: baseRow.names[modelData] || modelData; hovered: baseArea.containsMouse; tokens: sec.tab.tokens }
                }
            }
        }
    }
    SettingRow {
        label: qsTr("Cor de destaque")
        section: "Aparência · Tema e cores"
        keywords: "tema cor acento branco vermelho azul roxo verde"
        Row {
            spacing: 8
            Repeater {
                model: ["branco", "vermelho", "azul", "roxo", "verde"]
                delegate: Rectangle {
                    required property string modelData
                    readonly property bool on: sec.value("mascot.theme", "branco") === modelData
                    width: 22
                    height: 22
                    radius: 11
                    color: sec.tab.tokens.themes[modelData].accent
                    border.width: on ? 2 : 0
                    border.color: sec.text.primary
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sec.set("mascot.theme", parent.modelData)
                    }
                }
            }
        }
    }
    SettingRow {
        label: qsTr("Transparência")
        section: "Aparência · Tema e cores"
        keywords: "opacidade moldura ilha"
        Stepper {
            value: Math.round((1 - (sec.tab.tokens.frame.opacity === undefined ? 1 : sec.tab.tokens.frame.opacity)) * 100)
            step: 2
            to: 70
            unit: "%"
            onChanged: value => sec.setToken("frame.opacity", Math.round(100 - value) / 100)
        }
    }

    // ---- Ilha --------------------------------------------------------------
    SettingRow {
        id: styleRow
        label: qsTr("Estilo da ilha")
        section: "Aparência · Ilha"
        keywords: "notch flutuante pílula solta windows island aro"
        Choice {
            options: [{ label: qsTr("Presa à moldura"), value: "notch" }, { label: qsTr("Flutuante"), value: "floating" }]
            current: sec.value("island.style", "notch")
            onPicked: value => sec.set("island.style", value)
        }
    }
    SettingRow {
        label: qsTr("Ilha recolhida")
        section: "Aparência · Ilha"
        keywords: "fechada ponto hora relógio"
        // Solta, ela sempre mostra a hora.
        available: !sec.floating
        Choice {
            options: [{ label: qsTr("Ponto"), value: "dot" }, { label: qsTr("Hora"), value: "clock" }, { label: qsTr("Escondida"), value: "hidden" }]
            current: sec.value("island.collapsed", "clock")
            onPicked: value => sec.set("island.collapsed", value)
        }
    }
    SettingRow {
        label: qsTr("Segundos no relógio")
        section: "Aparência · Ilha"
        keywords: "hora relógio"
        Toggle {
            checked: sec.value("clock.seconds", false)
            onToggled: value => sec.set("clock.seconds", value)
        }
    }
    SettingRow {
        id: rimRow
        // Um traço, cinza, os degradês prontos (tokens.rimPresets) ou duas
        // cores próprias (island.rim.color: ["#..", "#.."] no shell.json).
        readonly property var choices: ["hairline", "gray"].concat(Object.keys(sec.tab.tokens.rimPresets || {}))
        readonly property var names: ({ hairline: qsTr("Traço"), gray: qsTr("Cinza"), apple: "Apple Intelligence", aurora: "Aurora",
                                        sunset: "Sunset", ocean: "Ocean", claude: "Claude", neon: "Neon", mono: "Mono" })
        readonly property var current: sec.value("island.rim.color", "hairline")
        label: qsTr("Aro")
        section: "Aparência · Ilha"
        keywords: "aro borda degradê gradiente cor apple aurora sunset ocean claude neon mono"
        available: sec.floating
        Row {
            spacing: 6
            Repeater {
                model: rimRow.choices
                delegate: Rectangle {
                    required property string modelData
                    readonly property var colors: modelData === "hairline" ? [Qt.alpha(sec.text.primary, 0.35)]
                                                : modelData === "gray" ? ["#6b6b78"]
                                                : sec.tab.tokens.rimPresets[modelData]
                    readonly property bool on: rimRow.current === modelData
                    width: 22
                    height: 22
                    radius: 11
                    color: "transparent"
                    border.width: on ? 2 : 0
                    border.color: sec.text.primary
                    // O disco mostra as cores do aro em degradê.
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: parent.on ? 4 : 2
                        radius: width / 2
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: colors[0] }
                            GradientStop { position: 0.5; color: colors[Math.min(1, colors.length - 1)] }
                            GradientStop { position: 1; color: colors[colors.length - 1] }
                        }
                    }
                    MouseArea {
                        id: rimArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sec.set("island.rim.color", parent.modelData)
                    }
                    IconTip { text: rimRow.names[modelData] || modelData; hovered: rimArea.containsMouse; tokens: sec.tab.tokens }
                }
            }
        }
    }
    SettingRow {
        label: qsTr("Espessura do aro")
        section: "Aparência · Ilha"
        keywords: "aro borda fino médio grosso"
        available: sec.floating
        Choice {
            options: [{ label: qsTr("Fino"), value: "thin" }, { label: qsTr("Médio"), value: "medium" }, { label: qsTr("Grosso"), value: "thick" }]
            current: sec.value("island.rim.width", "thin")
            onPicked: value => sec.set("island.rim.width", value)
        }
    }
    SettingRow {
        label: qsTr("Degradê girando")
        section: "Aparência · Ilha"
        keywords: "aro animação girar movimento"
        available: sec.floating
        Toggle {
            checked: sec.value("island.rim.animated", true)
            onToggled: value => sec.set("island.rim.animated", value)
        }
    }
    SettingRow {
        label: qsTr("Brilho do aro")
        section: "Aparência · Ilha"
        keywords: "aro glow brilho halo"
        available: sec.floating
        Toggle {
            checked: sec.value("island.rim.glow", false)
            onToggled: value => sec.set("island.rim.glow", value)
        }
    }
    // O aro só existe na ilha solta.
    SettingNote {
        target: styleRow
        section: "Aparência · Ilha"
        shownWhen: !sec.floating && !sec.tab.filtering && sec.tab.section === section
        text: qsTr("Com a ilha flutuante aparecem as opções do aro (cor, espessura, degradê e brilho).")
    }

    // ---- Moldura -----------------------------------------------------------
    SettingRow {
        label: qsTr("Moldura nos lados")
        section: "Aparência · Moldura"
        keywords: "moldura borda lados cima baixo esquerda direita esconder"
        // Cada lado liga e desliga; sem moldura num lado, as janelas
        // maximizadas vão até a borda ali.
        Row {
            spacing: 4
            Repeater {
                model: [{ side: "top", label: qsTr("Cima") }, { side: "bottom", label: qsTr("Baixo") },
                        { side: "left", label: qsTr("Esquerda") }, { side: "right", label: qsTr("Direita") }]
                delegate: PillButton {
                    required property var modelData
                    label: modelData.label
                    on: sec.value("frame.sides." + modelData.side, true) !== false
                    onClicked: sec.set("frame.sides." + modelData.side, !on)
                }
            }
        }
    }
    SettingRow {
        label: qsTr("Espessura da moldura")
        section: "Aparência · Moldura"
        Stepper {
            value: sec.tab.tokens.frame.thickness
            onChanged: value => sec.setToken("frame.thickness", value)
        }
    }
    SettingRow {
        label: qsTr("Raio dos cantos")
        section: "Aparência · Moldura"
        keywords: "arredondado borda"
        Stepper {
            value: sec.tab.tokens.frame.radius
            step: 5
            to: 60
            onChanged: value => sec.setToken("frame.radius", value)
        }
    }

    // ---- Tama --------------------------------------------------------------
    SettingRow {
        label: "Tama"
        section: "Aparência · Tama"
        keywords: "mascote alma"
        Toggle {
            checked: sec.value("mascot.enabled", false)
            onToggled: value => sec.set("mascot.enabled", value)
        }
    }
    SettingRow {
        label: qsTr("Tamanho da Tama")
        section: "Aparência · Tama"
        // Tama desligada: tamanho de quê?
        available: sec.value("mascot.enabled", false) === true
        keywords: "mascote alma"
        Stepper {
            // Valores antigos (até 160) caem na faixa nova, como na ilha.
            value: Math.max(28, Math.min(48, sec.value("mascot.size", 36)))
            step: 4
            from: 28
            to: 48
            onChanged: value => sec.set("mascot.size", value)
        }
    }

    // ---- Bolhas e som ------------------------------------------------------
    SettingRow {
        label: qsTr("Estilo do som")
        section: "Aparência · Bolhas e som"
        keywords: "música visualizer bolha linha onda áudio"
        Choice {
            options: [{ label: qsTr("Formas"), value: "orb" }, { label: qsTr("Linha"), value: "line" }]
            current: sec.value("clock.sound", "orb")
            onPicked: value => sec.set("clock.sound", value)
        }
    }
    SettingRow {
        label: qsTr("Cor do som")
        section: "Aparência · Bolhas e som"
        keywords: "música visualizer cor roxo tema bolha"
        Choice {
            options: [{ label: qsTr("Roxa"), value: "music" }, { label: qsTr("Do tema"), value: "theme" }]
            current: sec.value("clock.soundColor", "music")
            onPicked: value => sec.set("clock.soundColor", value)
        }
    }
}
