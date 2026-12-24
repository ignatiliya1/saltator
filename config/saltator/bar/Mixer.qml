// volume of every app that is playing (control panel > SOUND); an app with several streams is one row
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Column {
    id: mixer

    readonly property var all: visible ? Pipewire.nodes.values.filter(n => n.isStream) : []
    PwObjectTracker { objects: mixer.all }
    readonly property var streams: all.filter(n => n.audio && (n.properties ?? {})["media.class"] === "Stream/Output/Audio")
    function appOf(n) {
        const p = n.properties ?? {};
        const e = DesktopEntries.heuristicLookup(p["application.id"] || p["application.process.binary"] || p["application.name"] || "");
        return e?.name || p["application.name"] || p["application.process.binary"] || n.description || n.name || "?";
    }
    readonly property var apps: {
        const m = {};
        for (const n of streams) { const a = appOf(n); m[a] = (m[a] ?? []).concat([n]); }
        return m;
    }
    readonly property var names: Object.keys(apps).sort((a, b) => a.localeCompare(b)).slice(0, 8)

    spacing: 8

    GradText { raw: "APPS"; font.family: Theme.font; font.pixelSize: 13; font.letterSpacing: 2; color: Theme.c.mid }
    GradText { visible: !mixer.names.length; raw: "nothing is playing"; font.family: Theme.font; font.pixelSize: 13; color: Theme.c.dim }
    Repeater {
        model: ScriptModel { values: mixer.names }
        Row {
            id: line
            required property string modelData
            readonly property var nodes: mixer.apps[modelData] ?? []
            readonly property var audio: nodes[0]?.audio ?? null
            readonly property bool muted: nodes.length > 0 && nodes.every(n => n.audio?.muted)
            function each(fn) { for (const n of nodes) if (n.audio) fn(n.audio); }
            width: mixer.width
            spacing: 10
            Block {
                width: 112
                text: line.modelData
                on: !line.muted
                onClicked: { const m = !line.muted; line.each(a => a.muted = m); }
            }
            Meter {
                width: parent.width - 112 - 48 - 20
                anchors.verticalCenter: parent.verticalCenter
                value: Math.min(1, line.audio?.volume ?? 0)
                muted: line.muted
                onMoved: v => line.each(a => { a.muted = false; a.volume = v; })
            }
            GradText {
                width: 48
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignRight
                raw: Math.round((line.audio?.volume ?? 0) * 100) + "%"
                font.family: Theme.font; font.pixelSize: 13; color: Theme.c.fg
            }
        }
    }
}
