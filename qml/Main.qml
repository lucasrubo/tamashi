import QtQuick
import Tamashi

// Uma moldura com ilha em cada monitor. Monitor ligado ou desligado: a
// janela dele aparece ou some sozinha.
QtObject {
    id: app

    // Um item por monitor, pelo nome. Com a lista de telas direto no model,
    // qualquer mudança (standby, tampa, monitor plugado) recriava todas as
    // janelas, às vezes duas vezes seguidas (binding loop no model): pesado
    // e cada janela nova ia somando memória. Aqui só entra ou sai a janela
    // do monitor que mudou; tamanho e lugar o Shell acerta.
    property ListModel screens: ListModel {}

    // Ao bloquear ou desbloquear a tela o Windows refaz os monitores e a
    // lista vem por um instante com itens null: todo uso dela pula esses.
    function screenNamed(name) {
        return Qt.application.screens.find(s => s && s.name === name) || null
    }
    function syncScreens() {
        const now = Qt.application.screens.filter(s => s).map(s => s.name)
        for (let i = screens.count - 1; i >= 0; --i) {
            if (now.indexOf(screens.get(i).screenName) < 0)
                screens.remove(i)
        }
        for (const name of now) {
            let known = false
            for (let i = 0; i < screens.count && !known; ++i)
                known = screens.get(i).screenName === name
            if (!known)
                screens.append({ screenName: name })
        }
    }

    property Connections screenWatch: Connections {
        target: Qt.application
        function onScreensChanged() { app.syncScreens() }
    }
    Component.onCompleted: syncScreens()

    // As janelas de todas as telas (um painel mandado para outra tela abre lá).
    function windowList() {
        const out = []
        for (let i = 0; i < windows.count; ++i)
            if (windows.objectAt(i))
                out.push(windows.objectAt(i))
        return out
    }

    property Instantiator windows: Instantiator {
        model: app.screens
        delegate: IslandWindow {
            required property string screenName
            family: app
            // O monitor saindo: até a janela ir embora, fica no principal.
            targetScreen: app.screenNamed(screenName) || Qt.application.screens[0]
        }
    }
}
