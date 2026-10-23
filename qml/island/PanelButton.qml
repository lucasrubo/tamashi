import QtQuick
import Tamashi

// Botão redondo da ilha aberta que abre um painel (Claude, sino, mídia,
// bandeja, energia, config, controles). Clique abre (ou fecha) o painel;
// botão direito manda o painel para um lugar da borda (dockId). Painel
// desacoplado: o botão some daqui.
Rectangle {
    id: button

    required property var island
    // Nome do painel na ilha (Island.openExtra).
    required property string panel
    // Id do painel para levar a um lugar da borda ("" = não sai da ilha).
    property string dockId: ""
    // Ícone (Segoe Fluent Icons); vazio quando o conteúdo é próprio.
    property string glyph: ""
    property string tip: qsTranslate("Names", panel)
    // Nos cantos de baixo: a dica sobe.
    property bool tipAbove: false
    // Sem fundo até o hover (os dos cantos).
    property bool flat: false
    // Cor do destaque quando é o painel aberto.
    property color currentColor: island.text.accent
    property bool shown: true
    readonly property bool current: island.extraTab === panel
    readonly property bool hovered: area.containsMouse
    default property alias content: extra.data

    width: 30
    height: width
    radius: width / 2
    z: 1
    visible: island.contentT > 0 && shown && !island.locked && !(dockId !== "" && island.isDocked(dockId))
    opacity: island.fade(island.anim.contentDelayMs)
    color: current ? Qt.alpha(currentColor, 0.18)
         : hovered ? Qt.alpha(island.text.primary, flat ? 0.08 : 0.1)
         : flat ? "transparent" : Qt.alpha(island.text.primary, 0.05)

    Text {
        visible: button.glyph !== ""
        anchors.centerIn: parent
        text: button.glyph
        font.family: "Segoe Fluent Icons"
        font.pixelSize: button.flat ? 14 : 13
        color: button.current || button.hovered ? button.island.text.accent : button.island.text.secondary
    }
    Item {
        id: extra
        anchors.fill: parent
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button !== Qt.RightButton)
                button.island.openExtra(button.panel)
            else if (button.dockId !== "")
                button.island.requestSend(button.dockId, area, mouse)
        }
    }
    IconTip {
        text: button.tip
        hovered: area.containsMouse
        above: button.tipAbove
        tokens: button.island.tokens
    }
}
