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

    // Bloco como o das Configurações rápidas do Windows: o botão (ícone; com
    // lista, a setinha à direita abre e fecha) e o nome embaixo, em até duas
    // linhas, sem cortar. O estado (rede, aparelho, saída) vai na dica.
    component Tile: Item {
        id: tile
        required property string glyph
        required property string label
        property string detail: ""
        property bool on: false
        property bool expandable: false
        property bool expanded: false
        // Abre um painel ou página do Windows (setinha discreta no botão).
        property bool opens: false
        signal clicked()
        signal expandClicked()
        width: tiles.tileWidth
        height: tiles.tileHeight

        Rectangle {
            id: button
            width: parent.width
            height: 46
            radius: 12
            color: tile.on ? Qt.lighter(tab.text.accent, tileArea.containsMouse ? 1.08 : 1)
                           : Qt.alpha(tab.text.primary, tileArea.containsMouse ? 0.1 : 0.06)
            Behavior on color { ColorAnimation { duration: 140 } }

            Text {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: tile.expandable ? -chevron.width / 2 : 0
                text: tile.glyph
                font.family: tab.iconFont
                font.pixelSize: 16
                color: tile.on ? tab.onAccent : tab.text.primary
            }
            Text {
                visible: tile.opens && !tile.expandable
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: ""
                font.family: tab.iconFont
                font.pixelSize: 8
                color: tile.on ? Qt.alpha(tab.onAccent, 0.7) : tab.text.secondary
            }
            MouseArea {
                id: tileArea
                anchors.fill: parent
                anchors.rightMargin: tile.expandable ? chevron.width : 0
                hoverEnabled: true
                onClicked: tile.clicked()
            }
            Item {
                id: chevron
                visible: tile.expandable
                anchors.right: parent.right
                width: 30
                height: parent.height
                Rectangle {
                    width: 1
                    height: parent.height - 20
                    anchors.verticalCenter: parent.verticalCenter
                    color: tile.on ? Qt.alpha(tab.onAccent, 0.2) : Qt.alpha(tab.text.primary, 0.1)
                }
                Text {
                    anchors.centerIn: parent
                    text: ""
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
        Text {
            anchors.top: button.bottom
            anchors.topMargin: 6
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: tile.label
            color: tab.text.primary
            font.pixelSize: 11
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        IconTip {
            text: tile.detail
            hovered: tileArea.containsMouse
            tokens: tab.tokens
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

    // Painéis e páginas do Windows: a ilha recolhe antes.
    function openSettings(url) {
        tab.done()
        Qt.openUrlExternally(url)
    }
    function windowsShortcut(which) {
        tab.done()
        Controls.shortcut(which)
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

        // Todas as opções das Configurações rápidas do Windows, quatro por
        // linha. Rede, Bluetooth, Som, Modo avião, Hotspot e Teclado mudam
        // aqui mesmo; as outras abrem o painel (ou a página) do Windows.
        // Glifos: E701 Wi-Fi, E839 cabo, E702 Bluetooth, E767 volume, E74F
        // mudo, E709 avião, E704 hotspot, E8BE folha, E708 lua, E776
        // acessibilidade, ED1E legendas, E72D compartilhar, EC15 transmitir,
        // E7F4 projetar, E765 teclado.
        // Duas linhas por vez (como no Windows): a roda ou os pontinhos à
        // direita passam as páginas. Com tudo à mostra a ilha ficava alta e
        // as barras cobriam a hora.
        Item {
            id: pager
            width: column.width
            height: tiles.pageHeight
            clip: true
            property int page: 0
            readonly property int pages: Math.max(1, Math.ceil((tiles.height + tiles.rowSpacing) / tiles.pageStep))
            onPagesChanged: page = Math.min(page, pages - 1)
            function go(p) { page = Math.max(0, Math.min(pages - 1, p)) }

            WheelHandler {
                enabled: pager.pages > 1
                onWheel: event => pager.go(pager.page + (event.angleDelta.y < 0 ? 1 : -1))
            }

            Grid {
                id: tiles
                columns: 4
                columnSpacing: 8
                rowSpacing: 6
                // Com mais de uma página, a coluna dos pontinhos fica à direita.
                readonly property real dotsWidth: pager.pages > 1 ? 18 : 0
                readonly property real tileWidth: (column.width - dotsWidth - (columns - 1) * columnSpacing) / columns
                readonly property real tileHeight: 46 + 6 + 30
                readonly property real pageHeight: 2 * tileHeight + rowSpacing
                readonly property real pageStep: 2 * (tileHeight + rowSpacing)
                y: -pager.page * pageStep
                Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                // Rede: Wi-Fi ou cabo. Com Wi-Fi o bloco liga e desliga o rádio;
                // só com cabo, abre a lista.
                Tile {
                    glyph: Controls.networkWifi || (Controls.wifiAvailable && Controls.networkName === "") ? "" : ""
                    label: Controls.networkName !== "" ? Controls.networkName
                         : Controls.wifiAvailable && !Controls.wifiOn ? qsTr("Wi-Fi desligado") : qsTr("Sem internet")
                    detail: Controls.networkName === "" ? "" : Controls.networkWifi ? "Wi-Fi" : qsTr("Ethernet")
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
                    glyph: ""
                    label: {
                        if (!Controls.bluetoothOn)
                            return "Bluetooth"
                        const c = Controls.bluetoothDevices.filter(d => d.connected)
                        return c.length === 1 ? c[0].name : c.length > 1 ? c.length + " conectados" : "Bluetooth"
                    }
                    detail: Controls.bluetoothOn ? qsTr("Bluetooth ligado") : qsTr("Bluetooth desligado")
                    on: Controls.bluetoothOn
                    expandable: true
                    expanded: tab.panel === "bluetooth"
                    onClicked: Controls.bluetoothOn = !Controls.bluetoothOn
                    onExpandClicked: tab.togglePanel("bluetooth")
                }
                Tile {
                    glyph: Controls.muted ? "" : ""
                    label: qsTr("Som")
                    detail: Controls.muted ? qsTr("Mudo") : Controls.outputName
                    on: !Controls.muted
                    expandable: true
                    expanded: tab.panel === "audio"
                    onClicked: Controls.muted = !Controls.muted
                    onExpandClicked: tab.togglePanel("audio")
                }
                Tile {
                    visible: Controls.wifiAvailable || Controls.bluetoothAvailable
                    glyph: ""
                    label: qsTr("Modo avião")
                    on: Controls.airplaneOn
                    onClicked: Controls.airplaneOn = !Controls.airplaneOn
                }
                Tile {
                    visible: Controls.hotspotAvailable
                    glyph: ""
                    label: qsTr("Hotspot móvel")
                    on: Controls.hotspotOn
                    onClicked: Controls.hotspotOn = !Controls.hotspotOn
                }
                Tile {
                    glyph: ""
                    label: qsTr("Economia de energia")
                    detail: Controls.energySaverOn ? qsTr("Ligada") : qsTr("Desligada")
                    on: Controls.energySaverOn
                    opens: true
                    onClicked: tab.openSettings("ms-settings:batterysaver")
                }
                Tile {
                    glyph: ""
                    label: qsTr("Luz noturna")
                    opens: true
                    onClicked: tab.openSettings("ms-settings:nightlight")
                }
                Tile {
                    glyph: ""
                    label: qsTr("Acessibilidade")
                    opens: true
                    onClicked: tab.openSettings("ms-settings:easeofaccess")
                }
                Tile {
                    glyph: ""
                    label: qsTr("Legendas ao vivo")
                    detail: "Win + Ctrl + L"
                    onClicked: tab.windowsShortcut("captions")
                }
                Tile {
                    glyph: ""
                    label: qsTr("Compartilhamento por proximidade")
                    opens: true
                    onClicked: tab.openSettings("ms-settings:crossdevice")
                }
                Tile {
                    glyph: ""
                    label: qsTr("Dispositivo de vídeo")
                    detail: qsTr("Transmitir para uma TV ou monitor sem fio (Win + K)")
                    opens: true
                    onClicked: tab.windowsShortcut("cast")
                }
                Tile {
                    glyph: ""
                    label: qsTr("Projetar")
                    detail: "Win + P"
                    opens: true
                    onClicked: tab.windowsShortcut("project")
                }
                // Idioma e layout do teclado (POR · ABNT2, ENG · Internacional):
                // clicar passa para o próximo, como Win+Espaço. Só com mais de um
                // layout instalado. O nome inteiro do layout vai na dica.
                Tile {
                    visible: KeyboardLang.canSwitch
                    glyph: ""
                    label: KeyboardLang.layoutShort !== "" ? KeyboardLang.language + " · " + KeyboardLang.layoutShort
                                                          : KeyboardLang.language
                    detail: KeyboardLang.layoutName
                    onClicked: KeyboardLang.next()
                }
            }

            // Pontinhos: em qual página está; clicar vai para ela.
            Column {
                visible: pager.pages > 1
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Repeater {
                    model: pager.pages
                    delegate: Rectangle {
                        required property int index
                        readonly property bool here: index === pager.page
                        width: 5
                        height: here ? 14 : 5
                        radius: 2.5
                        color: here ? tab.text.accent : Qt.alpha(tab.text.primary, dotArea.containsMouse ? 0.5 : 0.25)
                        Behavior on height { NumberAnimation { duration: 150 } }
                        MouseArea {
                            id: dotArea
                            anchors.fill: parent
                            anchors.margins: -5
                            hoverEnabled: true
                            onClicked: pager.go(parent.index)
                        }
                    }
                }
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
                        status: modelData.current ? qsTr("Em uso") : ""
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
                    text: qsTr("Bluetooth desligado")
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
                        status: modelData.busy ? (modelData.connected ? qsTr("Desconectando…") : qsTr("Conectando…"))
                              : modelData.connected ? qsTr("Conectado") : modelData.audio ? qsTr("Conectar") : qsTr("Pareado")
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
                        status: modelData.busy ? (modelData.connected ? qsTr("Desconectando…") : qsTr("Conectando…"))
                              : !modelData.wifi ? modelData.detail
                              : modelData.connected ? qsTr("Conectado")
                              : modelData.secured ? qsTr("Protegida") : qsTr("Aberta")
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
                    text: qsTr("Procurando redes Wi-Fi…")
                    color: tab.text.secondary
                    font.pixelSize: 11
                }

                ListRow {
                    glyph: tab.panel === "bluetooth" ? "\uE710" : "\uE713"
                    label: tab.panel === "audio" ? qsTr("Configurações de som")
                         : tab.panel === "network" ? qsTr("Configurações de rede") : qsTr("Adicionar ou gerenciar aparelhos")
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
            text: qsTr("Mais em Configurações rápidas")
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
