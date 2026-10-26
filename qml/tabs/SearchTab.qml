import QtQuick
import QtQuick.Window
import Tamashi

// Aba Pesquisa: digita, setas escolhem, Enter abre, Esc fecha a ilha.
FocusScope {
    id: tab

    required property var tokens
    required property real layoutWidth
    signal done()

    readonly property var text: tokens.text
    readonly property real rowHeight: 36
    property int selected: 0

    // Digitando ou nas setas, a lista muda embaixo do mouse parado e o hover
    // roubava a seleção. Só o mouse se mexendo de verdade (posição na tela
    // diferente da última) escolhe a linha.
    property point lastMouse: Qt.point(-1, -1)
    property bool mouseIdle: true
    function keyboardNav() { mouseIdle = true }
    function hoverSelect(i, p) {
        const moved = p.x !== lastMouse.x || p.y !== lastMouse.y
        const first = mouseIdle
        lastMouse = p
        mouseIdle = false
        if (moved && !first)
            selected = i
    }

    // Menu do clique direito aberto: a ilha não fecha sozinha.
    readonly property bool busy: contextMenu.visible
    function closeMenu() { contextMenu.visible = false }

    // Sem texto, os abertos e recentes viram bolhas numa faixa só: a lista
    // inteira deixava a ilha enorme para quem ainda não pesquisou nada.
    readonly property bool bubbles: input.text === ""
    readonly property real bubbleSize: 44
    function rowAt(i) { return bubbles ? bubbleRepeater.itemAt(i) : list.itemAtIndex(i) }

    implicitHeight: field.height + (list.count === 0 ? 0 : bubbles ? 12 + bubbleFlow.height : 8 + list.count * rowHeight)
    implicitWidth: field.width

    // Cada abertura começa do zero (o Loader mantém a aba carregada).
    function focusInput() {
        input.text = ""
        tab.selected = 0
        tab.keyboardNav()
        Search.refreshIndex()
        input.forceActiveFocus()
    }

    // Win e sair digitando: o texto chega antes do foco e entra aqui.
    function appendText(t) {
        input.text += t
        input.cursorPosition = input.text.length
    }

    // Tira dos Recentes; false se a linha não for um recente.
    function forget(i) {
        const item = tab.rowAt(i)
        if (!item || !item.recent)
            return false
        Search.forget(i)
        tab.selected = Math.max(0, Math.min(tab.selected, list.count - 1))
        return true
    }

    function run(i) {
        // A conta só copia: aí o foco volta para onde a pessoa vai colar.
        const item = tab.rowAt(i)
        if (item && item.kind !== "calc")
            Shell.handOffForeground()
        if (Search.launch(i))
            tab.done()
    }

    Component.onCompleted: {
        // Garante a lista de janelas criada: a Pesquisa também mostra elas.
        Windows.count
        Search.query = ""
        Search.refreshIndex()
    }

    Rectangle {
        id: field
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(560, tab.layoutWidth)
        height: 44
        radius: 22
        color: Qt.alpha(tab.text.primary, 0.06)
        border.width: 1
        border.color: input.activeFocus ? Qt.alpha(tab.text.accent, 0.5) : Qt.alpha(tab.text.primary, 0.08)

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            verticalAlignment: TextInput.AlignVCenter
            color: tab.text.primary
            selectionColor: Qt.alpha(tab.text.accent, 0.4)
            font.pixelSize: 15
            focus: true
            clip: true
            selectByMouse: true

            onTextChanged: {
                Search.query = text
                tab.selected = 0
                tab.keyboardNav()
            }
            Keys.onDownPressed: { tab.keyboardNav(); tab.selected = Math.min(tab.selected + 1, list.count - 1) }
            Keys.onUpPressed: { tab.keyboardNav(); tab.selected = Math.max(tab.selected - 1, 0) }
            // Nas bolhas, os lados também andam (sem texto o cursor não tem para onde ir).
            Keys.onRightPressed: event => {
                if (!tab.bubbles) { event.accepted = false; return }
                tab.keyboardNav()
                tab.selected = Math.min(tab.selected + 1, list.count - 1)
            }
            Keys.onLeftPressed: event => {
                if (!tab.bubbles) { event.accepted = false; return }
                tab.keyboardNav()
                tab.selected = Math.max(tab.selected - 1, 0)
            }
            Keys.onReturnPressed: tab.run(tab.selected)
            Keys.onEnterPressed: tab.run(tab.selected)
            Keys.onEscapePressed: tab.done()
            // Delete tira dos Recentes o item escolhido (com o texto vazio
            // ou o cursor no fim, para não brigar com apagar letras).
            Keys.onDeletePressed: event => {
                if (cursorPosition === text.length && tab.forget(tab.selected))
                    return
                event.accepted = false
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: input.x
            visible: input.text.length === 0
            // Na ilha estreita (laterais), a dica curta: a longa era cortada.
            text: tab.layoutWidth < 420 ? qsTr("Pesquisar apps ou na web") : qsTr("Pesquisar apps, fazer uma conta ou buscar na web")
            color: tab.text.secondary
            font.pixelSize: 15
        }
    }

    ListView {
        id: list
        anchors.top: field.bottom
        anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: field.width
        visible: !tab.bubbles
        height: visible ? count * tab.rowHeight : 0
        interactive: false
        model: Search

        delegate: Rectangle {
            id: row
            required property int index
            required property string name
            required property string kind
            required property string icon
            required property string detail
            required property bool recent
            readonly property bool hovered: rowArea.containsMouse || forgetArea.containsMouse
            // Recentes mais apagados, para separar dos resultados; a linha
            // escolhida volta inteira.
            readonly property real contentOpacity: recent && index !== tab.selected ? 0.55 : 1

            width: list.width
            height: tab.rowHeight
            radius: 12
            color: index === tab.selected ? Qt.alpha(tab.text.accent, 0.16) : "transparent"

            Image {
                id: appIcon
                opacity: row.contentOpacity
                anchors.verticalCenter: parent.verticalCenter
                x: 14
                width: 22
                height: 22
                visible: row.kind === "app" || row.kind === "file" || row.kind === "window"
                source: row.icon
                sourceSize: Qt.size(48, 48)
                asynchronous: true
                smooth: true
                mipmap: true
            }
            Text {
                anchors.centerIn: appIcon
                opacity: row.contentOpacity
                visible: !appIcon.visible
                text: row.kind === "calc" ? "=" : row.kind === "setting" ? "\uE713" : "↗"
                font.family: row.kind === "setting" ? "Segoe Fluent Icons" : Qt.application.font.family
                color: tab.text.accent
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                x: 48
                width: parent.width - x - detailText.implicitWidth - (forgetButton.visible ? forgetButton.width + 6 : 0) - 28
                text: row.name
                opacity: row.contentOpacity
                color: tab.text.primary
                font.pixelSize: 14
                font.weight: row.kind === "calc" ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
            }
            Text {
                id: detailText
                opacity: row.contentOpacity
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: forgetButton.visible ? forgetButton.left : parent.right
                anchors.rightMargin: forgetButton.visible ? 6 : 14
                text: row.kind === "calc" ? qsTr("Enter copia")
                    : row.kind === "window" ? qsTr("Aberta · %1").arg(row.detail)
                    : row.recent ? qsTr("Recente · %1").arg(row.detail) : row.detail
                color: tab.text.secondary
                font.pixelSize: 12
            }
            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPositionChanged: mouse => tab.hoverSelect(row.index, rowArea.mapToGlobal(mouse.x, mouse.y))
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        const p = rowArea.mapToGlobal(mouse.x, mouse.y)
                        contextMenu.openFor(row.index, p.x, p.y)
                    } else {
                        tab.run(row.index)
                    }
                }
            }
            // Recente com o mouse em cima: × tira da lista.
            Rectangle {
                id: forgetButton
                visible: row.recent && row.hovered
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: 8
                width: 22
                height: 22
                radius: 11
                color: forgetArea.containsMouse ? Qt.alpha(tab.text.primary, 0.14) : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: "\u2715"
                    color: forgetArea.containsMouse ? tab.text.primary : tab.text.secondary
                    font.pixelSize: 10
                }
                MouseArea {
                    id: forgetArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: tab.forget(row.index)
                }
            }
        }
    }

    Flow {
        id: bubbleFlow
        visible: tab.bubbles
        anchors.top: field.bottom
        anchors.topMargin: 12
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 8
        width: Math.min(field.width, Math.max(0, list.count * (tab.bubbleSize + spacing) - spacing))
        Repeater {
            id: bubbleRepeater
            model: tab.bubbles ? Search : null
            delegate: Rectangle {
                id: bubble
                required property int index
                required property string name
                required property string kind
                required property string icon
                required property string detail
                required property bool recent
                readonly property bool on: index === tab.selected
                width: tab.bubbleSize
                height: width
                radius: width / 2
                color: on ? Qt.alpha(tab.text.accent, 0.2)
                     : bubbleArea.containsMouse ? Qt.alpha(tab.text.primary, 0.1) : Qt.alpha(tab.text.primary, 0.05)
                border.width: on ? 1 : 0
                border.color: Qt.alpha(tab.text.accent, 0.5)
                Image {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    // Recentes mais apagados, como na lista.
                    opacity: bubble.recent && !bubble.on ? 0.6 : 1
                    source: bubble.icon
                    sourceSize: Qt.size(48, 48)
                    asynchronous: true
                    smooth: true
                    mipmap: true
                }
                // Janela aberta: ponto embaixo, como na barra do Windows.
                Rectangle {
                    visible: bubble.kind === "window"
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    width: 5
                    height: 5
                    radius: 2.5
                    color: tab.text.accent
                }
                IconTip {
                    anchors.fill: parent
                    text: bubble.kind === "window" ? qsTr("%1 · aberta").arg(bubble.name) : bubble.name
                    hovered: bubbleArea.containsMouse
                    tokens: tab.tokens
                }
                MouseArea {
                    id: bubbleArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPositionChanged: mouse => tab.hoverSelect(bubble.index, bubbleArea.mapToGlobal(mouse.x, mouse.y))
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            const p = bubbleArea.mapToGlobal(mouse.x, mouse.y)
                            contextMenu.openFor(bubble.index, p.x, p.y)
                        } else {
                            tab.run(bubble.index)
                        }
                    }
                }
            }
        }
    }

    // Clique direito num app ou arquivo: abrir, como administrador, local do
    // arquivo... Numa janela própria (como o menu da aba Apps), que pode
    // passar da ilha. Fecha com um clique fora ou a ilha perdendo o foco.
    MouseArea {
        anchors.fill: parent
        z: 9
        visible: contextMenu.visible
        acceptedButtons: Qt.AllButtons
        onPressed: contextMenu.visible = false
    }
    Connections {
        target: Qt.application
        function onStateChanged() { contextMenu.visible = false }
    }
    Connections {
        target: Shell
        enabled: contextMenu.visible
        function onPressedOutside() { contextMenu.visible = false }
    }
    Connections {
        target: Search
        // A lista mudou (digitou, achou arquivos): a linha do menu não é mais a mesma.
        function onQueryChanged() { contextMenu.visible = false }
    }
    Window {
        id: contextMenu
        property int row: -1
        property var actions: []
        transientParent: tab.Window.window
        screen: tab.Window.window ? tab.Window.window.screen : Qt.application.screens[0]
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.Tool | Qt.WindowDoesNotAcceptFocus
        color: "transparent"
        visible: false
        onVisibleChanged: Shell.watchPressOutside(contextMenu, visible)
        Component.onDestruction: Shell.watchPressOutside(contextMenu, false)
        width: 230
        height: 8 + actions.length * 30

        // x, y: ponto do clique na tela (px lógicos).
        function openFor(i, x, y) {
            const items = Search.actions(i)
            if (items.length === 0)
                return
            row = i
            actions = items
            // Dentro da área útil da tela; sem espaço embaixo, abre para cima.
            const m = 8
            const area = Shell.availableGeometry(tab.Window.window)
            const right = area.x + area.width - m
            const bottom = area.y + area.height - m
            contextMenu.x = Math.max(area.x + m, Math.min(x, right - width))
            contextMenu.y = Math.max(area.y + m, y + height > bottom ? y - height : y)
            contextMenu.show()
            contextMenu.raise()
        }
        function run(what) {
            visible = false
            if (what !== "copyPath")
                Shell.handOffForeground()
            if (Search.runAction(row, what) && what !== "copyPath")
                tab.done()
        }

        Rectangle {
            anchors.fill: parent
            radius: 12
            color: tab.tokens.scheme === "light" ? tab.tokens.surface : Qt.darker(tab.tokens.frame.color, 0.85)
            border.width: 1
            border.color: Qt.alpha(tab.text.primary, 0.1)
        }
        Column {
            id: menuColumn
            x: 4
            y: 4
            width: contextMenu.width - 8
            Repeater {
                model: contextMenu.actions
                delegate: Rectangle {
                    required property var modelData
                    width: menuColumn.width
                    height: 30
                    radius: 8
                    color: itemArea.containsMouse ? Qt.alpha(tab.text.accent, 0.16) : "transparent"
                    Text {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.glyph
                        font.family: "Segoe Fluent Icons"
                        font.pixelSize: 12
                        color: parent.modelData.what === "admin" ? tab.text.accent : tab.text.secondary
                    }
                    Text {
                        x: 34
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.label
                        color: tab.text.primary
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: itemArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: contextMenu.run(parent.modelData.what)
                    }
                }
            }
        }
    }
}
