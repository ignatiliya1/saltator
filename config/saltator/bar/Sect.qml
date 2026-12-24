// one tab of a settings page (SettingsApp.qml > Page): shown when its tab is picked, or while searching if a row matches
import QtQuick

Column {
    property var host                       // the settings window
    property string title
    property bool off: false                // nothing to set here (no touchpad ...): no tab either
    readonly property bool isSect: true
    property bool last: false               // its tab goes after the others
    readonly property bool matched: {
        if (!host?.query || off) return false;
        for (const c of children) if (c.matched === true) return true;
        return false;
    }
    visible: host?.query ? matched : !off && parent?.tab === title
    width: parent ? parent.width : 0
    spacing: 2
}
