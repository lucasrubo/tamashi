import QtQuick
import Tamashi

// Opções lado a lado (Config); a escolhida fica destacada.
Row {
    id: seg
    required property var options   // [{label, value}]
    required property var current
    signal picked(var value)
    spacing: 4
    Repeater {
        model: seg.options
        delegate: PillButton {
            required property var modelData
            label: modelData.label
            on: modelData.value === seg.current
            onClicked: seg.picked(modelData.value)
        }
    }
}
