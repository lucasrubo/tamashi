import QtQuick
import Tamashi

// Aviso de versão nova: um chip pequeno entre as abas e o conteúdo. Clicar
// baixa, confere e instala sozinho; o × esconde até sair outra versão.
Rectangle {
    id: chip

    required property var tokens
    readonly property var text: tokens.text
    readonly property string iconFont: "Segoe Fluent Icons"
    readonly property bool busy: Updater.state === "downloading" || Updater.state === "installing"
    readonly property bool failed: Updater.state === "error"

    implicitWidth: row.implicitWidth + 20
    implicitHeight: 22
    radius: height / 2
    color: Qt.alpha(failed ? text.danger : text.accent, area.containsMouse && !busy ? 0.24 : 0.14)
    clip: true
    Behavior on color { ColorAnimation { duration: 120 } }

    // Andamento do download, preenchendo o chip por trás do texto.
    Rectangle {
        visible: Updater.state === "downloading"
        width: parent.width * Updater.progress
        height: parent.height
        radius: parent.radius
        color: Qt.alpha(chip.text.accent, 0.25)
        Behavior on width { NumberAnimation { duration: 150 } }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        enabled: !chip.busy
        cursorShape: Qt.PointingHandCursor
        onClicked: Updater.install()
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            // E896 download, E783 aviso.
            text: chip.failed ? "" : ""
            font.family: chip.iconFont
            font.pixelSize: 10
            color: chip.failed ? chip.text.dangerText : chip.text.accent
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            color: chip.text.primary
            font.pixelSize: 11
            text: Updater.state === "downloading" ? qsTr("Baixando %1%").arg(Math.round(Updater.progress * 100))
                : Updater.state === "installing" ? qsTr("Instalando…")
                : chip.failed ? qsTr("Falhou · tentar de novo")
                : qsTr("Atualizar para %1").arg(Updater.latestVersion)
        }
        Text {
            visible: !chip.busy
            anchors.verticalCenter: parent.verticalCenter
            text: "" // fechar
            font.family: chip.iconFont
            font.pixelSize: 8
            color: closeArea.containsMouse ? chip.text.primary : chip.text.secondary

            MouseArea {
                id: closeArea
                anchors.fill: parent
                anchors.margins: -5
                hoverEnabled: true
                onClicked: Updater.dismiss()
            }
        }
    }
}
