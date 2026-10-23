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

        // Quem está logado: foto, @username e e-mail; a conta no site e sair.
        Rectangle {
            id: accountCard
            visible: Account.state === "ready"
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(grid.width, accountRow.implicitWidth + 24)
            height: 56
            radius: 14
            color: Qt.alpha(tab.text.primary, 0.05)
            // Sair da conta pede um segundo clique, como as outras ações.
            readonly property bool armed: tab.armed === "account"
            // Foto e nome abrem a conta no site.
            Rectangle {
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                width: accountRow.width + 12
                height: 48
                radius: 12
                color: profileArea.containsMouse ? Qt.alpha(tab.text.primary, 0.06) : "transparent"
                MouseArea {
                    id: profileArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        tab.done()
                        Account.openAccountPage()
                    }
                }
                IconTip { text: qsTr("Abrir minha conta no site"); hovered: profileArea.containsMouse; tokens: tab.tokens }
            }
            Row {
                id: accountRow
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Item {
                    width: 34
                    height: 34
                    anchors.verticalCenter: parent.verticalCenter
                    Image {
                        anchors.fill: parent
                        visible: Account.avatar !== ""
                        source: Account.avatar
                        sourceSize: Qt.size(68, 68)
                        smooth: true
                        mipmap: true
                    }
                    Rectangle {
                        anchors.fill: parent
                        visible: Account.avatar === ""
                        radius: width / 2
                        color: Qt.alpha(tab.text.accent, 0.2)
                        Text {
                            anchors.centerIn: parent
                            text: (Account.username || "?").charAt(0).toUpperCase()
                            color: tab.text.accent
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(80, Math.min(Math.max(nameText.implicitWidth, mailText.implicitWidth), accountCard.width - 24 - 34 - 10 - accountButtons.width - 20))
                    Text {
                        id: nameText
                        width: parent.width
                        text: "@" + Account.username
                        elide: Text.ElideRight
                        color: tab.text.primary
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    Text {
                        id: mailText
                        width: parent.width
                        visible: Account.email !== ""
                        text: Account.email
                        elide: Text.ElideMiddle
                        color: tab.text.secondary
                        font.pixelSize: 11
                    }
                }
            }
            Row {
                id: accountButtons
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                // Sair da conta: ícone de sair; o segundo clique confirma.
                Rectangle {
                    width: accountCard.armed ? confirmLabel.implicitWidth + 24 : 30
                    height: 30
                    radius: 15
                    color: accountCard.armed ? Qt.alpha(tab.text.danger, 0.3)
                         : signOutArea.containsMouse ? Qt.alpha(tab.text.primary, 0.1) : Qt.alpha(tab.text.primary, 0.05)
                    Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Text {
                        visible: !accountCard.armed
                        anchors.centerIn: parent
                        text: "\uE748"
                        font.family: tab.iconFont
                        font.pixelSize: 13
                        color: signOutArea.containsMouse ? tab.text.dangerText : tab.text.secondary
                    }
                    Text {
                        id: confirmLabel
                        visible: accountCard.armed
                        anchors.centerIn: parent
                        text: qsTr("Sair da conta?")
                        color: tab.text.dangerText
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: signOutArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!accountCard.armed) {
                                tab.armed = "account"
                                disarm.restart()
                                return
                            }
                            tab.armed = ""
                            Account.signOut()
                        }
                    }
                    IconTip { text: accountCard.armed ? "" : qsTr("Sair da conta"); hovered: signOutArea.containsMouse; tokens: tab.tokens }
                }
            }
        }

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
