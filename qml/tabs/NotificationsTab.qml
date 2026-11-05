import QtQuick
import Tamashi

// Painel Notificações: as da Central do Windows, mais novas primeiro.
// Clicar abre o app que mandou; o X dispensa (some do Windows também).
Item {
    id: tab

    required property var tokens
    required property real layoutWidth
    required property real maxHeight
    signal done()

    readonly property var text: tokens.text
    readonly property string iconFont: "Segoe Fluent Icons"
    readonly property real listWidth: Math.min(layoutWidth, 460)

    implicitWidth: listWidth
    implicitHeight: header.height + 8 + Math.max(60, Math.min(list.contentHeight, maxHeight - header.height - 8))

    // Abriu a lista: o que chegou foi visto.
    Component.onCompleted: Notifications.markRead()
    Connections {
        target: Notifications
        function onUnreadChanged() { if (Notifications.unread > 0) Notifications.markRead() }
    }

    function ago(ms) {
        const s = Math.max(0, (Date.now() - ms) / 1000)
        if (s < 60) return qsTr("agora")
        if (s < 3600) return Math.floor(s / 60) + " min"
        if (s < 86400) return Math.floor(s / 3600) + " h"
        return Qt.formatDate(new Date(ms), qsTr("dd/MM"))
    }

    Item {
        id: header
        width: tab.listWidth
        anchors.horizontalCenter: parent.horizontalCenter
        height: 26
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: qsTr("Notificações")
            color: tab.text.primary
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: Notifications.items.length > 0
            text: qsTr("Limpar tudo")
            color: clearArea.containsMouse ? tab.text.accent : tab.text.secondary
            font.pixelSize: 12
            MouseArea {
                id: clearArea
                anchors.fill: parent
                anchors.margins: -6
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifications.clear()
            }
        }
    }

    ListView {
        id: list
        y: header.height + 8
        width: tab.listWidth
        anchors.horizontalCenter: parent.horizontalCenter
        height: tab.implicitHeight - y
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: Notifications.items

        delegate: Rectangle {
            id: card
            required property var modelData
            width: ListView.view.width
            height: Math.max(52, body.y + (body.visible ? body.implicitHeight : 0) + 10)
            radius: 14
            color: Qt.alpha(tab.text.primary, cardArea.containsMouse ? 0.09 : 0.05)

            Image {
                id: appIcon
                x: 12
                y: 12
                width: 20
                height: 20
                sourceSize: Qt.size(40, 40)
                source: card.modelData.icon || ""
                visible: status === Image.Ready
            }
            Text {
                x: 12
                y: 12
                visible: !appIcon.visible
                text: ""
                font.family: tab.iconFont
                font.pixelSize: 18
                color: tab.text.secondary
            }
            Text {
                id: appName
                x: 42
                y: 8
                width: card.width - x - 70
                elide: Text.ElideRight
                text: card.modelData.app || "Windows"
                color: tab.text.secondary
                font.pixelSize: 11
            }
            Text {
                anchors.right: closeButton.left
                anchors.rightMargin: 6
                y: 8
                text: tab.ago(card.modelData.time)
                color: tab.text.secondary
                font.pixelSize: 11
            }
            Text {
                id: title
                x: 42
                y: appName.y + appName.height + 2
                width: card.width - x - 12
                elide: Text.ElideRight
                text: card.modelData.title || ""
                color: tab.text.primary
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }
            Text {
                id: body
                x: 42
                y: title.y + title.height + 1
                width: card.width - x - 12
                visible: text !== ""
                // Sem altura própria: com elide, a altura fixada voltava no
                // tamanho pedido (loop). O cartão usa a pedida, ou 0 sem corpo.
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                text: card.modelData.body || ""
                color: tab.text.secondary
                font.pixelSize: 12
            }
            MouseArea {
                id: cardArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                // O open() tira a notificação da lista na próxima volta, e o
                // done() de quem mostra também não pode descarregar a aba na
                // hora (DockPopover adia): depois daqui, nada de card ou tab.
                onClicked: {
                    const id = card.modelData.id
                    const owner = tab
                    const service = Notifications
                    owner.done()
                    service.open(id)
                }
            }
            Rectangle {
                id: closeButton
                anchors.right: parent.right
                anchors.rightMargin: 6
                y: 4
                width: 22
                height: 22
                radius: 11
                visible: cardArea.containsMouse || closeArea.containsMouse
                color: closeArea.containsMouse ? Qt.alpha(tab.text.primary, 0.12) : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: ""
                    font.family: tab.iconFont
                    font.pixelSize: 10
                    color: tab.text.secondary
                }
                MouseArea {
                    id: closeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    // Tirar da lista destrói este cartão: na próxima volta, não
                    // com o onClicked dele ainda rodando (o Qt abortaria).
                    onClicked: {
                        const id = card.modelData.id
                        const service = Notifications
                        Qt.callLater(() => service.dismiss(id))
                    }
                }
            }
        }
    }

    Text {
        anchors.centerIn: list
        visible: Notifications.items.length === 0
        width: tab.listWidth - 24
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: Notifications.access === "denied"
              ? qsTr("O Windows não deixa ler as notificações. Libere em Configurações > Privacidade > Notificações.")
              : qsTr("Nenhuma notificação")
        color: tab.text.secondary
        font.pixelSize: 12
    }
}
