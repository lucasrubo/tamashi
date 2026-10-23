import QtQuick
import Tamashi
import "../island"

// "AGORA" na aba Claude: uma linha por sessão (glifo, projeto, atividade, contexto, tempo)
// e, embaixo, as tarefas em segundo plano. Clicar abre o chat (ClaudeSessions.openChat).
Item {
    id: list

    required property var tokens
    required property real panelWidth
    // clicou numa linha: a aba fecha a ilha (o foco vai pra janela da sessão)
    signal chatOpened()

    readonly property var text: tokens.text
    readonly property color claude: "#d97757"
    readonly property var cfg: Config.shell.claude || {}
    readonly property var widgetCfg: cfg.widget || {}
    readonly property bool showSessions: widgetCfg.sessions !== false
    readonly property bool showContext: widgetCfg.context !== false
    readonly property bool showTime: widgetCfg.time !== false
    readonly property bool showBackground: widgetCfg.background !== false
    readonly property string glyphKind: cfg.glyph === "tama" ? "tama" : "asterisk"
    readonly property color tint: cfg.color === "theme" ? text.accent : claude

    // Sessões à vista (não escondidas) e por id; o modelo da lista só guarda ids e é
    // sincronizado no lugar: linha que já existe não é refeita (sem piscar nem reanimar).
    readonly property var rows: ClaudeSessions.sessions.filter(s => !s.hidden)
    readonly property var byId: {
        const m = {}
        for (const s of rows)
            m[s.id] = s
        return m
    }
    readonly property bool shown: showSessions && rows.length > 0

    ListModel { id: rowModel }
    function syncRows() {
        const ids = rows.map(s => s.id)
        for (let i = rowModel.count - 1; i >= 0; --i)
            if (ids.indexOf(rowModel.get(i).sid) < 0)
                rowModel.remove(i)
        for (let i = 0; i < ids.length; ++i) {
            if (i < rowModel.count && rowModel.get(i).sid === ids[i])
                continue
            let from = -1
            for (let j = i + 1; j < rowModel.count; ++j)
                if (rowModel.get(j).sid === ids[i]) { from = j; break }
            if (from >= 0)
                rowModel.move(from, i, 1)
            else
                rowModel.insert(i, { sid: ids[i] })
        }
    }
    onRowsChanged: syncRows()
    Component.onCompleted: syncRows()

    visible: shown
    width: panelWidth
    implicitWidth: panelWidth
    height: shown ? body.height : 0

    // Os tempos andam a cada segundo, só com a aba à vista.
    property real now: Date.now()
    Timer {
        interval: 1000
        repeat: true
        running: list.shown && list.visible
        onTriggered: list.now = Date.now()
        onRunningChanged: if (running) list.now = Date.now()
    }

    function clock(ms) {
        const s = Math.max(0, Math.floor(ms / 1000))
        return Math.floor(s / 60) + ":" + (s % 60 < 10 ? "0" : "") + (s % 60)
    }
    function ago(ms) {
        const m = Math.floor(Math.max(0, ms) / 60000)
        if (m < 1) return qsTr("agora")
        if (m < 60) return qsTr("há %1 min").arg(m)
        if (m < 1440) return qsTr("há %1 h").arg(Math.floor(m / 60))
        return qsTr("há %1 d").arg(Math.floor(m / 1440))
    }
    function timeText(s) {
        if (s.status === "done") return s.doneAt ? ago(now - s.doneAt) : ""
        if (s.status === "working" || s.status === "waiting") return s.turnStartedAt ? clock(now - s.turnStartedAt) : ""
        return ""
    }

    Column {
        id: body
        width: parent.width
        spacing: 6
        Text {
            text: qsTr("AGORA")
            color: list.text.secondary
            font.pixelSize: 10
            font.letterSpacing: 0.8
        }
        Repeater {
            model: rowModel
            delegate: Rectangle {
                id: row
                required property string sid
                required property int index
                readonly property var s: list.byId[sid] || ({ id: sid, project: "", status: "idle", background: [] })
                readonly property bool live: s.status === "working" || s.status === "waiting"
                readonly property var tasks: list.showBackground ? (s.background || []) : []
                width: body.width
                height: 14 + 20 + (tasks.length > 0 ? tasks.length * 16 + 4 : 0)
                radius: 14
                color: rowArea.containsMouse ? Qt.alpha(list.text.primary, 0.08) : Qt.alpha(list.text.primary, 0.04)
                border.width: 1
                border.color: Qt.alpha(list.text.primary, 0.07)

                // Entra com o stagger da ilha.
                opacity: 0
                Component.onCompleted: appear.start()
                SequentialAnimation {
                    id: appear
                    PauseAnimation { duration: row.index * (list.tokens.anim.contentStaggerMs || 40) }
                    NumberAnimation { target: row; property: "opacity"; to: 1; duration: list.tokens.anim.contentFadeMs || 180; easing.type: Easing.OutCubic }
                }

                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    // Como o openChat do card: o foco fica com a janela da sessão, a ilha fecha,
                    // e o openChat roda fora do handler (laço aninhado).
                    onClicked: {
                        const sid = row.s.id
                        Shell.handOffForeground()
                        list.chatOpened()
                        Qt.callLater(() => ClaudeSessions.openChat(sid))
                    }
                }

                Item {
                    id: head
                    x: 12
                    y: 7
                    width: parent.width - 24
                    height: 20
                    ClaudeGlyph {
                        id: glyph
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        size: 14
                        status: row.s.status
                        tint: list.tint
                        glyph: list.glyphKind
                        active: list.visible
                    }
                    Text {
                        id: timeLabel
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        visible: list.showTime
                        text: list.timeText(row.s)
                        color: row.live ? list.tint : list.text.secondary
                        font.pixelSize: 11
                        font.features: { "tnum": 1 }
                    }
                    Rectangle {
                        id: chip
                        anchors.right: timeLabel.visible ? timeLabel.left : parent.right
                        anchors.rightMargin: timeLabel.visible ? 8 : 0
                        anchors.verticalCenter: parent.verticalCenter
                        visible: list.showContext && row.s.contextRatio > 0
                        width: chipText.implicitWidth + 12
                        height: 17
                        radius: 8.5
                        color: Qt.alpha(list.text.primary, 0.08)
                        Text {
                            id: chipText
                            anchors.centerIn: parent
                            text: Math.round(row.s.contextRatio * 100) + "%"
                            color: list.text.secondary
                            font.pixelSize: 10
                            font.features: { "tnum": 1 }
                        }
                    }
                    Text {
                        id: projectText
                        anchors.left: glyph.right
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        // o nome da sessão (app ou /rename) separa as do mesmo projeto
                        width: Math.min(implicitWidth, parent.width * (row.s.title ? 0.55 : 0.4))
                        elide: Text.ElideRight
                        text: row.s.title || row.s.project
                        color: list.text.primary
                        font.pixelSize: 13
                        font.weight: Font.Bold
                    }
                    Text {
                        anchors.left: projectText.right
                        anchors.leftMargin: 8
                        anchors.right: chip.visible ? chip.left : (timeLabel.visible ? timeLabel.left : parent.right)
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: row.s.activity || ""
                        color: row.s.status === "waiting" ? list.tint : list.text.secondary
                        font.pixelSize: 12
                    }
                }

                // Tarefas em segundo plano, menores.
                Column {
                    x: 34
                    y: 31
                    width: parent.width - 46
                    spacing: 0
                    visible: row.tasks.length > 0
                    Repeater {
                        // Só a contagem: as linhas ficam, os dados mudam no lugar.
                        model: row.tasks.length
                        delegate: Item {
                            required property int index
                            readonly property var modelData: row.tasks[index] || ({ label: "", startedAt: 0 })
                            width: parent.width
                            height: 16
                            // Agente: losango, como no app do Claude; comando em segundo plano: ⟳.
                            Item {
                                id: bgIcon
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 11
                                height: 11
                                Rectangle {
                                    anchors.centerIn: parent
                                    visible: !!modelData.agent
                                    width: 7
                                    height: 7
                                    radius: 1.5
                                    rotation: 45
                                    color: "transparent"
                                    border.width: 1.3
                                    border.color: list.text.secondary
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: !modelData.agent
                                    text: "⟳"
                                    color: list.text.secondary
                                    font.pixelSize: 11
                                }
                            }
                            Text {
                                id: bgPct
                                anchors.left: bgIcon.right
                                anchors.leftMargin: 5
                                anchors.verticalCenter: parent.verticalCenter
                                visible: list.showContext && modelData.contextRatio > 0
                                width: visible ? implicitWidth : 0
                                text: Math.round(modelData.contextRatio * 100) + "%"
                                color: list.text.secondary
                                font.pixelSize: 10
                                font.features: { "tnum": 1 }
                            }
                            Text {
                                anchors.left: bgPct.right
                                anchors.leftMargin: bgPct.visible ? 6 : 0
                                anchors.right: bgTime.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: modelData.label
                                color: list.text.secondary
                                font.pixelSize: 11
                            }
                            Text {
                                id: bgTime
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                visible: list.showTime
                                text: list.now - modelData.startedAt < 60000 ? qsTr("agora")
                                    : qsTr("%1 min").arg(Math.floor((list.now - modelData.startedAt) / 60000))
                                color: list.text.secondary
                                font.pixelSize: 11
                                font.features: { "tnum": 1 }
                            }
                        }
                    }
                }
            }
        }
    }
}
