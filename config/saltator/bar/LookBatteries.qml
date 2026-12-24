// battery look: tiles, filled up to the charge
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
    implicitHeight: Math.max(tiles.implicitHeight, none.visible ? none.implicitHeight : 0)
    LookText { id: none; visible: !Batteries.devices.length; width: parent.width; wrapMode: Text.WordWrap; raw: "nothing with a battery right now"; color: Theme.c.dim }
    Flow {
        id: tiles
        width: parent.width
        spacing: 6
        Repeater {
            model: Batteries.devices
            Rectangle {
                id: bt
                required property var modelData
                readonly property bool low: modelData.pct <= 15 && !modelData.charging
                readonly property int cols: Math.max(1, Math.min(Batteries.devices.length, Math.floor((root.width + 6) / 96)))
                width: Math.floor((root.width - 6 * (cols - 1)) / cols)
                height: 64
                color: Theme.c.bg_alt
                border.width: low ? 2 : 0
                border.color: Theme.c.bright
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: Math.round(parent.height * bt.modelData.pct / 100 / 4) * 4
                    color: Theme.between(Theme.c.bg_alt, Theme.c.fg, 0.3)
                }
                LookText { x: 8; y: 8; raw: bt.modelData.pct + "%" + (bt.modelData.charging ? "+" : ""); tr: false; px: 26; font.bold: true; color: Theme.c.bright }
                LookText { x: 8; y: 42; width: parent.width - 12; elide: Text.ElideRight; raw: bt.modelData.kind; grad: false; color: Theme.c.text ?? Theme.c.bright }
            }
        }
    }
}
