import QtQuick
import Tamashi

// Uma opção da Config: rótulo à esquerda, controle à direita (ou embaixo,
// com a ilha estreita). Fica dentro de uma ConfigSection.
Item {
    id: settingRow
    readonly property var tab: parent ? parent.tab : null
    required property string label
    // Seção da aba onde a opção aparece.
    required property string section
    // Outras palavras que acham a opção na pesquisa.
    property string keywords: ""
    // Opção que só faz sentido às vezes (ex.: depende de outra).
    property bool available: true
    // Opção que existe, mas outra config manda nela agora (ex.: as docks
    // ligadas): fica apagada, sem clique, com o motivo num "?" ao lado do rótulo.
    // Regra: depende de outra opção da mesma seção -> available (some);
    // depende de algo de outra seção -> disabledReason (avisa o porquê).
    property string disabledReason: ""
    readonly property bool locked: disabledReason !== ""
    // Explicações desta opção (SettingNote com target nela): o mesmo "?".
    property var notes: []
    readonly property string infoText: notes.filter(n => n && n.active && !n.pinned).map(n => n.text).join("\n\n")
    readonly property string tipText: [disabledReason, infoText].filter(t => t !== "").join("\n\n")
    // Continua à mostra com o feedback aberto (o próprio Enviar feedback).
    property bool withFeedback: false
    readonly property bool searchHit: available && tab.filtering
                                      && tab.matches(label + " " + tab.sectionTitle(section) + " " + section + " " + keywords)
    // Com o feedback aberto, o Sobre mostra só ele: a lista inteira mais
    // o texto passava da altura da ilha e o botão Enviar era cortado.
    visible: tab.filtering ? searchHit
           : available && section === tab.section && !(tab.feedbackOpen && !withFeedback)
    default property alias control: holder.data
    width: tab.listWidth
    // Sem rótulo (as abas das docks): o controle ocupa a linha toda.
    readonly property real labelSpace: label === "" ? 0 : 22
    height: tab.compact ? labelSpace + holder.height + 10 : Math.max(tab.rowHeight, holder.height + 10)
    // Controle mais alto que a linha (lista, combobox aberto): rótulo e
    // controle alinhados em cima, para o rótulo não descer junto.
    readonly property bool tall: holder.height + 10 > tab.rowHeight
    Text {
        id: rowLabel
        y: settingRow.tab.compact ? 0 : settingRow.tall ? (settingRow.tab.rowHeight - height) / 2 : (parent.height - height) / 2
        text: settingRow.label
        color: settingRow.tab.text.primary
        opacity: settingRow.locked ? 0.45 : 1
        font.pixelSize: 13
    }
    // Apagada (o porquê) ou com explicação: um "?" ao lado do rótulo.
    InfoDot {
        id: reasonDot
        visible: settingRow.tipText !== "" && settingRow.label !== ""
        anchors.left: rowLabel.right
        anchors.leftMargin: 6
        anchors.verticalCenter: rowLabel.verticalCenter
        tip: settingRow.tipText
        tokens: settingRow.tab.tokens
    }
    // Na pesquisa, de qual seção a opção é.
    Text {
        visible: settingRow.tab.filtering
        anchors.left: reasonDot.visible ? reasonDot.right : rowLabel.right
        anchors.leftMargin: 8
        anchors.baseline: rowLabel.baseline
        text: settingRow.tab.sectionTitle(settingRow.section)
        color: settingRow.tab.text.secondary
        font.pixelSize: 11
    }
    Item {
        id: holder
        x: settingRow.tab.compact ? 0 : parent.width - width
        y: settingRow.tab.compact ? settingRow.labelSpace : settingRow.tall ? (settingRow.tab.rowHeight - 28) / 2 : (parent.height - height) / 2
        width: childrenRect.width
        height: childrenRect.height
        enabled: !settingRow.locked
        opacity: settingRow.locked ? 0.4 : 1
    }
}
