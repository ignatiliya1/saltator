// on / off
import QtQuick

Rectangle {
    id: sw
    property bool on: false
    signal clicked()
    implicitWidth: 44
    implicitHeight: 22
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    radius: Math.min(height / 2, Theme.round)
    color: on ? Theme.c.fg : Theme.c.bg
    border.width: on ? 0 : 1
    border.color: swArea.containsMouse ? Theme.c.fg : Theme.c.dim
    Rectangle {
        y: 4
        x: sw.on ? sw.width - width - 4 : 4
        width: 14; height: 14
        radius: Math.min(7, Theme.round)
        color: sw.on ? Theme.c.bg : swArea.containsMouse ? Theme.c.fg : Theme.c.dim
        Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    }
    MouseArea { id: swArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sw.clicked() }
}
