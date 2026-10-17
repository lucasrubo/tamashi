import QtQuick
import Tamashi

// Config > Notas: a pasta das notas e ligar o Tamashi às IAs (MCP).
ConfigSection {
    id: sec
    property string claudeMessage: ""
    property bool copied: false

    SettingRow {
        label: "Pasta das notas"
        section: "Notas"
        keywords: "notas pasta caminho obsidian vault onedrive"
        Row {
            spacing: 6
            Rectangle {
                width: Math.min(260, sec.tab.layoutWidth - (sec.tab.compact ? 0 : 230))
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
                label: "Abrir"
                onClicked: Notes.openFolder()
            }
            PillButton {
                visible: Notes.root !== Notes.defaultRoot
                label: "Padrão"
                onClicked: sec.set("notes.root", "")
            }
        }
    }
    SettingRow {
        label: "Conectar ao Claude Desktop"
        section: "Notas"
        keywords: "mcp claude ia inteligência artificial notas desktop conectar"
        PillButton {
            label: "Conectar"
            accent: true
            onClicked: sec.claudeMessage = Notes.connectClaudeDesktop()
        }
    }
    SettingNote {
        section: "Notas"
        visible: sec.claudeMessage !== "" && !sec.tab.filtering && sec.tab.section === "Notas"
        text: sec.claudeMessage
        color: sec.text.accent
    }
    SettingRow {
        label: "Claude Code"
        section: "Notas"
        keywords: "mcp claude code terminal comando notas"
        PillButton {
            label: sec.copied ? "Copiado" : "Copiar o comando"
            onClicked: {
                Notes.copyText(Notes.claudeCodeCommand)
                sec.copied = true
                copiedTimer.restart()
            }
            Timer { id: copiedTimer; interval: 2000; onTriggered: sec.copied = false }
        }
    }
    SettingNote {
        section: "Notas"
        text: "As notas são arquivos .md nessa pasta (abrem no Obsidian também) e ficam só no seu PC. "
            + "Conectado, o Claude lê, busca, cria e organiza as notas pelo Tamashi (MCP), sem sair da pasta; "
            + "o que ele apaga vai para a lixeira das notas. Outras IAs com MCP usam o mesmo comando: "
            + "tamashi.exe --mcp."
    }
}
