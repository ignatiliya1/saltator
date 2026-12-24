// visualizer look "continuum": one soft shape, a smooth curve through the bars
import QtQuick

Canvas {
    id: wave
    property var ctx
    property string look
    property real availH: 0
    readonly property string title: ""
    readonly property bool clickable: false
    readonly property bool shown: true
    function clicked() {}
    function wheel(d) {}
    implicitHeight: availH > 0 ? availH : 130

    // few wide points: more of them bring the single bars back
    readonly property int n: Math.max(5, Math.min(24, Math.round(width / 26)))
    readonly property var vals: ctx.resample(ctx.bars, n)
    property var cur: []
    readonly property color low: Theme.c.fg
    readonly property color high: Theme.barGrad ? Theme.shade(Theme.c.fg, 1) : Theme.c.fg
    onLowChanged: requestPaint()
    onHighChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onValsChanged: { step(); rest.restart(); }
    // no new frames (music stopped): sink the rest of the way
    Timer { id: rest; interval: 60; onTriggered: if (wave.step()) restart() }
    function step() {
        const v = i => Math.max(0, Math.min(1, (vals[Math.max(0, Math.min(n - 1, i))] ?? 0) / 100));
        const old = cur.length === n ? cur : null, out = [];
        let moved = !old;
        for (let i = 0; i < n; i++) {
            // each point leans on its neighbours, rises fast and sinks slowly
            const to = (v(i - 1) + 2 * v(i) + v(i + 1)) / 4, was = old ? old[i] : 0;
            const now = Math.abs(to - was) < 0.002 ? to : was + (to - was) * (to > was ? 0.6 : 0.3);
            if (Math.abs(now - was) > 0.0005) moved = true;
            out.push(now);
        }
        cur = out;
        // silence costs nothing
        if (moved) requestPaint();
        return moved;
    }
    onPaint: {
        const g = getContext("2d"), w = width, h = height;
        g.reset();
        if (!cur.length || w < 2 || h < 2) return;
        // down to the floor at both ends
        const pts = [0].concat(cur, [0]).map((v, i, a) => [i * w / (a.length - 1), h - 2 - v * (h - 4)]);
        g.beginPath();
        g.moveTo(0, h);
        g.lineTo(pts[0][0], pts[0][1]);
        // the points only pull the curve, it runs through the middles between them: no corners, no steps
        for (let i = 1; i < pts.length - 1; i++) {
            const last = i === pts.length - 2, to = last ? pts[i + 1] : [(pts[i][0] + pts[i + 1][0]) / 2, (pts[i][1] + pts[i + 1][1]) / 2];
            g.quadraticCurveTo(pts[i][0], pts[i][1], to[0], to[1]);
        }
        g.lineTo(w, h);
        g.closePath();
        const fill = g.createLinearGradient(0, 0, 0, h);
        fill.addColorStop(0, String(high));
        fill.addColorStop(1, String(low));
        g.fillStyle = fill;
        g.fill();
    }
}
