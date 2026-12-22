import QtQuick
import Tamashi

// Aba Energia. Sair, reiniciar e desligar pedem um segundo clique em até 3 s.
Item {
    id: tab

    required property var tokens
    required property real layoutWidth
    signal done()

    readonly property var text: tokens.text
    readonly property string iconFont: "Segoe Fluent Icons"
    // Ação esperando o clique de confirmação ("" = nenhuma).
    property string armed: ""

    implicitHeight: column.implicitHeight
    implicitWidth: column.implicitWidth

    Timer {
        id: disarm
        interval: 3000
        onTriggered: tab.armed = ""
    }

    function run(action) {
        tab.done()
        switch (action) {
        case "lock": Power.lock(); break
        case "sleep": Power.sleep(); break
        case "signout": Power.signOut(); break
        case "restart": Power.restart(); break
        case "shutdown": Power.shutdown(); break
        }
    }

    Column {
        id: column
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 10

        // Em linha; na ilha estreita (laterais), quebra em fileiras.
        Grid {
            id: grid
            anchors.horizontalCenter: parent.horizontalCenter
            columns: Math.max(1, Math.min(5, Math.floor((tab.layoutWidth + 8) / 86)))
            spacing: 8

            // Glifos: E72E cadeado, E708 lua, E748 sair, E777 reiniciar, E7E8 energia.
            Repeater {
                model: [
                    { action: "lock", label: qsTr("Bloquear"), glyph: "", confirm: false },
                    { action: "sleep", label: qsTr("Suspender"), glyph: "", confirm: false },
                    { action: "signout", label: qsTr("Sair"), glyph: "", confirm: true },
                    { action: "restart", label: qsTr("Reiniciar"), glyph: "", confirm: true },
                    { action: "shutdown", label: qsTr("Desligar"), glyph: "", confirm: true }
                ]
                delegate: Rectangle {
                    id: tile
                    required property var modelData
                    readonly property bool armed: tab.armed === modelData.action
                    readonly property bool danger: modelData.action === "shutdown" || modelData.action === "restart"
                    width: 78
                    height: 78
                    radius: 18
                    color: armed ? Qt.alpha(danger ? tab.text.danger : tab.text.accent, 0.35)
                         : Qt.alpha(tab.text.primary, tileArea.containsMouse ? 0.1 : 0.05)
                    border.width: 1
                    border.color: armed ? Qt.alpha(danger ? tab.text.danger : tab.text.accent, 0.8)
                                        : Qt.alpha(tab.text.primary, 0.08)
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 16
                        text: tile.modelData.glyph
                        font.family: tab.iconFont
                        font.pixelSize: 22
                        color: tile.armed && tile.danger ? tab.text.dangerText : tab.text.primary
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 50
                        text: tile.modelData.label
                        color: tab.text.secondary
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: tileArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            const a = tile.modelData.action
                            if (!tile.modelData.confirm || tab.armed === a) {
                                tab.armed = ""
                                tab.run(a)
                            } else {
                                tab.armed = a
                                disarm.restart()
                            }
                        }
                    }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: tab.armed === "" ? " " : qsTr("Clique de novo para confirmar")
            color: tab.text.secondary
            font.pixelSize: 12
        }
    }
}
