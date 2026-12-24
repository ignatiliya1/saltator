// the room an always-visible dock keeps free of windows. a window of its own on a lower layer: the bar is placed
// first and keeps its full width (with the zone on the dock itself, a side dock pushed the bar off the screen)
import QtQuick
import Quickshell
import Quickshell.Wayland

Variants {
    model: Theme.settings.dock !== "always" ? []
        : Quickshell.screens.filter(s => Theme.dockOn(s.name) && !(Theme.dockPos === Theme.barPos && Theme.barOn(s.name)))   // by the bar: in the bar's zone
    PanelWindow {
        required property var modelData
        readonly property string pos: Theme.dockPos
        readonly property bool side: pos === "left" || pos === "right"
        screen: modelData
        anchors.top: side || pos === "top"
        anchors.bottom: side || pos === "bottom"
        anchors.left: !side || pos === "left"
        anchors.right: !side || pos === "right"
        implicitWidth: 1; implicitHeight: 1
        exclusiveZone: Theme.dockRoom
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "saltator-dock-room"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    }
}
