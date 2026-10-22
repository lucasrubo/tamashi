import QtQuick
import Tamashi

// Painel Claude (bolinha ao lado da hora): limites do plano (sessão de 5 h e
// semana), tokens de hoje e os últimos 7 dias, como o Claude Code e o Claude
// Desktop gravam neste PC (ClaudeUsage).
Item {
    id: tab

    required property var tokens
    required property real layoutWidth
    signal done()

    readonly property var text: tokens.text
    readonly property color claude: "#d97757"
    readonly property real panelWidth: Math.min(layoutWidth, 560)
    // Estreito (ilha nas laterais): os cards e o gráfico um embaixo do outro.
    readonly property bool compact: panelWidth < 420
    readonly property real cardHeight: 164

    implicitWidth: panelWidth
    // Com a lista Agora o painel pode passar da altura da ilha: rola.
    property real maxHeight: 100000
    // Uso (limites, tokens, gráfico) minimizado: fica só o ícone do gráfico.
    readonly property bool usageCollapsed: (Config.shell.claude || {}).usageCollapsed === true
    function setUsageCollapsed(on) {
        Config.setValue("shell", "claude.usageCollapsed", on)
    }
    readonly property real contentH: (sessionList.shown ? sessionList.height + 14 : 0) + usageBar.height
        + (usageCollapsed ? 0 : 8 + cards.height + 14 + history.height)
    implicitHeight: Math.min(maxHeight, contentH)

    function abbrev(n) {
        if (n >= 1e9) return (n / 1e9).toFixed(1) + "B"
        // 39M, não 39.0M; 4.8M com a casa.
        if (n >= 1e7) return Math.round(n / 1e6) + "M"
        if (n >= 1e6) return (n / 1e6).toFixed(1) + "M"
        if (n >= 1e3) return Math.round(n / 1e3) + "k"
        return Math.round(n) + ""
    }
    function resetsIn(ms) {
        if (!ms) return ""
        const m = Math.max(0, Math.round((ms - Date.now()) / 60000))
        if (m >= 1440) return qsTr("reinicia em %1d %2h").arg(Math.floor(m / 1440)).arg(Math.floor((m % 1440) / 60))
        if (m >= 60) return qsTr("reinicia em %1h %2m").arg(Math.floor(m / 60)).arg(m % 60)
        return qsTr("reinicia em %1 min").arg(m)
    }
    // "às 21:40" hoje, "ontem às 21:40", senão a data.
    function staleWhen(ms) {
        if (!ms) return ""
        const d = new Date(ms), now = new Date(tab.now)
        const hm = Qt.formatTime(d, "hh:mm")
        if (d.toDateString() === now.toDateString()) return qsTr("às %1").arg(hm)
        const y = new Date(now); y.setDate(now.getDate() - 1)
        if (d.toDateString() === y.toDateString()) return qsTr("ontem às %1").arg(hm)
        return qsTr("em %1 às %2").arg(Qt.formatDate(d, qsTr("dd/MM"))).arg(hm)
    }
    readonly property var dayNames: [qsTr("dom"), qsTr("seg"), qsTr("ter"), qsTr("qua"), qsTr("qui"), qsTr("sex"), qsTr("sáb")]

    // Os horários de reinício andam sozinhos.
    property real now: Date.now()
    Timer { interval: 30000; repeat: true; running: true; onTriggered: tab.now = Date.now() }

    component Card: Rectangle {
        radius: 16
        color: Qt.alpha(tab.text.primary, 0.04)
        border.width: 1
        border.color: Qt.alpha(tab.text.primary, 0.07)
    }

    // Uma barra de limite: rótulo, porcentagem e quando reinicia.
    component LimitBar: Column {
        id: bar
        required property string label
        required property real value
        required property real resetsAt
        width: parent.width
        spacing: 5
        Item {
            width: parent.width
            height: barLabel.height
            Text { id: barLabel; text: bar.label; color: tab.text.primary; font.pixelSize: 12 }
            Text {
                anchors.right: parent.right
                text: Math.round(bar.value * 100) + "%"
                color: tab.claude
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }
        Rectangle {
            width: parent.width
            height: 6
            radius: 3
            color: Qt.alpha(tab.text.primary, 0.08)
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, bar.value))
                height: parent.height
                radius: 3
                color: tab.claude
                Behavior on width { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            }
        }
        Text {
            text: tab.now && tab.resetsIn(bar.resetsAt)
            color: tab.text.secondary
            font.pixelSize: 10
        }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: tab.contentH
        clip: true
        interactive: tab.contentH > height
        boundsBehavior: Flickable.StopAtBounds
        Item {
            id: content
            // Tudo centrado na ilha ou no widget.
            x: Math.max(0, (flick.width - width) / 2)
            width: tab.panelWidth
            height: tab.contentH
        // "USO" com o botão de minimizar; minimizado, só o ícone do gráfico.
        Item {
            id: usageBar
            anchors.top: sessionList.shown ? sessionList.bottom : parent.top
            anchors.topMargin: sessionList.shown ? 14 : 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: tab.panelWidth
            height: 24
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !tab.usageCollapsed
                text: qsTr("USO")
                color: tab.text.secondary
                font.pixelSize: 10
                font.letterSpacing: 0.8
            }
            Rectangle {
                id: usageBtn
                anchors.verticalCenter: parent.verticalCenter
                // Minimizado: "Ver uso" no meio (o uso em anéis já está no botão
                // do Claude no canto); aberto, o traço de minimizar no canto.
                x: tab.usageCollapsed ? (parent.width - width) / 2 : parent.width - width
                width: tab.usageCollapsed ? seeUsage.implicitWidth + 24 : 24
                height: 24
                radius: height / 2
                color: usageArea.containsMouse ? Qt.alpha(tab.text.primary, 0.1) : Qt.alpha(tab.text.primary, tab.usageCollapsed ? 0.05 : 0)
                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Text {
                    id: seeUsage
                    anchors.centerIn: parent
                    visible: tab.usageCollapsed
                    text: qsTr("Ver uso  ⌄")
                    color: tab.text.secondary
                    font.pixelSize: 11
                }
                // Minimizar: um traço.
                Rectangle {
                    anchors.centerIn: parent
                    visible: !tab.usageCollapsed
                    width: 10
                    height: 1.5
                    radius: 1
                    color: tab.text.secondary
                }
                MouseArea {
                    id: usageArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tab.setUsageCollapsed(!tab.usageCollapsed)
                }
                IconTip {
                    text: !tab.usageCollapsed ? qsTr("Minimizar o uso")
                        : ClaudeUsage.hasLimits ? qsTr("Sessão %1% · semana %2%").arg(Math.round(ClaudeUsage.session * 100)).arg(Math.round(ClaudeUsage.week * 100))
                        : qsTr("Mostrar o uso")
                    hovered: usageArea.containsMouse
                    tokens: tab.tokens
                }
            }
        }

        Grid {
            id: cards
            visible: !tab.usageCollapsed
            anchors.top: usageBar.bottom
            anchors.topMargin: 8
            anchors.horizontalCenter: parent.horizontalCenter
            columns: tab.compact ? 1 : 2
            spacing: 12
            readonly property real cardWidth: tab.compact ? tab.panelWidth : (tab.panelWidth - spacing) / 2

            // Limites do plano.
            Card {
                width: cards.cardWidth
                height: tab.cardHeight
                Item {
                    id: limitsHead
                    x: 14
                    y: 12
                    width: parent.width - 28
                    height: 22
                    Text {
                        id: star
                        anchors.verticalCenter: parent.verticalCenter
                        text: "✻"
                        color: tab.claude
                        font.pixelSize: 15
                    }
                    Text {
                        anchors.left: star.right
                        anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Claude"
                        color: tab.text.primary
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                    }
                    // Plano (Pro, Max...) e o botão de atualizar.
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Rectangle {
                            visible: ClaudeUsage.plan !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            width: planText.implicitWidth + 14
                            height: 18
                            radius: 9
                            color: Qt.alpha(tab.claude, 0.16)
                            Text {
                                id: planText
                                anchors.centerIn: parent
                                text: ClaudeUsage.plan.charAt(0).toUpperCase() + ClaudeUsage.plan.slice(1)
                                color: tab.claude
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                            }
                        }
                        Rectangle {
                            width: 22
                            height: 22
                            radius: 11
                            color: refreshArea.containsMouse ? Qt.alpha(tab.text.primary, 0.1) : "transparent"
                            Text {
                                id: refreshGlyph
                                anchors.centerIn: parent
                                text: ""
                                font.family: "Segoe Fluent Icons"
                                font.pixelSize: 11
                                color: refreshArea.containsMouse ? tab.text.accent : tab.text.secondary
                                RotationAnimation on rotation {
                                    running: ClaudeUsage.loading
                                    loops: Animation.Infinite
                                    from: 0
                                    to: 360
                                    duration: 900
                                }
                                // Parou de girar: volta reto.
                                onRotationChanged: if (!ClaudeUsage.loading && rotation !== 0) rotation = 0
                            }
                            MouseArea {
                                id: refreshArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ClaudeUsage.refresh()
                            }
                            IconTip { text: qsTr("Atualizar"); hovered: refreshArea.containsMouse; tokens: tab.tokens }
                        }
                    }
                }
                Column {
                    x: 14
                    anchors.top: limitsHead.bottom
                    anchors.topMargin: 12
                    width: parent.width - 28
                    spacing: 12
                    visible: ClaudeUsage.hasLimits
                    LimitBar { label: qsTr("Sessão · 5h"); value: ClaudeUsage.session; resetsAt: ClaudeUsage.sessionResetsAt }
                    LimitBar { label: qsTr("Semana · 7d"); value: ClaudeUsage.week; resetsAt: ClaudeUsage.weekResetsAt }
                    // A consulta de agora falhou: estes são os últimos que deram certo.
                    Text {
                        visible: ClaudeUsage.limitsStale
                        width: parent.width
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        text: qsTr("Atualizado %1").arg(tab.staleWhen(ClaudeUsage.limitsAt))
                            + (ClaudeUsage.limitsError !== "" ? " · " + ClaudeUsage.limitsError : "")
                        color: tab.text.secondary
                        font.pixelSize: 10
                    }
                }
                // Sem limites: por que (desligado na Config, login, erro).
                Text {
                    visible: !ClaudeUsage.hasLimits
                    x: 14
                    anchors.top: limitsHead.bottom
                    anchors.topMargin: 16
                    width: parent.width - 28
                    wrapMode: Text.WordWrap
                    text: !ClaudeUsage.limitsOn ? qsTr("Os limites de 5 h e da semana ficam desligados. Ligue em Config › Claude.")
                        : ClaudeUsage.limitsError !== "" ? ClaudeUsage.limitsError : qsTr("Carregando…")
                    color: tab.text.secondary
                    font.pixelSize: 12
                    lineHeight: 1.15
                }
            }

            // Tokens de hoje.
            Card {
                width: cards.cardWidth
                height: tab.cardHeight
                Column {
                    x: 14
                    y: 12
                    width: parent.width - 28
                    spacing: 2
                    Text { text: qsTr("TOKENS HOJE"); color: tab.text.secondary; font.pixelSize: 10; font.letterSpacing: 0.8 }
                    Text {
                        text: tab.abbrev(ClaudeUsage.tokensToday)
                        color: tab.text.primary
                        font.pixelSize: 30
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                    }
                    Text {
                        text: (ClaudeUsage.responsesToday === 1 ? qsTr("1 resposta") : qsTr("%1 respostas").arg(ClaudeUsage.responsesToday))
                        color: tab.text.secondary
                        font.pixelSize: 11
                        bottomPadding: 6
                    }
                    Repeater {
                        model: [[qsTr("Entrada"), ClaudeUsage.inputToday], [qsTr("Saída"), ClaudeUsage.outputToday],
                                [qsTr("Cache lido"), ClaudeUsage.cacheReadToday], [qsTr("Cache escrito"), ClaudeUsage.cacheWriteToday]]
                        delegate: Item {
                            required property var modelData
                            width: parent.width
                            height: 15
                            Text { text: modelData[0]; color: tab.text.secondary; font.pixelSize: 11 }
                            Text {
                                anchors.right: parent.right
                                text: tab.abbrev(modelData[1])
                                color: tab.text.primary
                                font.pixelSize: 11
                                font.features: { "tnum": 1 }
                            }
                        }
                    }
                }
            }
        }

        // Sessões do Claude Code agora.
        ClaudeSessionList {
            id: sessionList
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            tokens: tab.tokens
            panelWidth: tab.panelWidth
            onChatOpened: tab.done()
        }

        // 7 dias, últimas 5 h e o gráfico por dia.
        Item {
            id: history
            visible: !tab.usageCollapsed
            anchors.top: cards.bottom
            anchors.topMargin: 14
            anchors.horizontalCenter: parent.horizontalCenter
            width: tab.panelWidth
            height: tab.compact ? 64 + 14 + 80 : 92

            Row {
                id: totals
                spacing: 22
                Column {
                    Text { text: qsTr("7 DIAS"); color: tab.text.secondary; font.pixelSize: 10; font.letterSpacing: 0.8 }
                    Text { text: tab.abbrev(ClaudeUsage.tokens7d); color: tab.text.primary; font.pixelSize: 17; font.weight: Font.Bold }
                    Text { text: (ClaudeUsage.responses7d === 1 ? qsTr("1 resposta") : qsTr("%1 respostas").arg(ClaudeUsage.responses7d)); color: tab.text.secondary; font.pixelSize: 10 }
                }
                Column {
                    Text { text: qsTr("ÚLTIMAS 5H"); color: tab.text.secondary; font.pixelSize: 10; font.letterSpacing: 0.8 }
                    Text { text: tab.abbrev(ClaudeUsage.tokens5h); color: tab.text.primary; font.pixelSize: 17; font.weight: Font.Bold }
                }
            }

            Row {
                id: chart
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                readonly property real maxTokens: Math.max(1, ...ClaudeUsage.days.map(d => d.tokens))
                readonly property real barArea: 62
                width: tab.compact ? parent.width : parent.width - totals.width - 28
                spacing: 6
                Repeater {
                    model: ClaudeUsage.days
                    delegate: Item {
                        required property var modelData
                        required property int index
                        readonly property bool today: index === ClaudeUsage.days.length - 1
                        width: (chart.width - chart.spacing * 6) / 7
                        height: chart.barArea + 18
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: dayLabel.top
                            anchors.bottomMargin: 4
                            width: Math.min(parent.width, 26)
                            // Dia sem uso ainda mostra um traço.
                            height: Math.max(3, chart.barArea * modelData.tokens / chart.maxTokens)
                            radius: 4
                            color: parent.today ? tab.claude : Qt.alpha(tab.claude, 0.55)
                            Behavior on height { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                            MouseArea { id: barArea; anchors.fill: parent; hoverEnabled: true }
                            IconTip { text: qsTr("%1 tokens").arg(tab.abbrev(modelData.tokens)); hovered: barArea.containsMouse; tokens: tab.tokens }
                        }
                        Text {
                            id: dayLabel
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: parent.today ? qsTr("hoje") : tab.dayNames[new Date(modelData.day).getDay()]
                            color: parent.today ? tab.text.primary : tab.text.secondary
                            font.pixelSize: 10
                            font.weight: parent.today ? Font.DemiBold : Font.Normal
                        }
                    }
                }
            }
        }
        }
    }
}
