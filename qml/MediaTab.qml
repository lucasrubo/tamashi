import QtQuick
import Tamashi

// Aba Mídia: o que está tocando em qualquer app que avisa o Windows
// (Spotify, YouTube no navegador...), com capa, progresso e controles.
Item {
    id: tab

    required property var tokens
    required property real layoutWidth

    readonly property var text: tokens.text
    readonly property string iconFont: "Segoe Fluent Icons"
    readonly property real coverSize: 96

    implicitHeight: Media.available ? row.implicitHeight : 60

    // A posição só é avisada de vez em quando; tocando, anda pelo relógio.
    property real now: Date.now()
    Timer {
        interval: 500
        repeat: true
        running: tab.visible && Media.playing
        onTriggered: tab.now = Date.now()
    }
    readonly property real position: Media.playing
        ? Math.min(Media.durationMs, Media.positionMs + Math.max(0, tab.now - Media.positionAtMs))
        : Media.positionMs

    function clock(ms) {
        const total = Math.max(0, Math.floor(ms / 1000))
        const s = total % 60
        return Math.floor(total / 60) + ":" + (s < 10 ? "0" : "") + s
    }

    component MediaButton: Rectangle {
        id: button
        required property string glyph
        property bool big: false
        property bool active: true
        signal pressed()
        width: big ? 44 : 34
        height: width
        radius: width / 2
        opacity: active ? 1 : 0.35
        color: big ? Qt.alpha(tab.text.accent, buttonArea.containsMouse ? 0.4 : 0.25)
                   : (buttonArea.containsMouse ? Qt.alpha(tab.text.primary, 0.1) : "transparent")
        Text {
            anchors.centerIn: parent
            text: button.glyph
            font.family: tab.iconFont
            font.pixelSize: button.big ? 18 : 14
            color: tab.text.primary
        }
        MouseArea {
            id: buttonArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: button.active
            onClicked: button.pressed()
        }
    }

    Text {
        anchors.centerIn: parent
        visible: !Media.available
        text: "Nada tocando"
        color: tab.text.secondary
        font.pixelSize: 14
    }

    Row {
        id: row
        visible: Media.available
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 18

        Rectangle {
            width: tab.coverSize
            height: tab.coverSize
            radius: 12
            color: Qt.alpha(tab.text.primary, 0.06)
            Image {
                anchors.fill: parent
                source: Media.cover
                fillMode: Image.PreserveAspectCrop
                smooth: true
                mipmap: true
                visible: Media.cover !== ""
            }
            Text {
                anchors.centerIn: parent
                visible: Media.cover === ""
                text: "" // nota musical
                font.family: tab.iconFont
                font.pixelSize: 32
                color: tab.text.secondary
            }
        }

        Column {
            width: Math.min(360, tab.layoutWidth - tab.coverSize - row.spacing)
            spacing: 4

            Text {
                width: parent.width
                text: Media.title || "Sem título"
                color: tab.text.primary
                font.pixelSize: 16
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: Media.artist
                visible: text !== ""
                color: tab.text.secondary
                font.pixelSize: 13
                elide: Text.ElideRight
            }
            Text {
                text: Media.app
                visible: text !== ""
                color: tab.text.accent
                font.pixelSize: 11
            }

            // Progresso
            Item {
                width: parent.width
                height: 22
                visible: Media.durationMs > 0
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 4
                    radius: 2
                    color: Qt.alpha(tab.text.primary, 0.12)
                    Rectangle {
                        width: parent.width * Math.min(1, tab.position / Math.max(1, Media.durationMs))
                        height: parent.height
                        radius: parent.radius
                        color: tab.text.accent
                    }
                }
            }
            Item {
                width: parent.width
                height: 14
                visible: Media.durationMs > 0
                Text {
                    text: tab.clock(tab.position)
                    color: tab.text.secondary
                    font.pixelSize: 11
                }
                Text {
                    anchors.right: parent.right
                    text: tab.clock(Media.durationMs)
                    color: tab.text.secondary
                    font.pixelSize: 11
                }
            }

            // Glifos: E892 anterior, E768 tocar, E769 pausar, E893 próxima.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 10
                MediaButton {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: ""
                    active: Media.canPrevious
                    onPressed: Media.previous()
                }
                MediaButton {
                    glyph: Media.playing ? "" : ""
                    big: true
                    onPressed: Media.playPause()
                }
                MediaButton {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: ""
                    active: Media.canNext
                    onPressed: Media.next()
                }
            }
        }
    }
}
