// one value out of a few: the choices sit in one track, the picked one is filled
import QtQuick

Rectangle {
    id: seg
    property var options: []
    property var labels: options
    property var value
    signal chosen(var v)
    implicitWidth: segRow.width + 6
    implicitHeight: 28
    color: Theme.c.bg
    radius: Math.min(height / 2, Theme.roundS)
    Row {
        id: segRow
        x: 3; y: 3
        spacing: 2
        Repeater {
            model: seg.options.length
            Block {
                required property int index
                height: 22
                pad: 9
                text: String(seg.labels[index])
                on: seg.value === seg.options[index]
                onClicked: seg.chosen(seg.options[index])
            }
        }
    }
}
