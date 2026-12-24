// segmented block slider, value 0..1; click/drag/scroll to change
import QtQuick

Item {
    id: meter

    property real value: 0
    property int cells: 20
    property bool muted: false
    signal moved(real value)

    implicitHeight: 16

    // roundy style: one smooth bar
    Rectangle {
        visible: Theme.roundy
        width: parent.width; height: Math.min(parent.height, 10)
        anchors.verticalCenter: parent.verticalCenter
        radius: height / 2
        color: Theme.c.bg_alt
        Rectangle {
            visible: meter.value > 0
            width: Math.max(height, parent.width * Math.min(1, meter.value)); height: parent.height
            radius: height / 2
            color: meter.muted ? Theme.c.dim : Theme.c.fg
        }
    }
    Row {
        visible: !Theme.roundy
        anchors.fill: parent
        spacing: 2
        Repeater {
            model: meter.cells
            Rectangle {
                required property int index
                width: (meter.width - (meter.cells - 1) * 2) / meter.cells
                height: meter.height
                radius: Math.min(width / 2, Theme.round / 5)
                // settings.bar_gradient: filled cells fade theme color -> white along the meter
                color: (index + 0.5) / meter.cells <= meter.value
                    ? (meter.muted ? Theme.c.dim : Theme.barGrad ? Theme.shade(Theme.c.fg, index / Math.max(1, meter.cells - 1)) : Theme.c.fg)
                    : Theme.c.bg_alt
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function set(x) { meter.moved(Math.max(0, Math.min(1, Math.ceil(x / width * meter.cells) / meter.cells))); }
        onPressed: m => set(m.x)
        onPositionChanged: m => { if (pressed) set(m.x); }
        onWheel: w => meter.moved(Math.max(0, Math.min(1, meter.value + (w.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
}
