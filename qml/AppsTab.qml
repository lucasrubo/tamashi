import QtQuick
import Tamashi

// Aba Apps: janelas abertas. Clique foca (ou minimiza a que já está em foco),
// botão do meio ou o × fecha. No Win+Tab, a seleção é movida pelo hook
// (Tab/Shift+Tab com o Win segurado) e soltar o Win abre a selecionada.
FocusScope {
    id: tab

    required property var tokens
    // Largura final da ilha aberta: as colunas não mudam durante a mola.
    required property real layoutWidth
    // Nas laterais: lista de cima para baixo, ícone e título lado a lado.
    property bool vertical: false
    // Rolagem, como uma dock: duas fileiras à mostra, as outras embaixo, e a
    // roda do mouse passa de uma em uma.
    property bool scrollRows: false
    readonly property bool rolling: scrollRows && !vertical
    signal activated()
    signal done()

    readonly property var text: tokens.text
    readonly property int columns: vertical ? 1 : Math.max(1, Math.floor(layoutWidth / 96))
    readonly property int maxRows: vertical ? 9 : scrollRows ? 2 : 3
    readonly property int totalRows: Math.max(1, Math.ceil(grid.count / columns))
    readonly property int rows: Math.min(maxRows, totalRows)
    // Rolagem: primeira fileira à mostra e quantas posições existem.
    readonly property int currentRow: Math.round(grid.contentY / grid.cellHeight)
    readonly property int lastRow: Math.max(0, totalRows - rows)

    // Ao abrir a ilha: a janela em foco à mostra (ou o começo), sem animar.
    function revealActive() {
        if (!rolling)
            return
        let row = 0
        for (let i = 0; i < grid.count; ++i) {
            const item = grid.itemAtIndex(i)
            if (item && item.active) { row = Math.floor(i / columns); break }
        }
        rowScroll.stop()
        grid.contentY = Math.min(row, lastRow) * grid.cellHeight
    }

    function showRow(row) {
        row = Math.max(0, Math.min(lastRow, row))
        rowScroll.stop()
        rowScroll.to = row * grid.cellHeight
        rowScroll.start()
    }

    // Garante a fileira de um índice à mostra (Win+Tab, setas).
    function revealIndex(i) {
        const row = Math.floor(i / columns)
        if (row < currentRow)
            showRow(row)
        else if (row >= currentRow + rows)
            showRow(row - rows + 1)
    }
    implicitHeight: rows * grid.cellHeight
    // Só a largura dos blocos (e dos pontinhos da rolagem).
    implicitWidth: vertical ? layoutWidth
        : Math.max(1, Math.min(grid.count, columns)) * grid.cellWidth + (rolling && lastRow > 0 ? 24 : 0)

    // -1 = sem seleção de teclado (uso só com o mouse).
    property int selected: -1

    // Win+Tab: começa na janela seguinte à que está em foco.
    function beginSelection() {
        let current = -1
        for (let i = 0; i < grid.count; ++i) {
            const item = grid.itemAtIndex(i)
            if (item && item.active) { current = i; break }
        }
        selected = grid.count === 0 ? -1 : (current + 1) % grid.count
    }
    function move(delta) {
        if (grid.count === 0)
            return
        selected = ((selected < 0 ? 0 : selected) + delta + grid.count) % grid.count
        if (rolling)
            revealIndex(selected)
        else
            grid.positionViewAtIndex(selected, GridView.Contain)
    }
    function open(i) {
        const item = grid.itemAtIndex(i)
        if (!item)
            return
        Windows.activate(item.hwnd)
        tab.activated()
    }

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Right: move(1); break
        case Qt.Key_Left: move(-1); break
        case Qt.Key_Down: move(tab.columns); break
        case Qt.Key_Up: move(-tab.columns); break
        case Qt.Key_Tab: move(1); break
        case Qt.Key_Backtab: move(-1); break
        case Qt.Key_Return:
        case Qt.Key_Enter: open(selected); break
        case Qt.Key_Delete: {
            const item = grid.itemAtIndex(selected)
            if (item) Windows.close(item.hwnd)
            break
        }
        case Qt.Key_Escape: tab.done(); break
        default: return
        }
        event.accepted = true
    }

    GridView {
        id: grid
        // Só a largura dos itens, centralizada: poucos apps ficam no meio.
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        // Rolagem: a ilha pode ser mais alta que as fileiras (Alma, botões dos
        // cantos); sem prender a altura a fileira seguinte vazaria.
        anchors.bottom: tab.rolling ? undefined : parent.bottom
        height: tab.rolling ? tab.rows * cellHeight : undefined
        // Todos os blocos criados: revealActive acha a janela em foco mesmo
        // fora da vista.
        cacheBuffer: tab.rolling ? 4000 : 0
        width: tab.vertical ? tab.layoutWidth : Math.max(1, Math.min(count, tab.columns)) * cellWidth
        clip: true
        model: Windows
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: tab.vertical ? tab.layoutWidth : 96
        cellHeight: tab.vertical ? 44 : 84
        // Rolagem: sem arrastar, a roda troca de fileira inteira.
        interactive: !tab.rolling

        NumberAnimation on contentY {
            id: rowScroll
            running: false
            duration: 220
            easing.type: Easing.OutCubic
        }
        WheelHandler {
            enabled: tab.rolling && tab.lastRow > 0
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            // Touchpad manda rajadas pequenas: acumula até um "dente" da roda.
            property real pending: 0
            onWheel: event => {
                pending += event.angleDelta.y
                if (Math.abs(pending) < 120)
                    return
                const step = pending < 0 ? 1 : -1
                pending = 0
                tab.showRow((rowScroll.running ? rowScroll.to / grid.cellHeight : tab.currentRow) + step)
            }
        }

        delegate: Item {
            id: tile
            required property int index
            required property var hwnd
            required property string title
            required property string app
            required property string icon
            required property bool active
            required property bool minimized
            readonly property bool picked: index === tab.selected

            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: tab.vertical ? 2 : 4
                radius: tab.vertical ? 12 : 14
                color: tile.picked ? Qt.alpha(tab.text.accent, 0.28)
                     : tile.active ? Qt.alpha(tab.text.accent, 0.16)
                     : (area.containsMouse ? Qt.alpha(tab.text.primary, 0.07) : "transparent")
                border.width: tile.active || tile.picked ? 1 : 0
                border.color: Qt.alpha(tab.text.accent, tile.picked ? 0.8 : 0.45)
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            Image {
                id: iconImage
                x: tab.vertical ? 12 : (parent.width - width) / 2
                y: tab.vertical ? (parent.height - height) / 2 : 12
                width: tab.vertical ? 24 : 28
                height: width
                source: tile.icon
                sourceSize: Qt.size(64, 64)
                asynchronous: true
                smooth: true
                mipmap: true
                opacity: tile.minimized ? 0.5 : 1
            }

            Text {
                x: tab.vertical ? iconImage.x + iconImage.width + 10 : 7
                y: tab.vertical ? (parent.height - height) / 2 : iconImage.y + iconImage.height + 6
                width: tab.vertical ? parent.width - x - 34 : parent.width - 14
                horizontalAlignment: tab.vertical ? Text.AlignLeft : Text.AlignHCenter
                text: tile.title
                color: tile.minimized ? tab.text.secondary : tab.text.primary
                font.pixelSize: tab.vertical ? 12 : 11
                wrapMode: tab.vertical ? Text.NoWrap : Text.Wrap
                maximumLineCount: tab.vertical ? 1 : 2
                elide: Text.ElideRight
            }

            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: mouse => {
                    if (mouse.button === Qt.MiddleButton) {
                        Windows.close(tile.hwnd)
                    } else {
                        Windows.activate(tile.hwnd)
                        tab.activated()
                    }
                }
            }

            // Fechar: aparece no hover, por cima da área do bloco.
            Rectangle {
                anchors.top: tab.vertical ? undefined : parent.top
                anchors.verticalCenter: tab.vertical ? parent.verticalCenter : undefined
                anchors.right: parent.right
                anchors.margins: 7
                width: 18
                height: 18
                radius: 9
                visible: area.containsMouse || closeArea.containsMouse
                color: closeArea.containsMouse ? Qt.alpha("#ff6b6b", 0.85) : Qt.alpha(tab.text.primary, 0.12)

                Text {
                    anchors.centerIn: parent
                    text: "×"
                    color: tab.text.primary
                    font.pixelSize: 13
                }
                MouseArea {
                    id: closeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Windows.close(tile.hwnd)
                }
            }
        }
    }

    // Rolagem: pontinhos ao lado dizendo onde está.
    Column {
        visible: tab.rolling && tab.lastRow > 0
        anchors.left: grid.right
        anchors.leftMargin: 6
        anchors.verticalCenter: grid.verticalCenter
        spacing: 4
        Repeater {
            model: tab.lastRow + 1
            delegate: Rectangle {
                required property int index
                readonly property bool here: index === tab.currentRow
                width: 4
                height: here ? 12 : 4
                radius: 2
                color: here ? tab.text.accent : Qt.alpha(tab.text.primary, 0.25)
                Behavior on height { NumberAnimation { duration: 150 } }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    onClicked: tab.showRow(parent.index)
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        visible: grid.count === 0
        text: "Nenhuma janela aberta"
        color: tab.text.secondary
        font.pixelSize: 14
    }
}
