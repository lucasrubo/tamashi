import QtQuick
import Tamashi

// Config > Sistema: barra de tarefas, bordas, início com o Windows e
// relatórios de erro.
ConfigSection {
    id: sec

    // Os nomes ficam no próprio idioma: quem caiu no errado acha o seu.
    SettingRow {
        label: qsTr("Idioma")
        section: "Sistema"
        keywords: "idioma language língua inglês english português portuguese"
        Choice {
            options: [{ label: "Português", value: "pt-BR" }, { label: "English", value: "en" }]
            current: Language.current
            onPicked: value => sec.set("language", value)
        }
    }
    SettingRow {
        label: qsTr("Bordas das janelas")
        section: "Sistema"
        Choice {
            options: [{ label: qsTr("Sem borda"), value: "none" }, { label: qsTr("Padrão"), value: "default" }]
            current: sec.value("windowBorders", "default")
            onPicked: value => sec.set("windowBorders", value)
        }
    }
    SettingRow {
        label: qsTr("Iniciar com o Windows")
        section: "Sistema"
        Toggle {
            checked: Shell.autostart
            onToggled: value => Shell.autostart = value
        }
    }
    // Com um app de administrador na frente (Gerenciador de Tarefas, jogos
    // com anti-cheat) o Windows esconde as teclas do Tamashi comum, e o
    // Alt+Tab e o Win+Tab dele apareciam. Elevado, o Tamashi vê tudo; o que
    // a ilha abre continua comum.
    SettingRow {
        id: adminRow
        label: qsTr("Funcionar sobre apps de administrador")
        section: "Sistema"
        keywords: "admin administrador elevado uac alt tab win tab jogos gerenciador de tarefas atalhos"
        Toggle {
            checked: Shell.adminMode
            onToggled: value => Shell.adminMode = value
        }
    }
    SettingNote {
        target: adminRow
        section: "Sistema"
        // Ligado sem subir elevado: aviso que pede ação, fica escrito.
        pinned: Shell.adminMode && !Shell.elevated
        color: pinned ? sec.text.accent : sec.text.secondary
        text: Shell.adminMode && !Shell.elevated
              ? qsTr("O modo administrador está ligado, mas esta cópia do Tamashi não subiu elevada. Desligue e ligue de novo para refazer.")
              : qsTr("Alt+Tab, Win+Tab e a tecla Windows também sobre o Gerenciador de Tarefas e jogos que rodam como administrador. O Windows pede confirmação uma vez; os apps abertos pela ilha continuam sem administrador.")
    }
    SettingRow {
        label: qsTr("Esconder a barra de tarefas")
        section: "Sistema"
        keywords: "taskbar barra do windows"
        Toggle {
            checked: sec.value("taskbar.takeOver", true)
            onToggled: value => sec.set("taskbar.takeOver", value)
        }
    }
    // A barra escondida ainda reserva a faixa dela: janelas maximizadas
    // param antes da moldura. Só o Configurações do Windows liga o
    // "ocultar automaticamente", que libera o espaço.
    SettingRow {
        id: taskbarGapRow
        property bool reserves: Shell.taskbarReservesSpace()
        available: reserves
        label: qsTr("Barra do Windows ocupando espaço")
        section: "Sistema"
        Timer {
            interval: 2000
            repeat: true
            // Só com a Config à mostra.
            running: sec.tab.section === "Sistema" || sec.tab.filtering
            onTriggered: taskbarGapRow.reserves = Shell.taskbarReservesSpace()
        }
        PillButton {
            label: qsTr("Ligar ocultar automaticamente")
            accent: true
            onClicked: Shell.openTaskbarSettings()
        }
    }
    // Desligado, o app não manda nada (ping, crashes nem log); o log e os
    // relatórios continuam só no PC.
    SettingRow {
        label: qsTr("Enviar relatórios de erro")
        section: "Sistema"
        keywords: "diagnóstico crash log privacidade dados"
        Toggle {
            checked: sec.value("diagnostics.enabled", true)
            onToggled: value => sec.set("diagnostics.enabled", value)
        }
    }
}
