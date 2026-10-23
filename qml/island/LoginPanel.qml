import QtQuick
import Tamashi

// Conta obrigatória: sem entrar (ou ainda na fila do beta), a ilha aberta
// mostra só isto. Entrar abre o site; de lá o navegador devolve o login.
Item {
    id: panel

    required property var tokens
    required property real layoutWidth
    readonly property var text: tokens.text

    implicitWidth: Math.min(layoutWidth, 380)
    implicitHeight: column.implicitHeight

    Column {
        id: column
        width: parent.width
        spacing: 12

        // Fila: a foto; fora, a Tama.
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 56
            height: 56
            Image {
                anchors.fill: parent
                visible: Account.avatar !== ""
                source: Account.avatar
                sourceSize: Qt.size(112, 112)
                smooth: true
                mipmap: true
            }
            SoulItem {
                visible: Account.avatar === ""
                anchors.centerIn: parent
                height: 52
                width: height * 5.6 / 11
                quality: "tiny"
                running: panel.visible && !Shell.fullscreenApp
                state: Account.state === "queued" ? "calm" : "happy"
            }
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: Account.state === "queued" ? (Account.username !== "" ? "@" + Account.username : qsTr("Sua conta"))
                : Account.state === "waiting" ? qsTr("Termine de entrar no navegador")
                : qsTr("Entre na sua conta do Tamashi")
            color: panel.text.primary
            font.pixelSize: 15
            font.weight: Font.DemiBold
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: Account.state === "queued"
                ? (Account.queueTotal > 0
                   ? qsTr("Você está na fila do beta: posição %1 de %2. O Tamashi libera assim que chegar a sua vez.").arg(Account.queuePosition).arg(Account.queueTotal)
                   : qsTr("Você está na fila do beta. O Tamashi libera assim que chegar a sua vez."))
                : Account.state === "waiting"
                ? qsTr("Depois de entrar, o navegador pede para abrir o Tamashi. Aceite e pronto.")
                : qsTr("O Tamashi usa a mesma conta do site. É grátis e leva um minuto.")
            color: panel.text.secondary
            font.pixelSize: 12
            lineHeight: 1.2
        }
        Text {
            visible: Account.error !== ""
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            text: Account.error
            color: panel.text.dangerText
            font.pixelSize: 12
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            PillButton {
                visible: Account.state === "signedOut"
                label: qsTr("Entrar com o navegador")
                accent: true
                enabled: !Account.busy
                onClicked: Account.signIn()
            }
            PillButton {
                visible: Account.state === "waiting"
                label: Account.busy ? qsTr("Entrando…") : qsTr("Abrir de novo")
                accent: true
                enabled: !Account.busy
                onClicked: Account.signIn()
            }
            PillButton {
                visible: Account.state === "waiting" && !Account.busy
                label: qsTr("Cancelar")
                onClicked: Account.cancelSignIn()
            }
            PillButton {
                visible: Account.state === "queued"
                label: Account.busy ? qsTr("Verificando…") : qsTr("Verificar de novo")
                accent: true
                enabled: !Account.busy
                onClicked: Account.refresh()
            }
            PillButton {
                visible: Account.state === "queued"
                label: qsTr("Ver no site")
                onClicked: Account.openAccountPage()
            }
            PillButton {
                visible: Account.state === "queued"
                label: qsTr("Sair da conta")
                onClicked: Account.signOut()
            }
        }
    }
}
