import QtQuick
import Tamashi

// Config > Sobre: código e issues no GitHub, versão e atualização, reiniciar.
ConfigSection {
    id: sec

    readonly property string repoUrl: "https://github.com/lucasrubo/tamashi"

    // Fora do clique (callLater): abrir o navegador roda um laço de mensagens.
    function openRepo(path) {
        Qt.callLater(() => Qt.openUrlExternally(sec.repoUrl + path))
    }

    SettingRow {
        label: qsTr("Enviar feedback")
        section: "Sobre"
        keywords: "bug ideia sugestão problema github issue"
        PillButton {
            label: qsTr("Bug ou ideia")
            onClicked: sec.openRepo("/issues")
        }
    }
    SettingRow {
        label: qsTr("Código aberto")
        section: "Sobre"
        keywords: "github repositório fonte licença"
        PillButton {
            label: qsTr("Ver no GitHub")
            onClicked: sec.openRepo("")
        }
    }
    SettingRow {
        label: qsTr("Reiniciar o Tamashi")
        section: "Sobre"
        PillButton {
            label: qsTr("Reiniciar")
            onClicked: Shell.restart()
        }
    }
    // Versão instalada e consulta manual de atualização.
    SettingRow {
        label: qsTr("Versão %1").arg(Updater.currentVersion)
        section: "Sobre"
        keywords: "atualização atualizar update"
        Row {
            spacing: 10
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Updater.checking ? qsTr("Procurando…")
                    : Updater.state === "available" ? qsTr("Nova: %1").arg(Updater.latestVersion)
                    : Updater.state === "downloading" ? qsTr("Baixando %1%").arg(Math.round(Updater.progress * 100))
                    : Updater.state === "installing" ? qsTr("Instalando…")
                    : Updater.state === "error" ? qsTr("Falhou: %1").arg(Updater.error)
                    : Updater.upToDate ? qsTr("Atualizado") : ""
                color: Updater.state === "available" ? sec.text.accent : sec.text.secondary
                font.pixelSize: 12
            }
            PillButton {
                readonly property bool canInstall: Updater.state === "available" || Updater.state === "error"
                visible: Updater.state !== "downloading" && Updater.state !== "installing"
                label: canInstall ? qsTr("Atualizar") : qsTr("Procurar atualização")
                accent: canInstall
                enabled: !Updater.checking
                onClicked: canInstall ? Updater.install() : Updater.checkNow()
            }
        }
    }
}
