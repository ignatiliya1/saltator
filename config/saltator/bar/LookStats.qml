// system looks: numbers (tiles), graph (cpu and ram over the last minutes), line
import QtQuick

Item {
    id: root
    property var ctx
    property string look
    property real availH: 0
    readonly property string title: look === "graph" ? "SYSTEM" : ""
    readonly property bool clickable: false
    readonly property bool shown: true
    function clicked() {}
    function wheel(d) {}
    readonly property real ram: SysInfo.ramTotal ? SysInfo.ramUsed / SysInfo.ramTotal : 0
    readonly property var stats: [["CPU", SysInfo.cpu + "%", SysInfo.cpu / 100], ["RAM", SysInfo.ramUsed.toFixed(1) + "G", ram]]
        .concat(SysInfo.temp > 0 ? [["TMP", SysInfo.temp + "°", SysInfo.temp / 100]] : [])
        .concat([["DSK", SysInfo.disk + "%", SysInfo.disk / 100]])
        .concat(SysInfo.battery >= 0 ? [["BAT", SysInfo.battery + "%", SysInfo.battery / 100]] : [])
    implicitHeight: load.item ? load.item.implicitHeight : 0

    // the graph's past: one sample every 2 s, as often as SysInfo reads
    property var cpuPast: []
    property var ramPast: []
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: root.look === "graph"
        onTriggered: {
            root.cpuPast = root.cpuPast.concat([SysInfo.cpu / 100]).slice(-60);
            root.ramPast = root.ramPast.concat([root.ram]).slice(-60);
        }
    }

    Loader { id: load; width: parent.width; sourceComponent: ({ numbers: cNumbers, graph: cGraph, line: cLine })[root.look] ?? cNumbers }
    Component {
        id: cNumbers
        Grid {
            id: tiles
            columns: 2
            spacing: 6
            readonly property int rows2: Math.ceil(root.stats.length / 2)
            Repeater {
                // the count only: the tiles stay while their numbers change
                model: root.stats.length
                Rectangle {
                    id: tile
                    required property int index
                    readonly property var s: root.stats[index] ?? ["", "", 0]
                    width: Math.floor((root.width - 6) / 2)
                    height: root.availH > 0 ? Math.max(48, (root.availH - 6 * (tiles.rows2 - 1)) / tiles.rows2) : 58
                    radius: Theme.roundS
                    color: Theme.c.bg_alt
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: Math.round(parent.width * Math.max(0, Math.min(1, tile.s[2])))
                        height: 4
                        color: tile.s[2] > 0.85 ? Theme.c.bright : Theme.c.fg
                    }
                    LookText { x: 8; y: 6; raw: tile.s[0]; color: Theme.c.mid }
                    LookText {
                        anchors.right: parent.right; anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        raw: tile.s[1]; tr: false; px: 26; font.bold: true; color: Theme.c.bright
                    }
                }
            }
        }
    }
    Component {
        id: cGraph
        Column {
            id: graphs
            spacing: 8
            Repeater {
                model: 2
                Item {
                    id: gr
                    required property int index
                    readonly property var past: index ? root.ramPast : root.cpuPast
                    readonly property int n: Math.max(8, Math.min(60, Math.floor(root.width / 6)))
                    width: root.width
                    height: root.availH > 0 ? Math.max(30, (root.availH - 8) / 2) : 56
                    LookText { raw: gr.index ? "RAM" : "CPU"; color: Theme.c.mid }
                    LookText { anchors.right: parent.right; raw: root.stats[gr.index][1]; tr: false; color: Theme.c.bright }
                    Row {
                        anchors.bottom: parent.bottom
                        Repeater {
                            model: gr.n
                            Rectangle {
                                required property int index
                                readonly property int at: gr.past.length - gr.n + index
                                anchors.bottom: parent.bottom
                                width: Math.floor((index + 1) * (root.width + 1) / gr.n) - Math.floor(index * (root.width + 1) / gr.n) - 1
                                height: at < 0 ? 1 : Math.max(2, Math.round((gr.past[at] ?? 0) * (gr.height - 18) / 3) * 3)
                                color: at < 0 ? Theme.c.dim : Theme.shade(Theme.c.fg, index / gr.n)
                            }
                        }
                        spacing: 1
                    }
                }
            }
        }
    }
    Component {
        id: cLine
        Row {
            spacing: Math.max(8, (root.width - cells.reduce((a, b) => a + b, 0)) / Math.max(1, root.stats.length - 1))
            readonly property var cells: { root.width; const out = []; for (let i = 0; i < lineRep.count; i++) out.push(lineRep.itemAt(i)?.width ?? 0); return out; }
            Repeater {
                id: lineRep
                model: root.stats.length
                Row {
                    id: one
                    required property int index
                    spacing: 5
                    LookText { raw: root.stats[one.index]?.[0] ?? ""; color: Theme.c.dim }
                    LookText { raw: root.stats[one.index]?.[1] ?? ""; tr: false; font.bold: true; color: Theme.c.bright }
                }
            }
        }
    }
}
