// visualizer looks: mirror (bars grow from the middle both ways), dots (only the tops, a floating line)
import QtQuick

Item {
    id: root
    property var ctx
    property string look
    property real availH: 0
    readonly property string title: ""
    readonly property bool clickable: false
    readonly property bool shown: true
    function clicked() {}
    function wheel(d) {}
    implicitHeight: availH > 0 ? availH : 130
    readonly property int n: Math.max(3, Math.round(width / 12))
    readonly property var vals: ctx.resample(ctx.bars, n)
    Repeater {
        model: root.n
        Rectangle {
            required property int index
            readonly property real v: Math.max(0, Math.min(1, (root.vals[index] ?? 0) / 100))
            readonly property bool dots: root.look === "dots"
            x: Math.round(index * root.width / root.n)
            width: Math.max(2, Math.round(root.width / root.n) - 3)
            height: dots ? 6 : Math.max(2, Math.round(v * root.height / 12) * 12)
            y: dots ? Math.round((1 - v) * (root.height - 6) / 6) * 6 : Math.round((root.height - height) / 2)
            color: Theme.barGrad ? Theme.shade(Theme.c.fg, dots ? v : Math.abs(index / Math.max(1, root.n - 1) * 2 - 1)) : Theme.c.fg
        }
    }
}
