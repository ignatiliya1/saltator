// after "try it" in settings > Monitors: asks on every monitor whether to keep the new arrangement.
// no answer = syscfg.py's guard puts the old one back, also when nothing can be seen or this shell is gone
import QtQuick
import Quickshell
import Quickshell.Wayland

Variants {
    model: Theme.monLeft > 0 ? Quickshell.screens : []

    PanelWindow {
        id: win
        required property var modelData
        screen: modelData
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        implicitWidth: 420
        implicitHeight: 150
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "saltator-monitors"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            color: Theme.c.bg
            radius: Theme.round
            border.width: 2
            border.color: Theme.c.fg
            focus: true
            Keys.onReturnPressed: Theme.monAnswer("keep")
            Keys.onEnterPressed: Theme.monAnswer("keep")
            Keys.onEscapePressed: Theme.monAnswer("revert")
            Column {
                anchors.centerIn: parent
                spacing: 12
                GradText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    raw: "Keep these monitor settings?"
                    font.family: Theme.font; font.pixelSize: 13; font.bold: true; color: Theme.c.bright
                }
                GradText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    raw: Theme.tr("going back in") + " " + Theme.monLeft; tr: false
                    font.family: Theme.font; font.pixelSize: 13; color: Theme.c.dim
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8
                    Block { text: "keep  (enter)"; on: true; pad: 14; onClicked: Theme.monAnswer("keep") }
                    Block { text: "go back  (esc)"; pad: 14; onClicked: Theme.monAnswer("revert") }
                }
            }
        }
    }
}
