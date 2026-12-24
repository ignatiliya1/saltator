// every workspace of every monitor with live pictures of its windows (Mod+Tab, `saltator overview`; Umbriel).
// click a window or a workspace to go there, drag a window onto another workspace, middle click closes it.
// keys: arrows / Tab move, Enter goes, Delete closes the window, 1-9 = that workspace of this monitor, Esc leaves.
// Mod held: every further Tab steps on, letting Mod go goes there
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: ov

    required property var modelData
    property var spaces: []     // `umbriel subscribe workspaces`
    property var wins: []       // `umbriel subscribe windows`
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "saltator-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    // ---- where everything goes: all monitors' workspaces, as big as fits
    readonly property var groups: Quickshell.screens.slice().sort((a, b) => a.x - b.x || a.y - b.y)
        .map(s => ({ scr: s, list: spaces.filter(w => w.output === s.name).sort((a, b) => a.index - b.index) })).filter(g => g.list.length)
    readonly property int gap: 18
    readonly property int head: 30      // monitor name
    readonly property int foot: 22      // workspace name under its tile
    readonly property var plan: {
        const W = width - 120, H = height - 110;
        if (W < 100 || H < 100) return { tiles: [], heads: [] };
        const cols = (g, th) => Math.max(1, Math.floor((W + gap) / (th * g.scr.width / g.scr.height + gap)));
        let th = 300;
        for (; th > 60; th -= 6)
            if (groups.reduce((a, g) => a + (groups.length > 1 ? head : 0) + Math.ceil(g.list.length / cols(g, th)) * (th + foot + gap), 0) <= H) break;
        const tiles = [], heads = [];
        let y = 0;
        for (const g of groups) {
            const k = th / g.scr.height, tw = g.scr.width * k, n = cols(g, th);
            if (groups.length > 1) { heads.push({ name: g.scr.name, y: y }); y += head; }
            g.list.forEach((ws, i) => {
                const row = Math.floor(i / n), inRow = Math.min(n, g.list.length - row * n);
                tiles.push({ id: ws.id, ws: ws, scr: g.scr, k: k, w: Math.round(tw), h: Math.round(th),
                    x: Math.round((width - inRow * tw - (inRow - 1) * gap) / 2 + (i % n) * (tw + gap)), y: Math.round(y + row * (th + foot + gap)) });
            });
            y += Math.ceil(g.list.length / n) * (th + foot + gap);
        }
        const top = Math.max(40, Math.round((height - 40 - y) / 2));
        for (const t of tiles) t.y += top;
        for (const h of heads) h.y += top;
        return { tiles: tiles, heads: heads };
    }
    readonly property var tileBy: { const m = {}; for (const t of plan.tiles) m[t.id] = t; return m; }
    // windows: { id, x, y, w, h } on this screen
    readonly property var pics: {
        const out = [];
        for (const w of wins) {
            const t = tileBy[w.workspace];
            if (!t || !(w.w > 0 && w.h > 0) || w.minimized) continue;
            out.push({ id: w.id, win: w, tile: t, x: t.x + (w.x - t.scr.x) * t.k, y: t.y + (w.y - t.scr.y) * t.k, w: w.w * t.k, h: w.h * t.k });
        }
        return out.sort((a, b) => a.win.floating - b.win.floating || a.win.fullscreen - b.win.fullscreen);
    }
    readonly property var picBy: { const m = {}; for (const p of pics) m[p.id] = p; return m; }

    // ---- pictures: like the dock's previews, in memory, gone when this closes
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") + "/saltator-overview"
    property var shots: ({})
    property bool shot: false
    function shoot() {
        if (shot || !pics.length) return;
        shot = true;
        grab.command = ["sh", "-c", 'd=$1; shift; mkdir -p -m 700 "$d" || exit 1; i=0; while [ $# -gt 1 ]; do '
            + '(timeout 2 grim -l 1 -s "$2" -T "$1" "$d/$1.png" 2>/dev/null && echo "$1") & shift 2; i=$((i+1)); [ $((i % 6)) = 0 ] && wait; done; wait', "sh", dir]
            .concat(pics.reduce((l, p) => l.concat([p.id, Math.min(1, p.tile.k * 1.25).toFixed(3)]), []));
        grab.running = true;
    }
    Process { id: grab; stdout: SplitParser { onRead: id => ov.shots = Object.assign({}, ov.shots, { [id]: true }) } }
    onPicsChanged: Qt.callLater(ov.shoot)
    Component.onDestruction: Quickshell.execDetached(["rm", "-rf", "--", dir])

    // ---- selection: a window, or an empty workspace
    readonly property var stops: {
        const out = [];
        for (const t of plan.tiles) {
            const mine = pics.filter(p => p.tile.id === t.id);
            if (mine.length) for (const p of mine) out.push({ id: p.id, x: p.x + p.w / 2, y: p.y + p.h / 2, pic: p, tile: t });
            else out.push({ id: t.id, x: t.x + t.w / 2, y: t.y + t.h / 2, pic: null, tile: t });
        }
        return out;
    }
    property string sel: ""
    readonly property var cur: stops.find(s => s.id === sel) ?? null
    function pickFirst() {
        if (cur || !stops.length) return;
        const f = spaces.find(w => w.focused);
        sel = (stops.find(s => s.id === f?.focused_window) ?? stops.find(s => s.tile.id === f?.id) ?? stops[0]).id;
    }
    onStopsChanged: Qt.callLater(ov.pickFirst)
    function step(d) {
        if (!stops.length) return;
        // Tab goes through the windows, empty workspaces only if there is nothing else
        const list = stops.some(s => s.pic) ? stops.filter(s => s.pic || s.id === sel) : stops;
        sel = list[(list.findIndex(s => s.id === sel) + d + list.length) % list.length].id;
    }
    function move(dx, dy) {
        if (!cur) return;
        let best = null, score = 1e9;
        for (const s of stops) {
            const along = (s.x - cur.x) * dx + (s.y - cur.y) * dy, off = Math.abs((s.x - cur.x) * dy) + Math.abs((s.y - cur.y) * dx);
            if (along > 4 && along + off * 2 < score) { best = s; score = along + off * 2; }
        }
        if (best) sel = best.id;
    }

    function close() { Theme.open = ""; }
    function goWin(id) { Quickshell.execDetached(["umbriel", "msg", "window-focus", id]); close(); }
    function goSpace(ws) { Quickshell.execDetached(["umbriel", "msg", "workspace-switch", "--index", String(ws.index), "--output", ws.output]); close(); }
    function go() { if (cur) cur.pic ? goWin(cur.pic.id) : goSpace(cur.tile.ws); }
    function shut(id) { Quickshell.execDetached(["umbriel", "msg", "window-close", id]); }
    // Umbriel only moves the focused window: focus it, move it, then put the focus back where it was
    function send(pic, ws) {
        if (!pic || !ws || pic.win.workspace === ws.id) return;
        const back = [], was = spaces.find(w => w.output === pic.win.output && w.active), foc = spaces.find(w => w.focused);
        for (const w of [was, foc]) if (w && w.focused_window && w.focused_window !== pic.id && !back.includes(w.focused_window)) back.push(w.focused_window);
        Quickshell.execDetached(["sh", "-c", 'umbriel msg window-focus "$1" && umbriel msg window-move-to-workspace-silent --index "$2" --output "$3"; shift 3; for w; do umbriel msg window-focus "$w"; done',
            "sh", pic.id, String(ws.index), ws.output].concat(back));
    }

    // Mod+Tab again (Theme.overviewStep): on to the next window; then letting Mod go picks it
    property bool stepped: false
    Connections { target: Theme; function onOverviewStepChanged() { ov.stepped = true; ov.step(1); } }

    Rectangle {
        id: back
        anchors.fill: parent
        color: Qt.alpha(Theme.c.outer, 0.9)
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: e => {
            e.accepted = true;
            if (e.key === Qt.Key_Escape) ov.close();
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) ov.go();
            else if (e.key === Qt.Key_Left) ov.move(-1, 0);
            else if (e.key === Qt.Key_Right) ov.move(1, 0);
            else if (e.key === Qt.Key_Up) ov.move(0, -1);
            else if (e.key === Qt.Key_Down) ov.move(0, 1);
            else if (e.key === Qt.Key_Backtab) ov.step(-1);
            else if (e.key === Qt.Key_Tab) ov.step(1);
            else if (e.key === Qt.Key_Delete) { if (ov.cur?.pic) ov.shut(ov.cur.pic.id); }
            else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) {
                const ws = ov.spaces.find(w => w.output === ov.modelData.name && w.index === e.key - Qt.Key_0);
                if (ws) ov.goSpace(ws);
            } else e.accepted = false;
        }
        Keys.onReleased: e => { if (ov.stepped && [Qt.Key_Meta, Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_Alt].includes(e.key)) ov.go(); }
        MouseArea { anchors.fill: parent; onClicked: ov.close() }

        Repeater {
            model: ov.plan.heads
            GradText {
                required property var modelData
                anchors.horizontalCenter: parent.horizontalCenter
                y: modelData.y + 4
                raw: modelData.name; tr: false
                font.family: Theme.font; font.pixelSize: 13; font.letterSpacing: 2; color: Theme.c.mid
            }
        }

        // ---- workspaces
        Repeater {
            model: ScriptModel { values: ov.plan.tiles.map(t => t.id) }
            Item {
                id: tile
                required property string modelData
                readonly property var t: ov.tileBy[modelData] ?? ({ ws: {}, x: 0, y: 0, w: 1, h: 1 })
                readonly property bool target: held.pic !== null && held.over === modelData && held.pic.win.workspace !== modelData
                readonly property bool here: ov.cur?.tile.id === modelData
                x: t.x; y: t.y; width: t.w; height: t.h
                Rectangle {
                    anchors.fill: parent
                    color: Theme.c.bg
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: "file://" + Theme.home + "/.local/state/saltator/wall.png?" + Theme.wallRev
                        sourceSize.width: 480
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        opacity: 0.45
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -2
                    color: "transparent"
                    border.width: 2
                    border.color: tile.target || tileArea.containsMouse || tile.here ? Theme.c.bright : tile.t.ws.active ? Theme.c.fg : Theme.c.mid
                }
                GradText {
                    y: parent.height + 6
                    anchors.horizontalCenter: parent.horizontalCenter
                    raw: String(tile.t.ws.name ?? ""); tr: false
                    font.family: Theme.font; font.pixelSize: 13; font.bold: !!tile.t.ws.active
                    color: tile.t.ws.active ? Theme.c.bright : Theme.c.dim
                }
                MouseArea {
                    id: tileArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ov.goSpace(tile.t.ws)
                }
            }
        }

        // ---- windows
        Repeater {
            model: ScriptModel { values: ov.pics.map(p => p.id) }
            Rectangle {
                id: pic
                required property string modelData
                readonly property var p: ov.picBy[modelData] ?? ({ win: {}, x: 0, y: 0, w: 1, h: 1, tile: null })
                readonly property bool sel: ov.sel === modelData
                readonly property bool dragged: held.pic?.id === modelData
                x: Math.round(p.x + (dragged ? held.dx : 0)); y: Math.round(p.y + (dragged ? held.dy : 0))
                width: Math.max(8, Math.round(p.w)); height: Math.max(8, Math.round(p.h))
                z: dragged ? 5 : 1
                opacity: dragged ? 0.8 : 1
                color: Theme.c.bg_alt
                Image {
                    anchors.fill: parent
                    source: ov.shots[pic.modelData] ? "file://" + ov.dir + "/" + pic.modelData + ".png" : ""
                    cache: false
                    asynchronous: true
                    smooth: true
                }
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: pic.sel ? 3 : 1
                    border.color: pic.sel ? Theme.c.bright : Theme.c.mid
                }
                // app / title along the bottom
                Rectangle {
                    visible: pic.sel || area.containsMouse
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 3 }
                    height: Math.min(22, parent.height - 6)
                    color: Theme.c.bg
                    GradText {
                        x: 6
                        width: parent.width - 12
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        raw: pic.p.win.title || pic.p.win.app_id || ""; tr: false
                        font.family: Theme.font; font.pixelSize: 13; color: Theme.c.bright
                    }
                }
                MouseArea {
                    id: area
                    property point from
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    cursorShape: pic.dragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    onPressed: e => { from = mapToItem(back, e.x, e.y); ov.sel = pic.modelData; }
                    onPositionChanged: e => {
                        if (!(pressedButtons & Qt.LeftButton)) return;
                        const q = mapToItem(back, e.x, e.y);
                        if (!pic.dragged && Math.hypot(q.x - from.x, q.y - from.y) < 8) return;
                        held.pic = pic.p;
                        held.dx = q.x - from.x; held.dy = q.y - from.y;
                        held.over = ov.plan.tiles.find(t => q.x >= t.x && q.x < t.x + t.w && q.y >= t.y && q.y < t.y + t.h)?.id ?? "";
                    }
                    onReleased: e => {
                        if (held.pic) {
                            ov.send(held.pic, ov.tileBy[held.over]?.ws);
                            held.pic = null;
                        } else if (e.button === Qt.MiddleButton) ov.shut(pic.modelData);
                        else ov.goWin(pic.modelData);
                    }
                    onCanceled: held.pic = null
                }
            }
        }
        QtObject {
            id: held
            property var pic: null
            property real dx: 0
            property real dy: 0
            property string over: ""
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            spacing: 18
            KeyHint { k: "←↑↓→"; label: Theme.tr("move") }
            KeyHint { k: "enter"; label: Theme.tr("go there") }
            KeyHint { k: "drag"; label: Theme.tr("to another workspace") }
            KeyHint { k: "del"; label: Theme.tr("close window") }
            KeyHint { k: "esc"; label: Theme.tr("leave") }
        }
    }
}
