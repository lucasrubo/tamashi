import QtQuick
import Tamashi

// Texto explicativo no fim de uma seção (some na pesquisa).
Text {
    readonly property var tab: parent ? parent.tab : null
    required property string section
    visible: !tab.filtering && tab.section === section && !tab.feedbackOpen
    width: tab.listWidth
    wrapMode: Text.WordWrap
    color: tab.text.secondary
    font.pixelSize: 11
    lineHeight: 1.2
    bottomPadding: 6
}
