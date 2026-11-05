import QtQuick
import Tamashi

// Config > Funcionalidades > Claude: a bolinha ao lado da hora, os limites do plano
// e o Claude Code ao vivo na ilha (avisos, lista Agora, integração).
ConfigSection {
    id: sec

    readonly property string sectionName: "Funcionalidades · Claude"
    readonly property var holdOptions: [{ label: qsTr("desligado"), value: 0 }, { label: qsTr("10 s"), value: 10 },
                                        { label: qsTr("20 s"), value: 20 }, { label: qsTr("30 s"), value: 30 },
                                        { label: qsTr("60 s"), value: 60 }, { label: qsTr("120 s"), value: 120 }]
    readonly property var alertOptions: [{ label: qsTr("Abrir"), value: "open" }, { label: qsTr("Só pulsar"), value: "pulse" },
                                         { label: qsTr("Desligado"), value: "off" }]
    readonly property int installState: ClaudeSessions.installState
    // Página à vista: relê o settings.json (alguém pode ter mexido nele por fora).
    readonly property bool pageShown: tab.visible && tab.section === sectionName
    onPageShownChanged: if (pageShown) Qt.callLater(() => ClaudeSessions.refreshInstallState())
    Component.onCompleted: if (pageShown) Qt.callLater(() => ClaudeSessions.refreshInstallState())

    // O valor permitido mais perto (empate: o menor), como o clamp do C++.
    function nearestHold(v) {
        let best = 0
        for (const o of [0, 10, 20, 30, 60, 120])
            if (Math.abs(o - v) < Math.abs(best - v))
                best = o
        return best
    }

    // Lista de textos vinda da config (lista do C++: só tem length).
    function list(v) {
        const out = []
        if (v && typeof v.length === "number")
            for (let i = 0; i < v.length; ++i)
                if (typeof v[i] === "string" && v[i] !== "" && out.indexOf(v[i]) < 0)
                    out.push(v[i])
        return out
    }

    SettingRow {
        label: qsTr("Bolinha do Claude ao lado da hora")
        section: "Funcionalidades · Claude"
        keywords: "claude uso tokens gráfico bolinha anthropic"
        Toggle {
            checked: sec.value("claude.button", true)
            onToggled: value => sec.set("claude.button", value)
        }
    }
    SettingRow {
        label: qsTr("Bolha do Claude ao lado da ilha enquanto ele trabalha")
        section: "Funcionalidades · Claude"
        keywords: "claude bolha asterisco rodando esperando sessões agora"
        Toggle {
            checked: sec.value("claude.bubble", true)
            onToggled: value => sec.set("claude.bubble", value)
        }
    }
    SettingRow {
        id: limitsRow
        label: qsTr("Limites de 5 h e da semana")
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
        target: limitsRow
        section: "Funcionalidades · Claude"
        text: qsTr("Os tokens vêm do histórico que o Claude grava neste PC. Os limites usam o login do Claude "
            + "(~/.claude/.credentials.json) numa consulta só para api.anthropic.com, a mesma do /usage, "
            + "no máximo uma vez por minuto com a ilha aberta. O Claude Desktop não renova esse login: quando ele "
            + "vence, o Tamashi renova do mesmo jeito que o Claude Code (só com a Anthropic) e grava de volta "
            + "no mesmo arquivo. Se não der, mostra os últimos limites com a hora em que foram lidos.")
    }

    // Claude Code ao vivo na ilha.
    SettingRow {
        label: qsTr("Claude ao vivo na pílula")
        section: sec.sectionName
        keywords: "claude código sessão trabalhando pílula ao vivo ilha"
        Toggle {
            checked: sec.value("claude.live", true)
            onToggled: value => sec.set("claude.live", value)
        }
    }
    SettingRow {
        label: qsTr("O que mostrar na pílula")
        section: sec.sectionName
        keywords: "claude pílula ícone atividade completo"
        available: sec.value("claude.live", true)
        Choice {
            options: [{ label: qsTr("Completo"), value: "full" }, { label: qsTr("Atividade"), value: "activity" },
                      { label: qsTr("Só o ícone"), value: "icon" }]
            current: sec.value("claude.liveShow", "full")
            onPicked: value => sec.set("claude.liveShow", value)
        }
    }
    SettingRow {
        label: qsTr("Pedido de permissão")
        section: sec.sectionName
        keywords: "claude aviso permissão abrir pulsar card"
        Choice {
            options: sec.alertOptions
            current: sec.value("claude.alerts.permission", "open")
            onPicked: value => sec.set("claude.alerts.permission", value)
        }
    }
    SettingRow {
        label: qsTr("Pergunta do Claude")
        section: sec.sectionName
        keywords: "claude aviso pergunta abrir pulsar card"
        Choice {
            options: sec.alertOptions
            current: sec.value("claude.alerts.question", "open")
            onPicked: value => sec.set("claude.alerts.question", value)
        }
    }
    SettingRow {
        label: qsTr("Claude terminou (pronto)")
        section: sec.sectionName
        keywords: "claude aviso pronto terminou abrir pulsar card"
        Choice {
            options: sec.alertOptions
            current: sec.value("claude.alerts.done", "open")
            onPicked: value => sec.set("claude.alerts.done", value)
        }
    }
    SettingRow {
        id: holdRow
        label: qsTr("Segurar permissão e pergunta")
        section: sec.sectionName
        keywords: "claude segurar tempo espera permissão pergunta segundos"
        Choice {
            options: sec.holdOptions
            current: sec.nearestHold(sec.value("claude.holdAsk", 20))
            onPicked: value => sec.set("claude.holdAsk", value)
        }
    }
    SettingRow {
        label: qsTr("Segurar o aviso de pronto")
        section: sec.sectionName
        keywords: "claude segurar tempo pronto segundos"
        Choice {
            options: sec.holdOptions
            current: sec.nearestHold(sec.value("claude.holdDone", 30))
            onPicked: value => sec.set("claude.holdDone", value)
        }
    }
    SettingNote {
        target: holdRow
        section: sec.sectionName
        text: qsTr("Passado o tempo, a decisão volta para o Claude Code, que pergunta no terminal como sempre. "
            + "Em Silêncio, projeto escondido ou com a janela da sessão em foco, o aviso não segura nada.")
    }
    SettingRow {
        label: qsTr("Contexto no card")
        section: sec.sectionName
        keywords: "claude card contexto pedido motivo prompt"
        Choice {
            options: [{ label: qsTr("Os dois"), value: "both" }, { label: qsTr("Pedido"), value: "prompt" },
                      { label: qsTr("Motivo"), value: "reason" }]
            current: sec.value("claude.context", "both")
            onPicked: value => sec.set("claude.context", value)
        }
    }
    SettingRow {
        label: qsTr("\"Sempre permitir\" no card")
        section: sec.sectionName
        keywords: "claude sempre permitir botão permissão"
        Toggle {
            checked: sec.value("claude.showAlways", true)
            onToggled: value => sec.set("claude.showAlways", value)
        }
    }
    SettingRow {
        label: qsTr("\"Abrir chat\" no aviso de pronto")
        section: sec.sectionName
        keywords: "claude abrir chat botão pronto"
        Toggle {
            checked: sec.value("claude.showOpenChat", true)
            onToggled: value => sec.set("claude.showOpenChat", value)
        }
    }
    SettingRow {
        label: qsTr("Cor do Claude")
        section: sec.sectionName
        keywords: "claude cor laranja tema ícone"
        Choice {
            options: [{ label: qsTr("Laranja do Claude"), value: "claude" }, { label: qsTr("Cor do tema"), value: "theme" }]
            current: sec.value("claude.color", "claude")
            onPicked: value => sec.set("claude.color", value)
        }
    }
    SettingRow {
        label: qsTr("Ícone")
        section: sec.sectionName
        keywords: "claude ícone asterisco tama glifo"
        Choice {
            options: [{ label: qsTr("Asterisco"), value: "asterisk" }, { label: "Tama", value: "tama" }]
            current: sec.value("claude.glyph", "asterisk")
            onPicked: value => sec.set("claude.glyph", value)
        }
    }
    SettingRow {
        label: qsTr("Som nos avisos")
        section: sec.sectionName
        keywords: "claude som aviso beep"
        Toggle {
            checked: sec.value("claude.sound", false)
            onToggled: value => sec.set("claude.sound", value)
        }
    }
    SettingRow {
        label: qsTr("Respeitar o Silêncio e a tela cheia")
        section: sec.sectionName
        keywords: "claude silêncio tela cheia quieto não perturbe"
        Toggle {
            checked: sec.value("claude.quiet", true)
            onToggled: value => sec.set("claude.quiet", value)
        }
    }
    SettingRow {
        id: desktopRow
        label: qsTr("Responder pela ilha também no Claude Desktop (experimental)")
        section: sec.sectionName
        keywords: "claude desktop aba code responder interativo experimental"
        Toggle {
            checked: sec.value("claude.interactiveDesktop", false)
            onToggled: value => sec.set("claude.interactiveDesktop", value)
        }
    }
    SettingNote {
        target: desktopRow
        section: sec.sectionName
        text: qsTr("No Claude Desktop, o aviso só segura a resposta depois de conferir a aba Code; "
            + "por isso é experimental. Sem isso, o Desktop só mostra o aviso e responde no próprio app.")
    }

    // Projetos escondidos: nunca avisam nem aparecem na lista.
    SettingRow {
        id: hiddenRow
        readonly property var hidden: sec.list(sec.value("claude.hiddenProjects", []))
        // Projetos vistos nas sessões e ainda não escondidos.
        readonly property var candidates: {
            const out = []
            const seen = ClaudeSessions.sessions
            for (let i = 0; i < seen.length; ++i) {
                const p = seen[i].project
                if (p && !out.some(o => o.toLowerCase() === p.toLowerCase())
                    && !hidden.some(h => h.toLowerCase() === p.toLowerCase()))
                    out.push(p)
            }
            return out
        }
        label: qsTr("Projetos escondidos")
        section: sec.sectionName
        keywords: "claude projeto esconder ignorar lista aviso"
        Flow {
            width: Math.min(360, sec.tab.listWidth - (sec.tab.compact ? 0 : 160))
            spacing: 4
            layoutDirection: sec.tab.compact ? Qt.LeftToRight : Qt.RightToLeft
            Repeater {
                model: hiddenRow.hidden
                delegate: RemovableChip {
                    required property string modelData
                    label: modelData
                    onRemoved: sec.set("claude.hiddenProjects", hiddenRow.hidden.filter(p => p !== modelData))
                }
            }
            Repeater {
                model: hiddenRow.candidates
                delegate: PillButton {
                    required property string modelData
                    height: 26
                    label: "+ " + modelData
                    onClicked: sec.set("claude.hiddenProjects", hiddenRow.hidden.concat([modelData]))
                }
            }
            Text {
                visible: hiddenRow.hidden.length === 0 && hiddenRow.candidates.length === 0
                text: qsTr("nenhum projeto visto ainda")
                color: sec.text.secondary
                font.pixelSize: 12
            }
        }
    }

    // Partes da lista "Agora" na aba Claude.
    SettingRow {
        label: qsTr("Lista Agora: sessões")
        section: sec.sectionName
        keywords: "claude lista agora sessões aba widget"
        Toggle {
            checked: sec.value("claude.widget.sessions", true)
            onToggled: value => sec.set("claude.widget.sessions", value)
        }
    }
    SettingRow {
        label: qsTr("Lista Agora: contexto %")
        section: sec.sectionName
        keywords: "claude lista agora contexto porcentagem widget"
        Toggle {
            checked: sec.value("claude.widget.context", true)
            onToggled: value => sec.set("claude.widget.context", value)
        }
    }
    SettingRow {
        label: qsTr("Lista Agora: tempo")
        section: sec.sectionName
        keywords: "claude lista agora tempo relógio widget"
        Toggle {
            checked: sec.value("claude.widget.time", true)
            onToggled: value => sec.set("claude.widget.time", value)
        }
    }
    SettingRow {
        label: qsTr("Lista Agora: tarefas em segundo plano")
        section: sec.sectionName
        keywords: "claude lista agora segundo plano background tarefas widget"
        Toggle {
            checked: sec.value("claude.widget.background", true)
            onToggled: value => sec.set("claude.widget.background", value)
        }
    }

    // Os hooks no ~/.claude/settings.json.
    SettingRow {
        id: hooksRow
        label: qsTr("Integração com o Claude Code")
        section: sec.sectionName
        keywords: "claude integração hooks instalar remover atualizar settings"
        Row {
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: sec.installState === ClaudeSessions.Installed ? qsTr("Instalada")
                    : sec.installState === ClaudeSessions.Outdated ? qsTr("Desatualizada") : qsTr("Não instalada")
                color: sec.installState === ClaudeSessions.Installed ? "#3ccf6e"
                     : sec.installState === ClaudeSessions.Outdated ? "#f5c84b" : sec.text.secondary
                font.pixelSize: 12
            }
            PillButton {
                visible: sec.installState !== ClaudeSessions.Installed
                accent: true
                label: sec.installState === ClaudeSessions.Outdated ? qsTr("Atualizar") : qsTr("Instalar")
                // Fora do handler do clique (laço aninhado).
                onClicked: Qt.callLater(() => ClaudeSessions.install())
            }
            PillButton {
                visible: sec.installState !== ClaudeSessions.Missing
                label: qsTr("Remover")
                onClicked: Qt.callLater(() => ClaudeSessions.uninstall())
            }
        }
    }
    // Por que o último Instalar/Remover falhou, logo embaixo da linha.
    Text {
        visible: ClaudeSessions.installError !== "" && !sec.tab.filtering && sec.tab.section === sec.sectionName
                 && !sec.tab.feedbackOpen
        width: sec.tab.listWidth
        wrapMode: Text.WordWrap
        text: ClaudeSessions.installError
        color: "#ff6b6b"
        font.pixelSize: 11
        bottomPadding: 6
    }
    SettingNote {
        target: hooksRow
        section: sec.sectionName
        text: qsTr("Instalar acrescenta hooks do Tamashi em ~/.claude/settings.json, com cópia em "
            + "~/.claude/settings.json.tamashi-bak. O Tamashi regrava o arquivo formatado (chaves em ordem "
            + "alfabética); o original fica nessa cópia. Só as entradas do Tamashi são tocadas; hooks e statusline "
            + "seus ficam como estão, e Remover tira só as nossas. Se o Tamashi estiver fechado, o Claude Code "
            + "segue normal. O Claude Code também avisa por conta própria: para não avisar duas vezes, desligue "
            + "as notificações dele no próprio Claude Code com /config (notifications).")
    }
}
