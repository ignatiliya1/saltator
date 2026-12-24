// roundy style: the screen's inner corners are round, right under the bar too (settings screen_corners).
// four small windows per screen instead of one big one: nothing to draw or blend in between
import QtQuick
import Quickshell
import Quickshell.Wayland

Variants {
    model: Theme.screenCorners ? Quickshell.screens : []
    Scope {
        id: sc
        required property var modelData
        // a bar along a whole edge moves the corners in
        readonly property bool band: Theme.barBand && !Theme.floating && Theme.settings.bar_width === "full"
            && ["all", modelData.name].includes(Theme.settings.bar_output ?? "all")
        Variants {
            model: ["tl", "tr", "bl", "br"]
            PanelWindow {
                id: cw
                required property string modelData
                readonly property bool up: modelData[0] === "t"
                readonly property bool lead: modelData[1] === "l"
                function room(edge) { return sc.band && Theme.barPos === edge ? Theme.barThick : 0; }
                screen: sc.modelData
                anchors.top: up
                anchors.bottom: !up
                anchors.left: lead
                anchors.right: !lead
                margins.top: room("top")
                margins.bottom: room("bottom")
                margins.left: room("left")
                margins.right: room("right")
                implicitWidth: 16; implicitHeight: 16
                exclusiveZone: -1
                color: "transparent"
                mask: Region {}
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "saltator-corner"
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                Canvas {
                    anchors.fill: parent
                    property color ink: Theme.c.bg
                    onInkChanged: requestPaint()
                    onPaint: {
                        const g = getContext("2d"), x = cw.lead ? 0 : 16, y = cw.up ? 0 : 16;
                        g.reset();
                        g.fillStyle = String(ink);
                        g.fillRect(0, 0, 16, 16);
                        g.globalCompositeOperation = "destination-out";
                        g.beginPath(); g.arc(16 - x, 16 - y, 16, 0, 2 * Math.PI); g.fill();
                    }
                }
            }
        }
    }
}
