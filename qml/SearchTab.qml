import QtQuick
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

    implicitHeight: field.height + (list.count > 0 ? 8 + list.count * rowHeight : 0)
    implicitWidth: field.width

    // Cada abertura começa do zero (o Loader mantém a aba carregada).
    function focusInput() {
        input.text = ""
        tab.selected = 0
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
        const item = list.itemAtIndex(i)
        if (!item || !item.recent)
            return false
        Search.forget(i)
        tab.selected = Math.max(0, Math.min(tab.selected, list.count - 1))
        return true
    }

    function run(i) {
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
            }
            Keys.onDownPressed: tab.selected = Math.min(tab.selected + 1, list.count - 1)
            Keys.onUpPressed: tab.selected = Math.max(tab.selected - 1, 0)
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
            text: "Pesquisar apps, fazer uma conta ou buscar na web"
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
        height: count * tab.rowHeight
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

            width: list.width
            height: tab.rowHeight
            radius: 12
            color: index === tab.selected ? Qt.alpha(tab.text.accent, 0.16) : "transparent"

            Image {
                id: appIcon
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
                color: tab.text.primary
                font.pixelSize: 14
                font.weight: row.kind === "calc" ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
            }
            Text {
                id: detailText
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: forgetButton.visible ? forgetButton.left : parent.right
                anchors.rightMargin: forgetButton.visible ? 6 : 14
                text: row.kind === "calc" ? "Enter copia"
                    : row.kind === "window" ? "Aberta · " + row.detail
                    : row.recent ? "Recente · " + row.detail : row.detail
                color: tab.text.secondary
                font.pixelSize: 12
            }
            MouseArea {
                id: rowArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: tab.selected = row.index
                onClicked: tab.run(row.index)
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
}
