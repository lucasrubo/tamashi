import QtQuick
import QtQuick.Window
import Tamashi

// Bolha da esquerda com um item fixado (Pins): app, pasta, arquivo ou
// script pelo ícone; widget (CPU, memória, bateria, mídia) pelo valor.
IslandBubble {
    id: pin

    required property var entry
    required property int index

    readonly property string type: entry.type || "file"
    readonly property string target: entry.target || ""
    // Widget fixado: o nome no idioma de agora (o gravado é o português de quando fixou).
    readonly property string name: type === "widget" ? Panels.nameOf(target) || entry.name || target : entry.name || target
    // Comando escrito na config (não é caminho): sem ícone de arquivo. App
    // da Store fixado pelo menu (shell:AppsFolder\...) tem ícone.
    readonly property bool isPath: /^([a-zA-Z]:\\|\\\\|shell:)/i.test(target)
    // Widgets de CPU, memória e bateria leem o SystemStats.
    readonly property bool needsStats: type === "widget" && ["cpu", "ram", "battery"].indexOf(target) >= 0
    readonly property color accent: host.t.text.accent

    side: -1
    // Nos cantos todas vão para o lado aberto, depois das da direita.
    slot: host.leftSlot(index)
    function tipFor() {
        return type === "script" && output.output !== "" ? name + ": " + output.output
           : type !== "widget" ? name
           : target === "cpu" ? "CPU " + Math.round(SystemStats.cpu * 100) + "%"
           : target === "ram" ? qsTr("Memória %1%").arg(Math.round(SystemStats.ram * 100))
           : target === "battery" ? (SystemStats.battery < 0 ? qsTr("Sem bateria")
                                     : qsTr("Bateria %1%").arg(SystemStats.battery) + (SystemStats.charging ? qsTr(" · carregando") : ""))
           : Media.title !== "" ? Media.title + (Media.artist !== "" ? " · " + Media.artist : "") : qsTr("Mídia")
    }
    onClicked: host.openPin(entry)
    // Arrastar ao longo da borda reorganiza os fixados.
    draggable: true
    onMoved: steps => Pins.move(index, Math.max(0, Math.min(host.leftModel.length - 1, index + steps)))
    tip: dragging ? "" : tipText
    readonly property string tipText: tipFor()

    ScriptOutput {
        id: output
        command: pin.type === "script" ? pin.target : ""
        interval: pin.entry.interval || 0
        active: pin.shown && pin.type === "script"
    }

    // Ícone do item (app, pasta, arquivo, script em arquivo).
    AppIcon {
        anchors.centerIn: parent
        visible: pin.type !== "widget" && pin.isPath
        // Respiro dentro do disco: o ícone não encosta na borda.
        width: 11
        height: 11
        // No tamanho dos pixels da tela: o Windows escolhe a versão certa do
        // ícone (reduzir um de 32 com mipmap borrava).
        sourceSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
        icon: visible ? Pins.iconUrl(pin.target) : ""
        smooth: true
    }
    // Comando sem arquivo: o prompt.
    Text {
        anchors.centerIn: parent
        visible: pin.type === "script" && !pin.isPath
        text: ""
        font.family: "Segoe Fluent Icons"
        font.pixelSize: 11
        color: pin.accent
    }
    // CPU, memória e bateria: o número, na cor de destaque (bateria baixa em
    // vermelho, carregando em verde).
    Text {
        anchors.centerIn: parent
        visible: pin.needsStats
        readonly property int value: pin.target === "cpu" ? Math.round(SystemStats.cpu * 100)
                                   : pin.target === "ram" ? Math.round(SystemStats.ram * 100)
                                   : SystemStats.battery
        text: value < 0 ? "—" : value
        color: pin.target === "battery" && SystemStats.charging ? "#88e7c0"
             : pin.target === "battery" && value >= 0 && value <= 15 ? "#ff4730" : pin.accent
        font.pixelSize: value >= 100 ? 8 : 10
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
    }
    // Mídia: a capa do que toca; sem nada, a nota.
    Image {
        anchors.centerIn: parent
        visible: pin.type === "widget" && pin.target === "media" && Media.cover !== ""
        width: 11
        height: 11
        source: visible ? Media.cover : ""
        fillMode: Image.PreserveAspectCrop
        smooth: true
        mipmap: true
    }
    Text {
        anchors.centerIn: parent
        visible: pin.type === "widget" && pin.target === "media" && Media.cover === ""
        text: ""
        font.family: "Segoe Fluent Icons"
        font.pixelSize: 10
        color: pin.accent
    }
}
