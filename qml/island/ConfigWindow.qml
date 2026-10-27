import QtQuick
import QtQuick.Window
import Tamashi

// Configurações numa janela própria (dentro da ilha ela ficava apertada e
// mudava o tamanho da ilha): arrasta, redimensiona e maximiza pela moldura do
// Tamashi (WindowFrame), sem a barra do Windows. Aceita foco: os campos
// (pesquisa, nome da dock, feedback) digitam direto; Esc fecha.
Window {
    id: win

    required property var host
    readonly property var t: host.t

    // Botão "Organizar widgets" da Config.
    signal organizeRequested()

    transientParent: null
    flags: Qt.Window | Qt.FramelessWindowHint
    color: t.scheme === "light" ? t.surface : t.frame.color
    visible: false
    width: 980
    height: 680
    minimumWidth: 640
    minimumHeight: 420
    title: qsTr("Configurações — Tamashi")

    // section: "Grupo · Item" para abrir direto nele ("" fica onde estava).
    function openAt(section) {
        loader.active = true
        if (section && loader.item)
            loader.item.openSection(section)
        if (!visible) {
            const area = Shell.availableGeometry(host)
            win.x = area.x + Math.max(0, (area.width - width) / 2)
            win.y = area.y + Math.max(0, (area.height - height) / 2)
        }
        showNormal()
        raise()
        requestActivate()
    }

    WindowFrame {
        id: chrome
        window: win
        tokens: win.t
    }

    Loader {
        id: loader
        x: 24
        y: chrome.barHeight + 6
        width: win.width - 48
        height: win.height - y - 20
        active: false
        focus: true
        sourceComponent: ConfigTab {
            tokens: win.t
            shell: Config.shell
            layoutWidth: loader.width
            maxHeight: loader.height
            onOrganizeRequested: win.organizeRequested()
        }
        Keys.onEscapePressed: win.close()
    }
}
