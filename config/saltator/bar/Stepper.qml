// - value +
// (its own file: new inline components in SettingsApp.qml break quickshell's live reload)
import QtQuick

Row {
    id: stepper
    property real value: 0
    property real by: 1
    property real from: 0
    property real to: 100
    property string unit: ""
    signal chosen(real v)
    spacing: 2
    Block { text: "-"; onClicked: stepper.chosen(Math.max(stepper.from, Math.round((stepper.value - stepper.by) * 100) / 100)) }
    GradText { anchors.verticalCenter: parent.verticalCenter; width: 44; horizontalAlignment: Text.AlignHCenter; raw: Math.round(stepper.value * 100) / 100 + stepper.unit
        font.family: Theme.font; font.pixelSize: 13; color: Theme.c.fg }
    Block { text: "+"; onClicked: stepper.chosen(Math.min(stepper.to, Math.round((stepper.value + stepper.by) * 100) / 100)) }
}
