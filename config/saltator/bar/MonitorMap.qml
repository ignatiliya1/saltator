// the monitors as boxes, to scale: drag one to where it stands, it snaps to the others' edges (settings > Monitors)
import QtQuick

Rectangle {
    id: map

    property var mons: []            // [{ name, label, x, y, lw, lh, enabled }] in desktop pixels
    property string selected: ""
    signal picked(string name)
    signal moved(string name, int x, int y)

    readonly property var on: mons.filter(m => m.enabled)
    readonly property real x0: on.length ? Math.min(...on.map(m => m.x)) : 0
    readonly property real y0: on.length ? Math.min(...on.map(m => m.y)) : 0
    readonly property real x1: on.length ? Math.max(...on.map(m => m.x + m.lw)) : 1
    readonly property real y1: on.length ? Math.max(...on.map(m => m.y + m.lh)) : 1
    // room around them to drag to; the size stays put during a drag
    readonly property real k: Math.min((width - 60) / (x1 - x0) * 0.72, (height - 40) / (y1 - y0) * 0.8, 0.16)
    readonly property real ox: (width - (x1 - x0) * k) / 2
    readonly property real oy: (height - (y1 - y0) * k) / 2

    height: 260
    color: Theme.c.bg_alt
    clip: true

    // closest spot next to another monitor: on one of its four sides, edges lined up when they nearly are
    function snap(name, x, y) {
        const me = mons.find(m => m.name === name), rest = on.filter(m => m.name !== name);
        if (!rest.length) return { x: 0, y: 0 };
        const hit = (ax, ay, o) => ax < o.x + o.lw && ax + me.lw > o.x && ay < o.y + o.lh && ay + me.lh > o.y;
        // along the shared edge: line up starts, ends or middles, keep at least a bit of it shared
        const slide = (v, size, from, len) => {
            const near = Math.max(60, Math.min(size, len) * 0.12);
            for (const t of [from, from + len - size, from + (len - size) / 2]) if (Math.abs(v - t) < near) return Math.round(t);
            const share = Math.min(size, len) * 0.2;
            return Math.round(Math.max(from - size + share, Math.min(from + len - share, v)));
        };
        let best = null;
        for (const o of rest) {
            for (const c of [{ x: o.x + o.lw, y: slide(y, me.lh, o.y, o.lh) }, { x: o.x - me.lw, y: slide(y, me.lh, o.y, o.lh) },
                             { x: slide(x, me.lw, o.x, o.lw), y: o.y + o.lh }, { x: slide(x, me.lw, o.x, o.lw), y: o.y - me.lh }]) {
                if (rest.some(r => hit(c.x, c.y, r))) continue;
                const d = Math.hypot(c.x - x, c.y - y);
                if (!best || d < best.d) best = { x: c.x, y: c.y, d: d };
            }
        }
        return best ?? { x: Math.round(x1), y: Math.round(y0) };
    }

    Repeater {
        model: map.mons.length
        Rectangle {
            id: box
            required property int index
            readonly property var m: map.mons[index] ?? ({ name: "", label: "", x: 0, y: 0, lw: 1, lh: 1, enabled: false })
            property bool dragging: false
            property real dx: 0
            property real dy: 0
            visible: m.enabled
            z: dragging ? 2 : 1
            x: map.ox + (m.x - map.x0) * map.k + (dragging ? dx : 0)
            y: map.oy + (m.y - map.y0) * map.k + (dragging ? dy : 0)
            width: m.lw * map.k - 2
            height: m.lh * map.k - 2
            readonly property bool sel: map.selected === m.name
            color: sel ? Theme.c.fg : Theme.c.bg
            border.width: 2
            border.color: sel || area.containsMouse ? Theme.c.bright : Theme.c.mid
            Column {
                anchors.centerIn: parent
                width: parent.width - 12
                spacing: 2
                GradText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    raw: box.m.name; tr: false
                    font.family: Theme.font; font.pixelSize: 13; font.bold: true
                    color: box.sel ? Theme.c.bg : Theme.c.fg
                }
                GradText {
                    width: parent.width
                    visible: box.height > 50
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    raw: box.m.lw + "×" + box.m.lh; tr: false
                    font.family: Theme.font; font.pixelSize: 13
                    color: box.sel ? Theme.c.bg : Theme.c.mid
                }
            }
            MouseArea {
                id: area
                property point from
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                cursorShape: box.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                onPressed: e => { from = mapToItem(map, e.x, e.y); map.picked(box.m.name); }
                onPositionChanged: e => {
                    if (!pressed || map.on.length < 2) return;
                    const p = mapToItem(map, e.x, e.y);
                    if (!box.dragging && Math.hypot(p.x - from.x, p.y - from.y) < 5) return;
                    box.dx = p.x - from.x; box.dy = p.y - from.y;
                    box.dragging = true;
                }
                onReleased: {
                    if (!box.dragging) return;
                    const s = map.snap(box.m.name, box.m.x + box.dx / map.k, box.m.y + box.dy / map.k);
                    const name = box.m.name;
                    box.dragging = false;
                    map.moved(name, s.x, s.y);
                }
                onCanceled: box.dragging = false
            }
        }
    }
}
