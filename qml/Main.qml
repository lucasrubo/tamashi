import QtQuick
import Tamashi

// Uma moldura com ilha em cada monitor. Monitor ligado ou desligado: a
// janela dele aparece ou some sozinha.
QtObject {
    id: app

    property Instantiator windows: Instantiator {
        model: Qt.application.screens
        delegate: IslandWindow {
            required property var modelData
            targetScreen: modelData
        }
    }
}
