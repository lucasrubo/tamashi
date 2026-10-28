pragma ComponentBehavior: Bound

import QtQuick
import Tamashi

// Widget de presets (ilha, borda ou dock): a lista com o ativo marcado; clicar
// troca na hora. Mexeu em algo desde que aplicou: atualizar o preset ou
// guardar como um novo. "Gerenciar" abre Config > Aparência > Presets.
Item {
    id: tab

    required property var tokens
    required property real layoutWidth
    signal done()

    readonly property var text: tokens.text
    readonly property string iconFont: "Segoe Fluent Icons"
    readonly property real rowWidth: Math.min(280, Math.max(220, layoutWidth))
    readonly property var activeEntry: Presets.list.find(p => p.id === Presets.active) || null

    implicitWidth: rowWidth
    implicitHeight: column.implicitHeight

    Column {
        id: column
        width: tab.rowWidth
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 4

        Item {
            width: parent.width
            height: 26
            Text {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                text: qsTr("Presets")
                color: tab.text.secondary
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                visible: Presets.dirty
                text: qsTr("• alterado")
                color: tab.text.accent
                font.pixelSize: 12
            }
        }

        Repeater {
            model: Presets.list
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool active: modelData.id === Presets.active
                width: column.width
                height: 36
                radius: 10
                color: active ? Qt.alpha(tab.text.accent, 0.16)
                     : rowArea.containsMouse ? Qt.alpha(tab.text.primary, 0.08) : "transparent"
                Text {
                    id: mark
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    text: row.active ? "" : ""
                    font.family: tab.iconFont
                    font.pixelSize: 12
                    color: tab.text.accent
                }
                Text {
                    anchors.left: mark.right
                    anchors.leftMargin: 6
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.name
                    elide: Text.ElideRight
                    color: row.active ? tab.text.accent : tab.text.primary
                    font.pixelSize: 13
                    font.weight: row.active ? Font.DemiBold : Font.Normal
                }
                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    // A troca roda depois (Presets.apply adia): este delegate
                    // pode sumir junto com o painel.
                    onClicked: {
                        Presets.apply(row.modelData.id)
                        tab.done()
                    }
                }
            }
        }

        Text {
            visible: Presets.list.length === 0
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: qsTr("Nenhum preset")
            color: tab.text.secondary
            font.pixelSize: 12
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Qt.alpha(tab.text.primary, 0.08)
        }

        // Mudou desde o último aplicar: atualizar o ativo ou guardar à parte.
        PresetAction {
            visible: Presets.dirty && tab.activeEntry !== null
            glyph: ""
            label: qsTr("Atualizar \"%1\"").arg(tab.activeEntry ? tab.activeEntry.name : "")
            onClicked: Presets.overwrite(Presets.active)
        }
        PresetAction {
            visible: Presets.dirty || Presets.active === ""
            glyph: ""
            label: qsTr("Salvar como novo preset")
            onClicked: Presets.saveAs(Presets.freeName(qsTr("Meu preset")))
        }
        PresetAction {
            glyph: ""
            label: qsTr("Gerenciar presets…")
            onClicked: {
                tab.done()
                Shell.configRequested("Aparência · Presets")
            }
        }
    }

    component PresetAction: Rectangle {
        id: action
        property string glyph: ""
        property string label: ""
        signal clicked()
        width: column.width
        height: 32
        radius: 10
        color: actionArea.containsMouse ? Qt.alpha(tab.text.primary, 0.08) : "transparent"
        Text {
            id: actionGlyph
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            text: action.glyph
            font.family: tab.iconFont
            font.pixelSize: 12
            color: tab.text.secondary
        }
        Text {
            anchors.left: actionGlyph.right
            anchors.leftMargin: 6
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: action.label
            elide: Text.ElideRight
            color: actionArea.containsMouse ? tab.text.primary : tab.text.secondary
            font.pixelSize: 12
        }
        MouseArea {
            id: actionArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: action.clicked()
        }
    }
}
