pragma ComponentBehavior: Bound

import QtQuick
import Tamashi

// O conteúdo de um painel da ilha fora dela (lugar da borda, popover da
// dock): carrega o componente do painel pelo nome. É um Loader: quem usa lê
// o painel em `item` (busy, wantsKeyboard, focusInput...).
Loader {
    id: content

    property string name: ""
    property var tokens
    property real layoutWidth: 440
    // Notas: larga (pastas, lista e nota lado a lado); numa tela estreita,
    // uma coluna por vez.
    property real wideWidth: 880
    property real maxHeight: 600

    // O painel terminou (abriu algo, escolheu): quem mostra fecha.
    signal done()
    // Notas em tela cheia.
    signal popOut(string path)
    // Quem mostra fecha no done/popOut, e fechar descarrega o painel (o
    // botão da borda zera, o popover da dock some): na hora, o item que
    // avisou (o cartão da notificação) morria com o onClicked dele ainda
    // rodando e o Qt abortava o Tamashi. Avisa na próxima volta.
    function finish() {
        Qt.callLater(() => content.done())
    }

    sourceComponent: componentFor(name)
    function componentFor(name) {
        return name === "media" ? mediaPanel
             : name === "claude" ? claudePanel
             : name === "notifications" ? notificationsPanel
             : name === "tray" ? trayPanel
             : name === "calendar" ? calendarPanel
             : name === "power" ? powerPanel
             : name === "controls" ? controlsPanel
             : name === "notes" ? notesPanel
             : name === "desktops" ? desktopsPanel
             : name === "presets" ? presetsPanel : null
    }

    property Component mediaPanel: Component { MediaCard { tokens: content.tokens; implicitWidth: 380; color: "transparent" } }
    property Component claudePanel: Component {
        ClaudeTab { tokens: content.tokens; layoutWidth: content.layoutWidth; maxHeight: content.maxHeight; onDone: content.finish() }
    }
    property Component notificationsPanel: Component {
        NotificationsTab { tokens: content.tokens; layoutWidth: content.layoutWidth; maxHeight: content.maxHeight; onDone: content.finish() }
    }
    property Component trayPanel: Component { TrayTab { tokens: content.tokens; layoutWidth: content.layoutWidth; onDone: content.finish() } }
    property Component calendarPanel: Component { CalendarTab { tokens: content.tokens; layoutWidth: content.layoutWidth } }
    property Component powerPanel: Component { PowerTab { tokens: content.tokens; layoutWidth: content.layoutWidth; onDone: content.finish() } }
    property Component notesPanel: Component {
        NotesTab {
            tokens: content.tokens
            layoutWidth: content.wideWidth
            mode: "widget"
            maxHeight: content.maxHeight
            onPopOut: path => Qt.callLater(() => content.popOut(path))
        }
    }
    property Component desktopsPanel: Component { DesktopsTab { tokens: content.tokens; layoutWidth: content.layoutWidth; onDone: content.finish() } }
    property Component presetsPanel: Component { PresetsTab { tokens: content.tokens; layoutWidth: 260; onDone: content.finish() } }
    property Component controlsPanel: Component { ControlsTab { tokens: content.tokens; layoutWidth: content.layoutWidth; onDone: content.finish() } }
}
