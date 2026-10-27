import QtQuick
import QtQuick.Window
import Tamashi

// Notas em tela cheia: uma janela que maximiza e redimensiona, com a aba
// Notas inteira. Sem a barra de título do Windows: a moldura é a nossa
// (WindowFrame). Minimizar devolve para onde ela estava: o lugar
// da borda (o widget abre) ou a ilha (na aba Notas). Sem dono: não fica por
// cima de tudo como a moldura.
Window {
    id: win

    required property var host
    // De onde veio: um lugar da borda ("top-right"...) ou "" (a ilha).
    property string from: ""
    property string path: ""

    transientParent: null
    title: qsTr("Notas — Tamashi")
    flags: Qt.Window | Qt.FramelessWindowHint
    color: "transparent"
    width: 1040
    height: 700
    minimumWidth: 520
    minimumHeight: 360
    visible: false

    function openAt(p, f) {
        path = p
        from = f
        if (loader.item)
            loader.item.open(p)
        loader.active = true
        if (!visible) {
            const area = Shell.availableGeometry(host)
            win.x = area.x + Math.max(0, (area.width - width) / 2)
            win.y = area.y + Math.max(0, (area.height - height) / 2)
        }
        showNormal()
        raise()
        requestActivate()
    }
    // Minimizou: some e volta para o lugar de onde veio.
    function back() {
        if (loader.item)
            loader.item.flush()
        hide()
        if (from !== "") {
            const e = host.edgeItems.find(e => e.corner === from)
            if (e) e.show()
        } else {
            host.showNotesTab()
        }
    }
    onVisibilityChanged: visibility => {
        if (visibility === Window.Minimized)
            Qt.callLater(back)
    }
    onClosing: if (loader.item) loader.item.flush()

    WindowFrame {
        id: chrome
        window: win
        tokens: win.host.t
        title: qsTr("Notas")

        Loader {
            id: loader
            anchors.fill: parent
            anchors.margins: 18
            anchors.topMargin: 0
            active: false
            sourceComponent: NotesTab {
                tokens: win.host.t
                layoutWidth: width
                fill: true
                mode: "window"
                startPath: win.path
            }
        }
    }
}
