import QtQuick
import Tamashi

// Explicação de uma opção: não ocupa linha, vira o "?" ao lado do rótulo da
// opção em target (SettingRow), com o texto no hover. Recado de agora (o
// resultado de um botão, um aviso que pede ação) fica escrito no lugar: pinned.
Item {
    id: note
    readonly property var tab: parent ? parent.tab : null
    required property string section
    property string text: ""
    // A opção que ganha o "?".
    property Item target: null
    // Escrito na lista, em vez de ir para o "?".
    property bool pinned: false
    property color color: tab ? tab.text.secondary : "gray"
    // Vale agora: na seção aberta, fora da pesquisa e com texto. Quem passa
    // um visible próprio (só em tal caso) restringe mais.
    readonly property bool active: shownWhen && tab !== null && !tab.filtering && tab.section === section
                                   && !tab.feedbackOpen && text !== ""
    property bool shownWhen: true
    visible: pinned && active
    width: tab.listWidth
    height: visible ? written.height : 0

    Text {
        id: written
        width: parent.width
        text: note.text
        wrapMode: Text.WordWrap
        color: note.color
        font.pixelSize: 11
        lineHeight: 1.2
        bottomPadding: 6
    }
    Component.onCompleted: if (target) target.notes = target.notes.concat([note])
}
