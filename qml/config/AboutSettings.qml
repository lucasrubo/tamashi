import QtQuick
import Tamashi

// Config > Sobre: feedback, versão e atualização, reiniciar.
ConfigSection {
    id: sec

    function focusFeedback() {
        feedbackInput.forceActiveFocus()
    }

    SettingRow {
        label: "Enviar feedback"
        section: "Sobre"
        keywords: "bug ideia sugestão problema"
        PillButton {
            label: sec.tab.feedbackOpen ? "Fechar" : "Bug ou ideia"
            on: sec.tab.feedbackOpen
            onClicked: {
                sec.tab.feedbackOpen = !sec.tab.feedbackOpen
                if (sec.tab.feedbackOpen) {
                    Feedback.reset()
                    feedbackInput.text = ""
                }
            }
        }
    }
    // Texto do feedback: tipo, mensagem e enviar.
    Column {
        visible: sec.tab.section === "Sobre" && sec.tab.feedbackOpen && !sec.tab.filtering
        width: sec.width
        spacing: 8

        Text {
            visible: Feedback.state === "sent"
            text: "Valeu! Feedback enviado."
            color: sec.text.accent
            font.pixelSize: 13
        }
        Segmented {
            visible: Feedback.state !== "sent"
            options: [{ label: "Bug", value: "bug" }, { label: "Ideia", value: "ideia" }]
            current: sec.tab.feedbackKind
            onPicked: value => sec.tab.feedbackKind = value
        }
        Rectangle {
            visible: Feedback.state !== "sent"
            width: parent.width
            height: 96
            radius: 12
            color: Qt.alpha(sec.text.primary, 0.05)
            border.width: 1
            border.color: feedbackInput.activeFocus ? Qt.alpha(sec.text.accent, 0.5) : Qt.alpha(sec.text.primary, 0.08)
            Flickable {
                id: feedbackFlick
                anchors.fill: parent
                anchors.margins: 10
                contentHeight: feedbackInput.contentHeight
                clip: true
                TextEdit {
                    id: feedbackInput
                    width: feedbackFlick.width
                    wrapMode: TextEdit.Wrap
                    color: sec.text.primary
                    selectionColor: Qt.alpha(sec.text.accent, 0.4)
                    font.pixelSize: 13
                    selectByMouse: true
                    onCursorRectangleChanged: {
                        if (cursorRectangle.y + cursorRectangle.height > feedbackFlick.contentY + feedbackFlick.height)
                            feedbackFlick.contentY = cursorRectangle.y + cursorRectangle.height - feedbackFlick.height
                    }
                    Keys.onEscapePressed: sec.tab.feedbackOpen = false
                }
                Text {
                    visible: feedbackInput.text.length === 0
                    text: sec.tab.feedbackKind === "bug" ? "O que aconteceu? Como reproduzir?" : "Conta a sua ideia"
                    color: sec.text.secondary
                    font.pixelSize: 13
                }
            }
        }
        Row {
            visible: Feedback.state !== "sent"
            spacing: 10
            PillButton {
                label: Feedback.state === "sending" ? "Enviando…" : "Enviar"
                accent: true
                height: 30
                enabled: feedbackInput.text.trim().length > 0 && Feedback.state !== "sending"
                onClicked: Feedback.send(sec.tab.feedbackKind, feedbackInput.text)
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: Feedback.state === "error"
                text: "Não deu para enviar. Tente de novo."
                color: sec.text.dangerText
                font.pixelSize: 12
            }
        }
    }
    SettingRow {
        label: "Reiniciar o Tamashi"
        section: "Sobre"
        PillButton {
            label: "Reiniciar"
            onClicked: Shell.restart()
        }
    }
    // Versão instalada e consulta manual de atualização.
    SettingRow {
        label: "Versão " + Updater.currentVersion
        section: "Sobre"
        keywords: "atualização atualizar update"
        Row {
            spacing: 10
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Updater.checking ? "Procurando…"
                    : Updater.state === "available" ? "Nova: " + Updater.latestVersion
                    : Updater.state === "downloading" ? "Baixando " + Math.round(Updater.progress * 100) + "%"
                    : Updater.state === "installing" ? "Instalando…"
                    : Updater.state === "error" ? "Falhou: " + Updater.error
                    : Updater.upToDate ? "Atualizado" : ""
                color: Updater.state === "available" ? sec.text.accent : sec.text.secondary
                font.pixelSize: 12
            }
            PillButton {
                readonly property bool canInstall: Updater.state === "available" || Updater.state === "error"
                visible: Updater.state !== "downloading" && Updater.state !== "installing"
                label: canInstall ? "Atualizar" : "Procurar atualização"
                accent: canInstall
                enabled: !Updater.checking
                onClicked: canInstall ? Updater.install() : Updater.checkNow()
            }
        }
    }
}
