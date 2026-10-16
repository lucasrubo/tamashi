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
    readonly property color onAccent: text.onAccent
    readonly property color surface: Qt.alpha(text.primary, 0.06)

    implicitHeight: column.implicitHeight
    implicitWidth: column.width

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
        // Com lista (saídas, aparelhos): a setinha à direita abre e fecha.
        property bool expandable: false
        property bool expanded: false
        // Dica com o mouse em cima (vazio = nenhuma).
        property string tip: ""
        signal clicked()
        signal expandClicked()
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
            anchors.right: tile.expandable ? chevron.left : parent.right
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
            anchors.rightMargin: tile.expandable ? chevron.width : 0
            hoverEnabled: true
            onClicked: tile.clicked()
        }
        IconTip {
            text: tile.tip
            hovered: tileArea.containsMouse
            tokens: tab.tokens
        }
        Item {
            id: chevron
            visible: tile.expandable
            anchors.right: parent.right
            width: 30
            height: parent.height
            Rectangle {
                width: 1
                height: parent.height - 24
                anchors.verticalCenter: parent.verticalCenter
                color: tile.on ? Qt.alpha(tab.onAccent, 0.18) : Qt.alpha(tab.text.primary, 0.1)
            }
            Text {
                anchors.centerIn: parent
                text: "\uE70D"
                rotation: tile.expanded ? 180 : 0
                font.family: tab.iconFont
                font.pixelSize: 10
                color: tile.on ? tab.onAccent : (chevronArea.containsMouse ? tab.text.primary : tab.text.secondary)
                Behavior on rotation { NumberAnimation { duration: 150 } }
            }
            MouseArea {
                id: chevronArea
                anchors.fill: parent
                hoverEnabled: true
                onClicked: tile.expandClicked()
            }
        }
    }

    // Linha de uma lista (saída de som, aparelho Bluetooth).
    component ListRow: Rectangle {
        id: row
        required property string glyph
        required property string label
        property string status: ""
        property bool current: false
        signal clicked()
        width: parent ? parent.width : 0
        height: 34
        radius: 10
        color: current ? Qt.alpha(tab.text.accent, 0.16)
             : rowArea.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : "transparent"
        Text {
            id: rowIcon
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            text: row.glyph
            font.family: tab.iconFont
            font.pixelSize: 13
            color: row.current ? tab.text.accent : tab.text.secondary
        }
        Text {
            anchors.left: rowIcon.right
            anchors.leftMargin: 10
            anchors.right: rowStatus.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: row.label
            color: tab.text.primary
            font.pixelSize: 12
            font.weight: row.current ? Font.DemiBold : Font.Normal
            elide: Text.ElideRight
        }
        Text {
            id: rowStatus
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: row.status
            color: row.current ? tab.text.accent : tab.text.secondary
            font.pixelSize: 11
        }
        MouseArea {
            id: rowArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.clicked()
        }
    }

    // Lista aberta pela setinha de um bloco ("" = nenhuma).
    property string panel: ""
    function togglePanel(name) {
        panel = panel === name ? "" : name
        if (panel === "bluetooth")
            Controls.refreshBluetooth()
        else if (panel === "network")
            Controls.refreshNetworks(true)
    }

    // Fone, headset ou caixa pelo nome: só para escolher o ícone.
    function outputGlyph(name) {
        return /fone|headphone|headset|earbud|buds/i.test(name) ? "\uE7F6" : "\uE7F5"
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
            readonly property int count: (Controls.bluetoothAvailable ? 1 : 0) + (KeyboardLang.canSwitch ? 1 : 0) + 2
            readonly property real tileWidth: (column.width - (count - 1) * spacing) / count

            // Rede: Wi-Fi ou cabo. Com Wi-Fi o bloco liga e desliga o rádio;
            // só com cabo, abre a lista.
            Tile {
                width: tiles.tileWidth
                glyph: Controls.networkWifi || (Controls.wifiAvailable && Controls.networkName === "") ? "\uE701" : "\uE839"
                label: Controls.networkName === "" ? "Rede" : Controls.networkWifi ? "Wi-Fi" : "Ethernet"
                detail: Controls.networkName !== "" ? Controls.networkName
                      : Controls.wifiAvailable && !Controls.wifiOn ? "Wi-Fi desligado" : "Sem internet"
                on: Controls.networkName !== "" || (Controls.wifiAvailable && Controls.wifiOn)
                expandable: true
                expanded: tab.panel === "network"
                onClicked: {
                    if (Controls.wifiAvailable)
                        Controls.wifiOn = !Controls.wifiOn
                    else
                        tab.togglePanel("network")
                }
                onExpandClicked: tab.togglePanel("network")
            }
            Tile {
                visible: Controls.bluetoothAvailable
                width: tiles.tileWidth
                glyph: "\uE702"
                label: "Bluetooth"
                detail: {
                    if (!Controls.bluetoothOn)
                        return "Desligado"
                    const c = Controls.bluetoothDevices.filter(d => d.connected)
                    return c.length === 1 ? c[0].name : c.length > 1 ? c.length + " conectados" : "Ligado"
                }
                on: Controls.bluetoothOn
                expandable: true
                expanded: tab.panel === "bluetooth"
                onClicked: Controls.bluetoothOn = !Controls.bluetoothOn
                onExpandClicked: tab.togglePanel("bluetooth")
            }
            Tile {
                width: tiles.tileWidth
                glyph: Controls.muted ? "\uE74F" : "\uE767"
                label: "Som"
                detail: Controls.muted ? "Mudo" : (Controls.outputName || "Ligado")
                on: !Controls.muted
                expandable: true
                expanded: tab.panel === "audio"
                onClicked: Controls.muted = !Controls.muted
                onExpandClicked: tab.togglePanel("audio")
            }
            // Idioma e layout do teclado (POR · ABNT2, ENG · Internacional):
            // clicar passa para o próximo, como Win+Espaço. Só com mais de um
            // layout instalado. O nome inteiro do layout vai na dica.
            Tile {
                visible: KeyboardLang.canSwitch
                width: tiles.tileWidth
                glyph: ""
                label: "Teclado"
                detail: KeyboardLang.layoutShort !== "" ? KeyboardLang.language + " · " + KeyboardLang.layoutShort
                                                        : KeyboardLang.language
                tip: KeyboardLang.layoutName
                on: false
                onClicked: KeyboardLang.next()
            }
        }

        Rectangle {
            id: listPanel
            visible: tab.panel !== ""
            width: column.width
            height: list.implicitHeight + 12
            radius: 16
            color: tab.surface

            Column {
                id: list
                x: 6
                y: 6
                width: parent.width - 12
                spacing: 2

                // Saídas de som: clicar troca a padrão.
                Repeater {
                    model: tab.panel === "audio" ? Controls.outputs : []
                    delegate: ListRow {
                        required property var modelData
                        glyph: tab.outputGlyph(modelData.name)
                        label: modelData.name
                        current: modelData.current
                        status: modelData.current ? "Em uso" : ""
                        onClicked: Controls.setOutput(modelData.id)
                    }
                }

                // Aparelhos pareados: fone e caixa conectam e desconectam;
                // os outros (mouse, teclado) abrem as Configurações.
                Text {
                    visible: tab.panel === "bluetooth" && !Controls.bluetoothOn
                    x: 12
                    height: 34
                    verticalAlignment: Text.AlignVCenter
                    text: "Bluetooth desligado"
                    color: tab.text.secondary
                    font.pixelSize: 12
                }
                Repeater {
                    model: tab.panel === "bluetooth" && Controls.bluetoothOn ? Controls.bluetoothDevices : []
                    delegate: ListRow {
                        required property var modelData
                        glyph: modelData.audio ? "\uE7F6" : "\uE702"
                        label: modelData.name
                        current: modelData.connected
                        status: modelData.busy ? (modelData.connected ? "Desconectando…" : "Conectando…")
                              : modelData.connected ? "Conectado" : modelData.audio ? "Conectar" : "Pareado"
                        onClicked: {
                            if (modelData.audio)
                                Controls.setBluetoothConnected(modelData.id, !modelData.connected)
                            else {
                                tab.done()
                                Qt.openUrlExternally("ms-settings:bluetooth")
                            }
                        }
                    }
                }

                // Redes: cabo e Wi-Fi. Clicar numa Wi-Fi conecta (ou
                // desconecta a atual); o cabo abre as Configurações.
                Repeater {
                    model: tab.panel === "network" ? Controls.networks : []
                    delegate: ListRow {
                        required property var modelData
                        glyph: modelData.wifi ? "\uE701" : "\uE839"
                        label: modelData.name
                        current: modelData.connected
                        status: modelData.busy ? (modelData.connected ? "Desconectando…" : "Conectando…")
                              : !modelData.wifi ? modelData.detail
                              : modelData.connected ? "Conectado"
                              : modelData.secured ? "Protegida" : "Aberta"
                        onClicked: {
                            if (!modelData.wifi)
                                tab.done()
                            Controls.toggleNetwork(modelData.id)
                        }
                    }
                }
                Text {
                    visible: tab.panel === "network" && Controls.scanning
                    x: 12
                    height: 28
                    verticalAlignment: Text.AlignVCenter
                    text: "Procurando redes Wi-Fi…"
                    color: tab.text.secondary
                    font.pixelSize: 11
                }

                ListRow {
                    glyph: tab.panel === "bluetooth" ? "\uE710" : "\uE713"
                    label: tab.panel === "audio" ? "Configurações de som"
                         : tab.panel === "network" ? "Configurações de rede" : "Adicionar ou gerenciar aparelhos"
                    onClicked: {
                        tab.done()
                        Qt.openUrlExternally(tab.panel === "audio" ? "ms-settings:sound"
                                           : tab.panel === "network" ? "ms-settings:network" : "ms-settings:bluetooth")
                    }
                }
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
