import QtQuick
import QtQuick.Window
import Tamashi

// Moldura das janelas próprias do Tamashi (Notas em tela cheia, Config) sem a
// barra de título do Windows: a faixa de cima arrasta (duplo clique
// maximiza), minimizar/maximizar/fechar no canto e as bordas redimensionam.
// Vai como filho direto da janela, ocupando ela toda.
Item {
    id: frame

    required property Window window
    required property var tokens
    property string title: window.title
    readonly property var text: tokens.text
    readonly property bool maximized: window.visibility === Window.Maximized
    readonly property real barHeight: 34

    anchors.fill: parent
    z: 10

    Item {
        id: titleBar
        width: parent.width
        height: frame.barHeight
        MouseArea {
            anchors.fill: parent
            onPressed: frame.window.startSystemMove()
            onDoubleClicked: frame.maximized ? frame.window.showNormal() : frame.window.showMaximized()
        }
        Text {
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            text: frame.title
            color: frame.text.secondary
            font.pixelSize: 12
        }
        Row {
            anchors.right: parent.right
            height: parent.height
            Repeater {
                model: [{ glyph: "", what: "min" },
                        { glyph: frame.maximized ? "" : "", what: "max" },
                        { glyph: "", what: "close" }]
                delegate: Rectangle {
                    required property var modelData
                    width: 46
                    height: titleBar.height
                    color: !buttonArea.containsMouse ? "transparent"
                         : modelData.what === "close" ? "#c42b1c" : Qt.alpha(frame.text.primary, 0.08)
                    Text {
                        anchors.centerIn: parent
                        text: parent.modelData.glyph
                        font.family: "Segoe Fluent Icons"
                        font.pixelSize: 10
                        color: buttonArea.containsMouse && parent.modelData.what === "close" ? "white" : frame.text.primary
                    }
                    MouseArea {
                        id: buttonArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            const what = parent.modelData.what
                            if (what === "min") frame.window.showMinimized()
                            else if (what === "max") frame.maximized ? frame.window.showNormal() : frame.window.showMaximized()
                            else frame.window.close()
                        }
                    }
                }
            }
        }
    }

    // Bordas e cantos redimensionam (sem a moldura do Windows).
    Repeater {
        model: frame.maximized ? [] : [
            { edges: Qt.LeftEdge, x: 0, y: 6, w: 6, h: -12, cursor: Qt.SizeHorCursor },
            { edges: Qt.RightEdge, x: -6, y: 6, w: 6, h: -12, cursor: Qt.SizeHorCursor },
            { edges: Qt.TopEdge, x: 6, y: 0, w: -12, h: 4, cursor: Qt.SizeVerCursor },
            { edges: Qt.BottomEdge, x: 6, y: -6, w: -12, h: 6, cursor: Qt.SizeVerCursor },
            { edges: Qt.TopEdge | Qt.LeftEdge, x: 0, y: 0, w: 6, h: 6, cursor: Qt.SizeFDiagCursor },
            { edges: Qt.BottomEdge | Qt.RightEdge, x: -6, y: -6, w: 6, h: 6, cursor: Qt.SizeFDiagCursor },
            { edges: Qt.TopEdge | Qt.RightEdge, x: -6, y: 0, w: 6, h: 6, cursor: Qt.SizeBDiagCursor },
            { edges: Qt.BottomEdge | Qt.LeftEdge, x: 0, y: -6, w: 6, h: 6, cursor: Qt.SizeBDiagCursor }
        ]
        delegate: MouseArea {
            required property var modelData
            // Negativo: conta a partir da direita/de baixo (ou da largura/altura toda).
            x: modelData.x < 0 ? frame.width + modelData.x : modelData.x
            y: modelData.y < 0 ? frame.height + modelData.y : modelData.y
            width: modelData.w < 0 ? frame.width + modelData.w : modelData.w
            height: modelData.h < 0 ? frame.height + modelData.h : modelData.h
            cursorShape: modelData.cursor
            onPressed: frame.window.startSystemResize(modelData.edges)
        }
    }
}
