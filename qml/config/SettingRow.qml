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
        font.pixelSize: 13
    }
    // Na pesquisa, de qual seção a opção é.
    Text {
        visible: settingRow.tab.filtering
        anchors.left: rowLabel.right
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
    }
}
