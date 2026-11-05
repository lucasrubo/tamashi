import QtQuick
import Tamashi

// Config > Funcionalidades > Notas: a pasta das notas e ligar o Tamashi às IAs (MCP).
ConfigSection {
    id: sec
    property string connectMessage: ""
    property string copied: ""

    function copy(what, text) {
        Notes.copyText(text)
        copied = what
        copiedTimer.restart()
    }
    Timer { id: copiedTimer; interval: 2000; onTriggered: sec.copied = "" }

    SettingRow {
        label: qsTr("Pasta das notas")
        section: "Funcionalidades · Notas"
        keywords: "notas pasta caminho obsidian vault onedrive"
        Row {
            spacing: 6
            Rectangle {
                width: Math.min(260, sec.tab.listWidth - (sec.tab.compact ? 0 : 230))
                height: 28
                radius: 14
                color: Qt.alpha(sec.text.primary, 0.05)
                border.width: 1
                border.color: rootInput.activeFocus ? Qt.alpha(sec.text.accent, 0.5) : Qt.alpha(sec.text.primary, 0.08)
                TextInput {
                    id: rootInput
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    text: Notes.root
                    color: sec.text.primary
                    selectionColor: Qt.alpha(sec.text.accent, 0.4)
                    font.pixelSize: 11
                    clip: true
                    selectByMouse: true
                    // Enter grava; vazio volta ao padrão.
                    onAccepted: {
                        sec.set("notes.root", text.trim() === Notes.defaultRoot ? "" : text.trim())
                        focus = false
                        sec.tab.editingField = false
                    }
                    Keys.onEscapePressed: { text = Notes.root; focus = false; sec.tab.editingField = false }
                }
                // Até o clique a ilha não aceita teclado: pede como na pesquisa.
                MouseArea {
                    anchors.fill: parent
                    enabled: !rootInput.activeFocus
                    cursorShape: Qt.IBeamCursor
                    onClicked: {
                        sec.tab.fieldItem = rootInput
                        sec.tab.editingField = true
                        rootInput.forceActiveFocus()
                    }
                }
            }
            PillButton {
                label: qsTr("Abrir")
                onClicked: Notes.openFolder()
            }
            PillButton {
                visible: Notes.root !== Notes.defaultRoot
                label: qsTr("Padrão")
                onClicked: sec.set("notes.root", "")
            }
        }
    }
    SettingRow {
        id: connectRow
        label: qsTr("Conectar às IAs deste PC")
        section: "Funcionalidades · Notas"
        keywords: "mcp ia inteligência artificial notas conectar claude desktop cursor windsurf gemini lm studio vs code copilot"
        PillButton {
            label: qsTr("Conectar")
            accent: true
            onClicked: sec.connectMessage = Notes.connectAis()
        }
    }
    SettingNote {
        section: "Funcionalidades · Notas"
        shownWhen: sec.connectMessage !== "" && !sec.tab.filtering && sec.tab.section === section
        text: sec.connectMessage
        pinned: true
        color: sec.text.accent
    }
    SettingRow {
        label: qsTr("Outra IA (MCP)")
        section: "Funcionalidades · Notas"
        keywords: "mcp ia json configuração comando chatgpt codex cline zed outra"
        Row {
            spacing: 6
            PillButton {
                label: sec.copied === "json" ? qsTr("Copiado") : qsTr("Copiar JSON")
                onClicked: sec.copy("json", Notes.mcpConfig)
            }
            PillButton {
                label: sec.copied === "cmd" ? qsTr("Copiado") : qsTr("Copiar comando")
                onClicked: sec.copy("cmd", Notes.mcpCommand)
            }
        }
    }
    SettingRow {
        label: qsTr("Claude Code")
        section: "Funcionalidades · Notas"
        keywords: "mcp claude code terminal comando notas"
        PillButton {
            label: sec.copied === "claude" ? qsTr("Copiado") : qsTr("Copiar o comando")
            onClicked: sec.copy("claude", Notes.claudeCodeCommand)
        }
    }
    SettingNote {
        target: connectRow
        section: "Funcionalidades · Notas"
        text: qsTr("As notas são arquivos .md nessa pasta (abrem no Obsidian também) e ficam só no seu PC. "
            + "Conectada, a IA lê, busca, cria e organiza as notas pelo Tamashi (MCP), sem sair da pasta; "
            + "o que ela apaga vai para a lixeira das notas. O botão Conectar acha Claude Desktop, Cursor, Windsurf, "
            + "Gemini CLI, LM Studio e VS Code. Para outra IA, cole o JSON na configuração de MCP dela "
            + "ou use o comando como servidor stdio.")
    }
}
