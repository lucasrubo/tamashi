import QtQuick
import Tamashi

// Aba Controles: Wi-Fi, Bluetooth e som em blocos; volume e brilho em barras
// largas; embaixo, o que está tocando (Spotify, YouTube...). Ligado fica
// preenchido com a cor do tema.
Item {
    id: tab

    required property var tokens
    required property real layoutWidth
    signal done()

    readonly property var text: tokens.text
    readonly property string iconFont: "Segoe Fluent Icons"
    // Texto sobre a cor do tema (as cores dos temas são claras).
    readonly property color onAccent: "#16161c"
    readonly property color surface: Qt.alpha(text.primary, 0.06)

    implicitHeight: column.implicitHeight

    // Arrastando uma barra o mouse sai da ilha; a ilha lê isto para não
    // fechar no meio do arraste.
    readonly property bool busy: volumeBar.pressed || brightnessBar.pressed

    Component.onCompleted: Controls.refresh()

    // Bloco liga/desliga: ícone num círculo, nome e estado.
    component Tile: Rectangle {
        id: tile
        required property string glyph
        required property string label
        required property string detail
        required property bool on
        signal clicked()
        height: 54
        radius: 16
        color: on ? Qt.lighter(tab.text.accent, tileArea.containsMouse ? 1.08 : 1)
                  : Qt.alpha(tab.text.primary, tileArea.containsMouse ? 0.1 : 0.06)
        Behavior on color { ColorAnimation { duration: 140 } }

        Rectangle {
            id: bubble
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            height: 32
            radius: 16
            color: tile.on ? Qt.alpha(tab.onAccent, 0.12) : Qt.alpha(tab.text.primary, 0.08)
            Text {
                anchors.centerIn: parent
                text: tile.glyph
                font.family: tab.iconFont
                font.pixelSize: 14
                color: tile.on ? tab.onAccent : tab.text.primary
            }
        }
        Column {
            anchors.left: bubble.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            Text {
                width: parent.width
                text: tile.label
                color: tile.on ? tab.onAccent : tab.text.primary
                font.pixelSize: 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: tile.detail
                color: tile.on ? Qt.alpha(tab.onAccent, 0.7) : tab.text.secondary
                font.pixelSize: 11
                elide: Text.ElideRight
            }
        }
        MouseArea {
            id: tileArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: tile.clicked()
        }
    }

    // Barra larga 0..1: arrastar, clicar ou rolar a roda. O ícone liga e
    // desliga (mudo).
    component Bar: Rectangle {
        id: bar
        required property string glyph
        required property real value
        property bool dimmed: false
        readonly property alias pressed: area.pressed
        signal moved(real value)
        signal glyphClicked()
        height: 36
        radius: 14
        color: tab.surface
        clip: true

        function pick(x) { bar.moved(Math.max(0, Math.min(1, x / width))) }

        Rectangle {
            id: fill
            width: Math.max(bar.radius * 2, bar.width * bar.value)
            height: parent.height
            radius: bar.radius
            color: bar.dimmed ? Qt.alpha(tab.text.accent, 0.35) : tab.text.accent
            Behavior on width { enabled: !area.pressed; NumberAnimation { duration: 120 } }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            onPressed: mouse => {
                if (mouse.x < 40) {
                    bar.glyphClicked()
                    mouse.accepted = false
                    return
                }
                bar.pick(mouse.x)
            }
            onPositionChanged: mouse => { if (pressed) bar.pick(mouse.x) }
        }
        WheelHandler {
            onWheel: event => bar.moved(Math.max(0, Math.min(1, bar.value + event.angleDelta.y / 1200)))
        }
        Text {
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            text: bar.glyph
            font.family: tab.iconFont
            font.pixelSize: 14
            color: fill.width > 30 && !bar.dimmed ? tab.onAccent : tab.text.primary
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(bar.value * 100) + "%"
            font.pixelSize: 12
            font.weight: Font.DemiBold
            color: fill.width > bar.width - 40 && !bar.dimmed ? tab.onAccent : tab.text.primary
        }
    }

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(480, tab.layoutWidth)
        spacing: 8

        // Glifos: E701 Wi-Fi, E702 Bluetooth, E767 volume, E74F mudo, E706 brilho.
        Row {
            id: tiles
            spacing: 8
            readonly property int count: (Controls.wifiAvailable ? 1 : 0) + (Controls.bluetoothAvailable ? 1 : 0) + 1
            readonly property real tileWidth: (column.width - (count - 1) * spacing) / count

            Tile {
                visible: Controls.wifiAvailable
                width: tiles.tileWidth
                glyph: "\uE701"
                label: "Wi-Fi"
                detail: Controls.wifiOn ? "Ligado" : "Desligado"
                on: Controls.wifiOn
                onClicked: Controls.wifiOn = !Controls.wifiOn
            }
            Tile {
                visible: Controls.bluetoothAvailable
                width: tiles.tileWidth
                glyph: "\uE702"
                label: "Bluetooth"
                detail: Controls.bluetoothOn ? "Ligado" : "Desligado"
                on: Controls.bluetoothOn
                onClicked: Controls.bluetoothOn = !Controls.bluetoothOn
            }
            Tile {
                width: tiles.tileWidth
                glyph: Controls.muted ? "\uE74F" : "\uE767"
                label: "Som"
                detail: Controls.muted ? "Mudo" : (Controls.outputName || "Ligado")
                on: !Controls.muted
                onClicked: Controls.muted = !Controls.muted
            }
        }

        Bar {
            id: volumeBar
            width: column.width
            glyph: Controls.muted ? "\uE74F" : "\uE767"
            value: Controls.volume
            dimmed: Controls.muted
            onMoved: value => Controls.volume = value
            onGlyphClicked: Controls.muted = !Controls.muted
        }
        Bar {
            id: brightnessBar
            visible: Controls.brightnessAvailable
            width: column.width
            glyph: "\uE706"
            value: Controls.brightness / 100
            onMoved: value => Controls.brightness = Math.round(value * 100)
        }

        MediaCard {
            visible: Media.available
            width: column.width
            tokens: tab.tokens
        }

        Text {
            anchors.right: parent.right
            text: "Mais em Configurações rápidas"
            color: moreArea.containsMouse ? tab.text.accent : tab.text.secondary
            font.pixelSize: 11
            font.underline: moreArea.containsMouse
            MouseArea {
                id: moreArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    tab.done()
                    Tray.openQuickSettings()
                }
            }
        }
    }
}
