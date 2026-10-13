import QtQuick
import Tamashi

// Aba Controles: volume, brilho do monitor, Wi-Fi e Bluetooth.
Item {
    id: tab

    required property var tokens
    required property real layoutWidth
    signal done()

    readonly property var text: tokens.text
    readonly property string iconFont: "Segoe Fluent Icons"

    implicitHeight: column.implicitHeight

    // Arrastando uma barra o mouse sai da ilha; a ilha lê isto para não
    // fechar no meio do arraste.
    readonly property bool busy: volumeRow.pressed || brightnessRow.pressed

    Component.onCompleted: Controls.refresh()

    component Glyph: Text {
        font.family: tab.iconFont
        font.pixelSize: 16
        color: tab.text.primary
    }

    // Barra deslizante 0..1: arrastar, clicar ou rolar a roda.
    component Slider: Item {
        id: slider
        property real value: 0
        readonly property alias pressed: area.pressed
        signal moved(real value)
        height: 24

        function pick(x) { slider.moved(Math.max(0, Math.min(1, x / width))) }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 6
            radius: 3
            color: Qt.alpha(tab.text.primary, 0.12)
            Rectangle {
                width: parent.width * slider.value
                height: parent.height
                radius: parent.radius
                color: tab.text.accent
            }
        }
        Rectangle {
            x: slider.width * slider.value - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: area.pressed || area.containsMouse ? 16 : 12
            height: width
            radius: width / 2
            color: tab.text.primary
            Behavior on width { NumberAnimation { duration: 100 } }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            onPressed: mouse => slider.pick(mouse.x)
            onPositionChanged: mouse => { if (pressed) slider.pick(mouse.x) }
        }
        WheelHandler {
            onWheel: event => slider.moved(Math.max(0, Math.min(1, slider.value + event.angleDelta.y / 1200)))
        }
    }

    component ControlRow: Row {
        id: controlRow
        required property string glyph
        required property real value
        readonly property alias pressed: rowSlider.pressed
        property bool dimmed: false
        signal moved(real value)
        signal glyphClicked()
        spacing: 12
        width: column.width

        Item {
            width: 28
            height: 28
            anchors.verticalCenter: parent.verticalCenter
            Rectangle {
                anchors.fill: parent
                radius: 14
                color: glyphArea.containsMouse ? Qt.alpha(tab.text.primary, 0.1) : "transparent"
            }
            Glyph {
                anchors.centerIn: parent
                text: controlRow.glyph
                color: controlRow.dimmed ? tab.text.secondary : tab.text.primary
            }
            MouseArea {
                id: glyphArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: controlRow.glyphClicked()
            }
        }
        Slider {
            id: rowSlider
            anchors.verticalCenter: parent.verticalCenter
            width: controlRow.width - 28 - 44 - 2 * controlRow.spacing
            value: controlRow.value
            opacity: controlRow.dimmed ? 0.5 : 1
            onMoved: value => controlRow.moved(value)
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            horizontalAlignment: Text.AlignRight
            text: Math.round(controlRow.value * 100) + "%"
            color: tab.text.secondary
            font.pixelSize: 12
        }
    }

    component RadioTile: Rectangle {
        id: radioTile
        required property string glyph
        required property string label
        required property bool on
        signal toggled(bool on)
        width: (column.width - 8) / 2
        height: 52
        radius: 14
        color: on ? Qt.alpha(tab.text.accent, tileArea.containsMouse ? 0.32 : 0.22)
                  : Qt.alpha(tab.text.primary, tileArea.containsMouse ? 0.09 : 0.05)
        border.width: 1
        border.color: on ? Qt.alpha(tab.text.accent, 0.5) : Qt.alpha(tab.text.primary, 0.08)
        Behavior on color { ColorAnimation { duration: 120 } }

        Glyph {
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            text: radioTile.glyph
            color: radioTile.on ? tab.text.accent : tab.text.secondary
        }
        Column {
            x: 46
            anchors.verticalCenter: parent.verticalCenter
            Text {
                text: radioTile.label
                color: tab.text.primary
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }
            Text {
                text: radioTile.on ? "Ligado" : "Desligado"
                color: tab.text.secondary
                font.pixelSize: 11
            }
        }
        MouseArea {
            id: tileArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: radioTile.toggled(!radioTile.on)
        }
    }

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(440, tab.layoutWidth)
        spacing: 10

        // Glifos: E767 volume, E74F mudo, E706 brilho, E701 Wi-Fi, E702 Bluetooth.
        ControlRow {
            id: volumeRow
            glyph: Controls.muted ? "" : ""
            value: Controls.volume
            dimmed: Controls.muted
            onMoved: value => Controls.volume = value
            onGlyphClicked: Controls.muted = !Controls.muted
        }
        Text {
            x: 40
            visible: Controls.outputName !== ""
            text: Controls.outputName
            color: tab.text.secondary
            font.pixelSize: 11
            elide: Text.ElideRight
            width: column.width - x
        }
        ControlRow {
            id: brightnessRow
            visible: Controls.brightnessAvailable
            glyph: ""
            value: Controls.brightness / 100
            onMoved: value => Controls.brightness = Math.round(value * 100)
        }

        Row {
            spacing: 8
            visible: Controls.wifiAvailable || Controls.bluetoothAvailable
            RadioTile {
                visible: Controls.wifiAvailable
                glyph: ""
                label: "Wi-Fi"
                on: Controls.wifiOn
                onToggled: on => Controls.wifiOn = on
            }
            RadioTile {
                visible: Controls.bluetoothAvailable
                glyph: ""
                label: "Bluetooth"
                on: Controls.bluetoothOn
                onToggled: on => Controls.bluetoothOn = on
            }
        }

        Text {
            anchors.right: parent.right
            text: "Mais em Configurações rápidas"
            color: moreArea.containsMouse ? tab.text.accent : tab.text.secondary
            font.pixelSize: 12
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
