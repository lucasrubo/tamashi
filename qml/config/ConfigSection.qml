import QtQuick
import Tamashi

// Uma seção da Config (Ilha, Bolhas...): as opções dela, uma embaixo da
// outra. Cada SettingRow se mostra só na seção certa ou na pesquisa.
Column {
    required property var tab
    readonly property var text: tab.text
    // Valor do shell.json (caminho com pontos), ou o padrão.
    function value(path, fallback) {
        return tab.shellValue(path, fallback)
    }
    function set(path, v) {
        Config.setValue("shell", path, v)
    }
    width: tab.listWidth
}
