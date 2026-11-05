import QtQuick
import Tamashi

// Config > Funcionalidades > Telas: com mais de um monitor, os widgets da
// borda repetidos em todos ou cada um numa tela, e a ilha em todas ou só
// na principal.
ConfigSection {
    id: sec

    readonly property int screenCount: Qt.application.screens.length
    // Uma tela só: as duas opções não mudam nada (ficam gravadas para quando ligar outra).
    readonly property string oneScreen: screenCount > 1 ? "" : qsTr("Só vale com mais de um monitor conectado.")

    SettingRow {
        id: widgetsRow
        label: qsTr("Widgets em várias telas")
        section: "Funcionalidades · Telas"
        disabledReason: sec.oneScreen
        keywords: "monitor monitores tela repetir estender widgets borda painéis segunda tela"
        Choice {
            options: [{ label: qsTr("Repetir em todas"), value: "repeat" }, { label: qsTr("Estender"), value: "extend" }]
            current: sec.value("screens.widgets", "repeat")
            onPicked: value => sec.set("screens.widgets", value)
        }
    }
    SettingRow {
        label: qsTr("Ilha em")
        section: "Funcionalidades · Telas"
        disabledReason: sec.oneScreen
        keywords: "monitor monitores tela principal todas ilha segunda tela"
        Choice {
            options: [{ label: qsTr("Todas as telas"), value: "all" }, { label: qsTr("Só na principal"), value: "primary" }]
            current: sec.value("screens.island", "all")
            onPicked: value => sec.set("screens.island", value)
        }
    }
    SettingNote {
        target: widgetsRow
        section: "Funcionalidades · Telas"
        text: (sec.screenCount > 1 ? qsTr("%1 telas conectadas.").arg(sec.screenCount) : qsTr("Só uma tela conectada agora."))
            + " " + qsTr("Em Estender, cada widget da borda mora numa tela: o Enviar para (botão direito no painel) mostra "
            + "uma mini tela por monitor. Sem tela escolhida, ou com ela desligada, o widget fica na principal. "
            + "Com a ilha só na principal, as outras telas ficam com a moldura e os widgets mandados para elas.")
    }
}
