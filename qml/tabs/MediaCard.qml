import QtQuick
import Tamashi

// O que está tocando em qualquer app que avisa o Windows (Spotify, YouTube
// no navegador...): capa, título, controles e progresso. Fica nos Controles.
Rectangle {
    id: card

    required property var tokens
    readonly property var text: tokens.text
    readonly property string iconFont: "Segoe Fluent Icons"

    implicitHeight: content.implicitHeight + 24
    radius: 16
    color: Qt.alpha(text.primary, 0.05)

    // A posição só é avisada de vez em quando; tocando, anda pelo relógio.
    property real now: Date.now()
    Timer {
        interval: 500
        repeat: true
        running: card.visible && Media.playing
        onTriggered: card.now = Date.now()
    }
    readonly property real position: Media.playing
        ? Math.min(Media.durationMs, Media.positionMs + Math.max(0, card.now - Media.positionAtMs))
        : Media.positionMs

    // Arrastando a barra: a posição sob o mouse (-1 sem arraste).
    property real dragMs: -1
    readonly property real shownMs: dragMs >= 0 ? dragMs : position
    readonly property real progress: Math.min(1, shownMs / Math.max(1, Media.durationMs))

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
        width: big ? 38 : 30
        height: width
        radius: width / 2
        opacity: active ? 1 : 0.35
        color: big ? Qt.lighter(card.text.accent, buttonArea.containsMouse ? 1.08 : 1)
                   : Qt.alpha(card.text.primary, buttonArea.containsMouse ? 0.12 : 0.06)
        Text {
            anchors.centerIn: parent
            text: button.glyph
            font.family: card.iconFont
            font.pixelSize: button.big ? 14 : 11
            color: button.big ? card.text.onAccent : card.text.primary
        }
        MouseArea {
            id: buttonArea
            anchors.fill: parent
            hoverEnabled: true
            enabled: button.active
            onClicked: button.pressed()
        }
    }

    Column {
        id: content
        x: 12
        y: 12
        width: parent.width - 24
        spacing: 8

        // Capa e título à esquerda, a Tama no meio do cartão, os botões à
        // direita; o título vai até a Tama.
        Item {
            id: topRow
            readonly property real spacing: 12
            width: parent.width
            height: Math.max(cover.height, buttons.height)

            Rectangle {
                id: cover
                anchors.verticalCenter: parent.verticalCenter
                width: 52
                height: 52
                radius: 10
                color: Qt.alpha(card.text.primary, 0.06)
                clip: true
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
                    text: "\uE8D6" // nota musical
                    font.family: card.iconFont
                    font.pixelSize: 20
                    color: card.text.secondary
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                x: cover.width + topRow.spacing
                width: Math.max(0, tama.x - x - topRow.spacing)
                spacing: 2
                Text {
                    width: parent.width
                    text: Media.title || qsTr("Sem título")
                    color: card.text.primary
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    text: [Media.artist, Media.app].filter(s => s !== "").join(" · ")
                    visible: text !== ""
                    color: card.text.secondary
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }

            // A Tama como visualizer: roxa (a cor da música), dançando com
            // o volume do que toca; pausado, fica calma e devagar.
            SoulItem {
                id: tama
                anchors.verticalCenter: parent.verticalCenter
                // No meio do cartão; num cartão estreito, antes dos botões.
                x: Math.min((card.width - width) / 2 - content.x, buttons.x - width - topRow.spacing)
                height: 40
                width: height * 5.6 / 11
                quality: "tiny"
                running: card.visible && !Shell.fullscreenApp
                state: Media.playing ? "thinking" : "calm"
                level: Media.playing ? AudioLevel.level : 0
                pace: Media.playing ? 0.9 + 0.4 * AudioLevel.level : 0.6
            }

            // Glifos: E892 anterior, E768 tocar, E769 pausar, E893 próxima.
            Row {
                id: buttons
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                spacing: 6
                MediaButton {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "\uE892"
                    active: Media.canPrevious
                    onPressed: Media.previous()
                }
                MediaButton {
                    glyph: Media.playing ? "\uE769" : "\uE768"
                    big: true
                    onPressed: Media.playPause()
                }
                MediaButton {
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: "\uE893"
                    active: Media.canNext
                    onPressed: Media.next()
                }
            }
        }

        // Progresso com os tempos nas pontas.
        Row {
            visible: Media.durationMs > 0
            width: parent.width
            spacing: 8
            Text {
                id: elapsed
                anchors.verticalCenter: parent.verticalCenter
                text: card.clock(card.shownMs)
                color: card.text.secondary
                font.pixelSize: 10
            }
            // Clicar ou arrastar muda a posição (se o app deixar): a bolinha
            // aparece no hover e a hora da esquerda acompanha o arraste.
            Item {
                id: seekBar
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - elapsed.width - total.width - 2 * parent.spacing
                height: 16
                readonly property bool active: seekArea.containsMouse || seekArea.pressed
                Rectangle {
                    id: track
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: seekBar.active && Media.canSeek ? 6 : 4
                    radius: height / 2
                    color: Qt.alpha(card.text.primary, 0.12)
                    Behavior on height { NumberAnimation { duration: 120 } }
                    Rectangle {
                        width: parent.width * card.progress
                        height: parent.height
                        radius: parent.radius
                        color: card.text.accent
                    }
                }
                Rectangle {
                    visible: Media.canSeek
                    width: 12
                    height: 12
                    radius: 6
                    x: track.width * card.progress - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: card.text.primary
                    scale: seekBar.active ? 1 : 0
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }
                MouseArea {
                    id: seekArea
                    anchors.fill: parent
                    anchors.topMargin: -4
                    anchors.bottomMargin: -4
                    enabled: Media.canSeek
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    function at(mx) { return Math.max(0, Math.min(1, mx / width)) * Media.durationMs }
                    onPressed: mouse => card.dragMs = at(mouse.x)
                    onPositionChanged: mouse => { if (pressed) card.dragMs = at(mouse.x) }
                    onReleased: {
                        Media.seek(card.dragMs)
                        card.dragMs = -1
                    }
                    onCanceled: card.dragMs = -1
                }
            }
            Text {
                id: total
                anchors.verticalCenter: parent.verticalCenter
                text: card.clock(Media.durationMs)
                color: card.text.secondary
                font.pixelSize: 10
            }
        }
    }
}
