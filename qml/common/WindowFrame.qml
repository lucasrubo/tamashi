import QtQuick
import QtQuick.Window
import Tamashi

// Moldura padrão das janelas próprias do Tamashi (Config, Notas em tela
// cheia): cartão arredondado (como era o Organizar widgets), cabeçalho com o
// título que arrasta (duplo clique maximiza), os mesmos botões redondos de
// minimizar/maximizar/fechar e as bordas que redimensionam. Abrir entra com a
// mola da ilha (tokens.anim.spring); fechar e minimizar saem encolhendo.
// Vai como filho direto da janela (color "transparent"); o conteúdo vai
// dentro dela, abaixo do cabeçalho.
Item {
    id: frame

    required property Window window
    required property var tokens
    property string title: window.title
    default property alias content: body.data
    readonly property var text: tokens.text
    readonly property bool light: tokens.scheme === "light"
    readonly property bool maximized: window.visibility === Window.Maximized
    readonly property real barHeight: 46

    anchors.fill: parent

    // 0 fechada, 1 aberta (a mola passa um pouco de 1 e volta).
    property real shown: 0
    property bool leaving: false
    readonly property var spring: tokens.anim.spring
    SpringAnimation {
        id: enter
        target: frame
        property: "shown"
        to: 1
        spring: frame.spring.spring
        damping: frame.spring.damping
        mass: frame.spring.mass
        epsilon: 0.005
    }
    NumberAnimation {
        id: leave
        target: frame
        property: "shown"
        to: 0
        duration: 140 * frame.tokens.anim.durationScale
        easing.type: Easing.InCubic
        property string then: "close"
        onFinished: {
            if (then === "min") {
                frame.window.showMinimized()
            } else {
                frame.leaving = true
                frame.window.close()
            }
        }
    }
    // Sai animando e depois fecha ("close") ou minimiza ("min").
    function dismiss(what) {
        if (leave.running)
            return
        enter.stop()
        leave.then = what
        leave.start()
    }
    function appear() {
        leave.stop()
        leaving = false
        shown = 0
        enter.restart()
    }
    Connections {
        target: frame.window
        function onVisibleChanged() {
            if (frame.window.visible)
                frame.appear()
        }
        // Voltou de minimizada (barra de tarefas): entra de novo.
        function onVisibilityChanged(v) {
            if (v !== Window.Minimized && v !== Window.Hidden && frame.shown < 0.5 && !leave.running)
                frame.appear()
        }
        // Esc, Alt+F4, o X: primeiro a saída animada.
        function onClosing(close) {
            if (!frame.leaving) {
                close.accepted = false
                frame.dismiss("close")
            }
        }
    }

    Rectangle {
        id: card
        anchors.fill: parent
        radius: frame.maximized ? 0 : 14
        color: frame.light ? frame.tokens.surface : Qt.darker(frame.tokens.frame.color, 0.85)
        border.width: frame.maximized ? 0 : 1
        border.color: Qt.alpha(frame.text.primary, 0.12)
        opacity: Math.max(0, Math.min(1, frame.shown))
        scale: 0.94 + 0.06 * frame.shown
        clip: true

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
                color: frame.text.primary
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: [{ glyph: "", what: "min", tip: qsTr("Minimizar") },
                            { glyph: frame.maximized ? "" : "", what: "max",
                              tip: frame.maximized ? qsTr("Restaurar") : qsTr("Maximizar") },
                            { glyph: "", what: "close", tip: qsTr("Fechar") }]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool danger: modelData.what === "close"
                        width: 28
                        height: 28
                        radius: 14
                        color: !buttonArea.containsMouse ? "transparent"
                             : danger ? Qt.alpha("#e5484d", 0.85) : Qt.alpha(frame.text.primary, 0.1)
                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData.glyph
                            font.family: "Segoe Fluent Icons"
                            font.pixelSize: 10
                            color: buttonArea.containsMouse && parent.danger ? "white" : frame.text.secondary
                        }
                        IconTip { anchors.fill: parent; text: parent.modelData.tip; hovered: buttonArea.containsMouse; tokens: frame.tokens }
                        MouseArea {
                            id: buttonArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                const what = parent.modelData.what
                                if (what === "max")
                                    frame.maximized ? frame.window.showNormal() : frame.window.showMaximized()
                                else
                                    frame.dismiss(what)
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: body
            y: frame.barHeight
            width: parent.width
            height: parent.height - y
        }
    }

    // Bordas e cantos redimensionam (sem a moldura do Windows).
    Repeater {
        model: frame.maximized ? [] : [
            { edges: Qt.LeftEdge, x: 0, y: 8, w: 6, h: -16, cursor: Qt.SizeHorCursor },
            { edges: Qt.RightEdge, x: -6, y: 8, w: 6, h: -16, cursor: Qt.SizeHorCursor },
            { edges: Qt.TopEdge, x: 8, y: 0, w: -16, h: 4, cursor: Qt.SizeVerCursor },
            { edges: Qt.BottomEdge, x: 8, y: -6, w: -16, h: 6, cursor: Qt.SizeVerCursor },
            { edges: Qt.TopEdge | Qt.LeftEdge, x: 0, y: 0, w: 8, h: 8, cursor: Qt.SizeFDiagCursor },
            { edges: Qt.BottomEdge | Qt.RightEdge, x: -8, y: -8, w: 8, h: 8, cursor: Qt.SizeFDiagCursor },
            { edges: Qt.TopEdge | Qt.RightEdge, x: -8, y: 0, w: 8, h: 8, cursor: Qt.SizeBDiagCursor },
            { edges: Qt.BottomEdge | Qt.LeftEdge, x: 0, y: -8, w: 8, h: 8, cursor: Qt.SizeBDiagCursor }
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
