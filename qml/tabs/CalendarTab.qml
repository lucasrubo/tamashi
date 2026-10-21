import QtQuick
import Tamashi

// Aba Calendário: hora e data à esquerda, mês em grade à direita.
Item {
    id: tab

    required property var tokens
    required property real layoutWidth

    readonly property var text: tokens.text
    readonly property var locale: Qt.locale(Language.locale)
    readonly property real cell: 32

    property date now: new Date()
    // Mês exibido (dia 1); as setas mudam só isto.
    property date shown: new Date(now.getFullYear(), now.getMonth(), 1)

    // Estreito (ilha nas laterais): relógio em cima, mês embaixo.
    readonly property bool compact: layoutWidth < 420
    implicitHeight: layout.implicitHeight
    implicitWidth: layout.implicitWidth

    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate()
    }
    function moveMonth(delta) {
        shown = new Date(shown.getFullYear(), shown.getMonth() + delta, 1)
    }
    function capitalized(s) { return s.charAt(0).toUpperCase() + s.slice(1) }

    Timer {
        interval: 1000
        running: tab.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: tab.now = new Date()
    }

    Grid {
        id: layout
        anchors.horizontalCenter: parent.horizontalCenter
        columns: tab.compact ? 1 : 2
        columnSpacing: 48
        rowSpacing: 16
        verticalItemAlignment: Grid.AlignVCenter

        Column {
            id: clockColumn
            spacing: 4

            Text {
                text: Qt.formatTime(tab.now, "HH:mm")
                color: tab.text.primary
                font.pixelSize: 56
                font.weight: Font.Light
            }
            Text {
                text: tab.capitalized(tab.locale.dayName(tab.now.getDay(), Locale.LongFormat))
                color: tab.text.accent
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }
            Text {
                text: //: dia, mês e ano no topo do calendário
                      qsTr("%1 de %2 de %3").arg(tab.now.getDate())
                      .arg(tab.locale.standaloneMonthName(tab.now.getMonth(), Locale.LongFormat)).arg(tab.now.getFullYear())
                color: tab.text.secondary
                font.pixelSize: 13
            }
        }

        Column {
            id: monthColumn
            spacing: 4

            Item {
                width: grid.width
                height: 28

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: tab.capitalized(tab.locale.standaloneMonthName(tab.shown.getMonth(), Locale.LongFormat))
                          + " " + tab.shown.getFullYear()
                    color: titleArea.containsMouse ? tab.text.accent : tab.text.primary
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    MouseArea {
                        id: titleArea
                        anchors.fill: parent
                        hoverEnabled: true
                        // Volta para o mês de hoje.
                        onClicked: tab.shown = new Date(tab.now.getFullYear(), tab.now.getMonth(), 1)
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Repeater {
                        model: [{ glyph: "‹", delta: -1 }, { glyph: "›", delta: 1 }]
                        delegate: Rectangle {
                            required property var modelData
                            width: 26
                            height: 26
                            radius: 13
                            color: navArea.containsMouse ? Qt.alpha(tab.text.primary, 0.1) : "transparent"
                            Text {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -1
                                text: parent.modelData.glyph
                                color: tab.text.primary
                                font.pixelSize: 18
                            }
                            MouseArea {
                                id: navArea
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: tab.moveMonth(parent.modelData.delta)
                            }
                        }
                    }
                }
            }

            Grid {
                id: grid
                columns: 7

                Repeater {
                    model: [qsTr("D"), qsTr("S", "segunda"), qsTr("T"), qsTr("Q", "quarta"), qsTr("Q", "quinta"), qsTr("S", "sexta"), qsTr("S", "sábado")]
                    delegate: Text {
                        required property string modelData
                        width: tab.cell
                        height: 22
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: tab.text.secondary
                        font.pixelSize: 11
                    }
                }

                // 6 semanas a partir do domingo antes do dia 1.
                Repeater {
                    model: 42
                    delegate: Item {
                        required property int index
                        readonly property date day: new Date(tab.shown.getFullYear(), tab.shown.getMonth(),
                                                             1 - tab.shown.getDay() + index)
                        readonly property bool inMonth: day.getMonth() === tab.shown.getMonth()
                        readonly property bool today: tab.sameDay(day, tab.now)
                        width: tab.cell
                        height: tab.cell - 4

                        Rectangle {
                            anchors.centerIn: parent
                            width: 26
                            height: 26
                            radius: 13
                            color: parent.today ? tab.text.accent
                                                : (dayArea.containsMouse ? Qt.alpha(tab.text.primary, 0.08) : "transparent")
                        }
                        Text {
                            anchors.centerIn: parent
                            text: parent.day.getDate()
                            color: parent.today ? tab.text.onAccent : (parent.inMonth ? tab.text.primary : Qt.alpha(tab.text.secondary, 0.5))
                            font.pixelSize: 12
                            font.weight: parent.today ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            id: dayArea
                            anchors.fill: parent
                            hoverEnabled: true
                        }
                    }
                }
            }
        }
    }
}
