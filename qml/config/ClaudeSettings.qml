import QtQuick
import Tamashi

// Config > Funcionalidades > Claude: a bolinha ao lado da hora e os limites do plano.
ConfigSection {
    id: sec

    SettingRow {
        label: "Bolinha do Claude ao lado da hora"
        section: "Funcionalidades · Claude"
        keywords: "claude uso tokens gráfico bolinha anthropic"
        Toggle {
            checked: sec.value("claude.button", true)
            onToggled: value => sec.set("claude.button", value)
        }
    }
    SettingRow {
        label: "Limites de 5 h e da semana"
        section: "Funcionalidades · Claude"
        keywords: "claude limite plano sessão semana login anthropic api"
        Toggle {
            checked: sec.value("claude.limits", false)
            onToggled: value => {
                sec.set("claude.limits", value)
                ClaudeUsage.refresh()
            }
        }
    }
    // O que ligar os limites faz com o login.
    SettingNote {
        section: "Funcionalidades · Claude"
        text: "Os tokens vêm do histórico que o Claude grava neste PC. Os limites usam o login do Claude "
            + "(~/.claude/.credentials.json) numa consulta só para api.anthropic.com, a mesma do /usage, "
            + "no máximo uma vez por minuto com a ilha aberta. O Tamashi não guarda nem renova o login."
    }
}
