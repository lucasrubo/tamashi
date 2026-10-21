import QtQuick
import Tamashi

// Config > Funcionalidades > Áreas de trabalho: o painel das áreas
// virtuais do Windows, na ilha (aba) ou num lugar da borda.
ConfigSection {
    id: sec

    readonly property string tabName: "Áreas de trabalho"
    readonly property var tabs: sec.value("tabs", [])
    readonly property var corners: sec.value("widgets.corners", {})
    // Lugar da borda onde está ("" = na ilha ou escondido).
    readonly property string spot: {
        for (const k in corners) {
            const v = corners[k]
            if (v === "desktops" || (v && typeof v === "object" && Array.from(v).indexOf("desktops") >= 0))
                return k
        }
        return ""
    }
    readonly property bool shown: spot !== "" || Array.from(tabs).indexOf(tabName) >= 0

    // Os lugares da borda sem o painel.
    function cornersWithout() {
        const m = {}
        for (const k in corners) {
            const v = corners[k]
            const list = (typeof v === "string" ? [v] : Array.from(v || [])).filter(p => p !== "desktops")
            if (list.length > 0)
                m[k] = list
        }
        return m
    }
    // Num lugar da borda (no fim dos que já estão lá) ou, com "", na ilha:
    // a aba volta, se tinha saído.
    function placeAt(to) {
        if (to === "" && Array.from(tabs).indexOf(tabName) < 0)
            sec.set("tabs", Array.from(tabs).concat([tabName]))
        const m = cornersWithout()
        if (to !== "")
            m[to] = (m[to] || []).concat(["desktops"])
        sec.set("widgets.corners", m)
    }
    function show(on) {
        if (!on && spot !== "")
            sec.set("widgets.corners", cornersWithout())
        const list = Array.from(tabs).filter(t => t !== tabName)
        sec.set("tabs", on ? list.concat([tabName]) : list)
    }

    SettingRow {
        label: qsTr("Mostrar áreas de trabalho")
        section: "Funcionalidades · Áreas de trabalho"
        keywords: "área de trabalho virtual desktops visão de tarefas trocar nova"
        Toggle {
            checked: sec.shown
            onToggled: value => sec.show(value)
        }
    }
    SettingRow {
        label: qsTr("Onde")
        section: "Funcionalidades · Áreas de trabalho"
        keywords: "área de trabalho lugar borda canto ilha aba widget"
        available: sec.shown
        // Mini tela: o meio é a ilha (uma aba); as bordas e os cantos, um
        // lugar da borda da tela.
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
                        readonly property bool island: modelData === ""
                        readonly property bool blocked: modelData === sec.value("island.position", sec.value("island.edge", "top"))
                        readonly property bool on: modelData === sec.spot
                        width: 26
                        height: 18
                        Rectangle {
                            visible: !parent.blocked
                            anchors.centerIn: parent
                            width: parent.on ? 14 : parent.island ? 12 : 8
                            height: parent.on ? 8 : 6
                            radius: height / 2
                            color: parent.on ? sec.text.accent
                                 : (spotArea.containsMouse ? Qt.alpha(sec.text.primary, 0.5)
                                                           : Qt.alpha(sec.text.primary, parent.island ? 0.35 : 0.2))
                        }
                        MouseArea {
                            id: spotArea
                            anchors.fill: parent
                            enabled: !parent.blocked
                            hoverEnabled: true
                            onClicked: sec.placeAt(parent.modelData)
                        }
                        IconTip {
                            text: parent.island ? qsTr("Na ilha") : ""
                            hovered: spotArea.containsMouse && parent.island
                            tokens: Config.tokens
                        }
                    }
                }
            }
        }
    }
    SettingNote {
        section: "Funcionalidades · Áreas de trabalho"
        text: qsTr("As áreas são as do Windows (Win+Tab): clicar numa troca, o + cria outra. "
            + "O meio da mini tela é a ilha; o resto, um lugar da borda. Na borda, o traço mostra o número da área atual.")
    }
}
