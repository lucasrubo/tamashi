import QtQuick
import Tamashi

// − valor +, entre from e to.
Row {
    id: stepper
    required property int value
    property int step: 2
    property int from: 0
    property int to: 24
    property string unit: " px"
    // Texto no lugar do zero (ex.: "Auto").
    property string zeroText: ""
    signal changed(int value)
    spacing: 8
    StepButton { glyph: "−"; onPressed: stepper.changed(Math.max(stepper.from, stepper.value - stepper.step)) }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        width: 44
        horizontalAlignment: Text.AlignHCenter
        text: stepper.value === 0 && stepper.zeroText !== "" ? stepper.zeroText : stepper.value + stepper.unit
        color: Config.tokens.text.primary
        font.pixelSize: 13
    }
    StepButton { glyph: "+"; onPressed: stepper.changed(Math.min(stepper.to, stepper.value + stepper.step)) }
}
