import QtQuick
import Tamashi

// Combobox da Config: mostra a opção escolhida; o clique abre a lista
// embaixo, dentro da própria linha (a linha cresce). Em janela própria ou
// por cima, a lista era cortada pela rolagem da Config e pela borda da ilha.
Item {
    id: choice
    required property var options   // [{label, value}]
    required property var current
    signal picked(var value)
    property bool open: false
    readonly property var text: Config.tokens.text
    readonly property int currentIndex: options.findIndex(o => o.value === current)

    // Larga o bastante para a maior opção, para não mudar de tamanho ao trocar.
    TextMetrics { id: metrics; font.pixelSize: 12 }
    function widest() {
        let w = 0
        for (const o of options) {
            metrics.text = o.label
            w = Math.max(w, metrics.advanceWidth)
        }
        return w
    }
    width: Math.max(140, Math.ceil(widest()) + 52)
    height: field.height + (open ? 4 + list.height : 0)
    // Saiu de vista (outra seção, pesquisa): fecha.
    onVisibleChanged: if (!visible) open = false

    Rectangle {
        id: field
        width: parent.width
        height: 28
        radius: 14
        color: choice.open ? Qt.alpha(choice.text.accent, 0.18)
             : fieldArea.containsMouse ? Qt.alpha(choice.text.primary, 0.07) : Qt.alpha(choice.text.primary, 0.03)
        border.width: 1
        border.color: choice.open ? Qt.alpha(choice.text.accent, 0.5) : Qt.alpha(choice.text.primary, 0.08)
        Text {
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.right: chevron.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            text: choice.currentIndex >= 0 ? choice.options[choice.currentIndex].label : ""
            elide: Text.ElideRight
            color: choice.open ? choice.text.accent : choice.text.primary
            font.pixelSize: 12
        }
        Text {
            id: chevron
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: choice.open ? "" : ""
            font.family: "Segoe Fluent Icons"
            font.pixelSize: 9
            color: choice.text.secondary
        }
        MouseArea {
            id: fieldArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: choice.open = !choice.open
        }
    }

    Rectangle {
        id: list
        visible: choice.open
        y: field.height + 4
        width: parent.width
        height: column.height + 8
        radius: 12
        color: Qt.alpha(choice.text.primary, 0.04)
        border.width: 1
        border.color: Qt.alpha(choice.text.primary, 0.08)
        Column {
            id: column
            x: 4
            y: 4
            width: parent.width - 8
            Repeater {
                model: choice.options
                delegate: Rectangle {
                    id: option
                    required property var modelData
                    required property int index
                    readonly property bool on: index === choice.currentIndex
                    width: column.width
                    height: 26
                    radius: 9
                    color: on ? Qt.alpha(choice.text.accent, 0.18)
                         : optionArea.containsMouse ? Qt.alpha(choice.text.primary, 0.07) : "transparent"
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        text: option.modelData.label
                        elide: Text.ElideRight
                        color: option.on ? choice.text.accent : choice.text.primary
                        font.pixelSize: 12
                        font.weight: option.on ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        id: optionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            choice.open = false
                            if (!option.on)
                                choice.picked(option.modelData.value)
                        }
                    }
                }
            }
        }
    }
}
