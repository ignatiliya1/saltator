// every workspace of this monitor with pictures of its windows, the way Umbriel's own overview looks (Mod+Tab,
// `saltator overview`). Only on Hyprland and sway: Umbriel and niri have one.
// click a window or a workspace to go there, drag a window onto another workspace, middle click or the red corner closes it.
// keys: the number on a window goes to it; arrows / Tab move, Enter goes, Delete closes the window, Esc or Mod+Tab leaves
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: ov

    required property var modelData
    property var spaces: []         // saltator-hypr / saltator-wm workspaces
    property var wins: null         // ... windows; null until the first answer
    property string helper: ""      // which of the two
    readonly property bool mine: Theme.output === modelData.name    // this one has the keyboard
    screen: modelData
    anchors { top: true; bottom: true; left: true; right: true }
    // the bar stays in view (a fullscreen window covers it, then so does this)
    exclusionMode: spaces.some(s => s.active && s.output === modelData.name && (wins ?? []).some(w => w.workspace === s.id && w.fullscreen))
        ? ExclusionMode.Ignore : ExclusionMode.Normal
    color: "transparent"
    WlrLayershell.namespace: "saltator-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: mine ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // ---- a strip of workspaces at half size, the selected one in the middle
    readonly property real k: 0.5
    readonly property int tw: Math.round(modelData.width * k)
    readonly property int th: Math.round(modelData.height * k)
    readonly property int gap: Math.round(modelData.height * 0.05)
    // the workspaces of a monitor, and a free one after them (sway's numbers count across monitors)
    function spacesOf(name) {
        const list = spaces.filter(w => w.output === name).sort((a, b) => a.index - b.index), end = list[list.length - 1];
        const next = Theme.compositor === "sway" ? Math.max(0, ...spaces.map(w => w.index)) + 1 : (end?.index ?? 0) + 1;
        return end?.occupied && next <= 10 ? list.concat([{ id: "new", output: name, index: next, active: false }]) : list;
    }
    readonly property var list: spacesOf(modelData.name)
    // windows in reading order, over all monitors: their place here is the number they show
    readonly property var order: {
        const at = {};
        spaces.forEach(w => at[w.id] = w);
        const left = {};
        for (const s of Quickshell.screens) left[s.name] = s.x * 10000 + s.y;
        return (wins ?? []).filter(w => at[w.workspace] && w.w > 0 && w.h > 0)
            .sort((a, b) => left[a.output] - left[b.output] || at[a.workspace].index - at[b.workspace].index || a.x - b.x || a.y - b.y || (a.ref < b.ref ? -1 : 1));
    }
    readonly property var pics: order.map((w, i) => ({ id: w.id, win: w, n: i + 1, row: list.findIndex(s => s.id === w.workspace),
            x: (w.x - modelData.x) * k, y: (w.y - modelData.y) * k, w: w.w * k, h: w.h * k }))
        .filter(p => p.row >= 0 && p.win.output === modelData.name)
    readonly property var picBy: { const m = {}; for (const p of pics) m[p.id] = p; return m; }
    // stacking: floating ones over tiled ones, the active one last
    readonly property var stack: pics.slice().sort((a, b) => a.win.floating - b.win.floating || a.win.fullscreen - b.win.fullscreen || a.win.active - b.win.active).map(p => p.id)

    // ---- pictures: in memory, gone when this closes
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") + "/saltator-overview/" + modelData.name
    property var shots: ({})
    property var asked: ({})
    function shoot() {
        // again when a window changed its size
        const want = pics.filter(p => asked[p.id] !== p.w + "x" + p.h && /^[0-9a-zA-Z]+$/.test(p.id));
        if (grab.running || !want.length) return;
        // it was just resized: let the app draw itself at the new size first
        if (!settle.done && want.some(p => asked[p.id])) { settle.restart(); return; }
        settle.done = false;
        for (const p of want) asked[p.id] = p.w + "x" + p.h;
        grab.command = ["sh", "-c", 'd=$1; s=$2; shift 2; mkdir -p -m 700 "$d" || exit 1; i=0; for w; do '
            + '(timeout 2 grim -l 1 -s "$s" -T "$w" "$d/$w.png" 2>/dev/null && echo "$w") & i=$((i+1)); [ $((i % 6)) = 0 ] && wait; done; wait', "sh", dir, String(k)]
            .concat(want.map(p => p.id));
        grab.running = true;
    }
    Timer { id: settle; property bool done: false; interval: 300; onTriggered: { done = true; ov.shoot(); } }
    Process {
        id: grab
        stdout: SplitParser { onRead: id => ov.shots = Object.assign({}, ov.shots, { [id]: (ov.shots[id] ?? 0) + 1 }) }
        onExited: ov.shoot()
    }
    onPicsChanged: Qt.callLater(ov.shoot)
    Component.onDestruction: Quickshell.execDetached(["rm", "-rf", "--", dir])

    // the wallpaper, blurred once (no GPU here to do it live)
    readonly property string wall: Theme.home + "/.local/state/saltator/wall.png"
    readonly property string blurred: Theme.home + "/.cache/saltator/overview-bg.png"
    property bool blurReady: false
    Process {
        running: true
        command: ["sh", "-c", '[ "$2" -nt "$1" ] || { mkdir -p "${2%/*}" && t=$(mktemp "$2.XXXXXX") && magick "$1" -resize 480x -blur 0x9 "png:$t" && mv "$t" "$2"; }', "sh", ov.wall, ov.blurred]
        onExited: code => ov.blurReady = code === 0
    }

    // ---- selection: a window, or a workspace without any
    readonly property var stops: {
        const out = [];
        list.forEach((ws, i) => {
            const here = pics.filter(p => p.row === i);
            if (here.length) for (const p of here) out.push({ id: p.id, x: p.x + p.w / 2, y: p.y + p.h / 2 + i * (th + gap), pic: p, row: i, ws: ws });
            else out.push({ id: "ws" + ws.id, x: tw / 2, y: th / 2 + i * (th + gap), pic: null, row: i, ws: ws });
        });
        return out;
    }
    property string sel: ""
    property int lastRow: 0
    readonly property var cur: stops.find(s => s.id === sel) ?? null
    onCurChanged: if (cur) lastRow = cur.row
    function pickFirst() {
        if (cur || !stops.length || !wins) return;
        sel = (stops.find(s => s.row === lastRow && s.pic?.win.active) ?? stops.find(s => s.row === lastRow) ?? stops[stops.length - 1]).id;
    }
    onStopsChanged: Qt.callLater(ov.pickFirst)
    Component.onCompleted: lastRow = Math.max(0, list.findIndex(w => w.active))
    function step(d) {
        const among = stops.some(s => s.pic) ? stops.filter(s => s.pic || s.id === sel) : stops;
        if (among.length) sel = among[(among.findIndex(s => s.id === sel) + d + among.length) % among.length].id;
    }
    function move(dx, dy) {
        if (!cur) return;
        let best = null, score = 1e9;
        for (const s of stops) {
            const along = (s.x - cur.x) * dx + (s.y - cur.y) * dy, off = Math.abs((s.x - cur.x) * dy) + Math.abs((s.y - cur.y) * dx);
            if (along > 4 && (dy || s.row === cur.row) && along + off * 2 < score) { best = s; score = along + off * 2; }
        }
        if (best) sel = best.id;
    }
    function row(d) { const r = Math.max(0, Math.min(list.length - 1, lastRow + d)), s = stops.find(x => x.row === r); if (s) sel = s.id; }

    function act(args) { Quickshell.execDetached([helper].concat(args.map(String))); }
    // the keyboard has to be back with the compositor first, or it gives the old window the focus again
    function leave(args) { const h = helper; Theme.open = ""; Quickshell.execDetached(["sh", "-c", 'sleep 0.05; exec "$@"', "sh", h].concat(args.map(String))); }
    function goWin(w) { leave(["focus", w.ref]); }
    function goSpace(ws) { leave(["space", ws.index, ws.output]); }
    function go() { if (cur) cur.pic ? goWin(cur.pic.win) : goSpace(cur.ws); }

    component Backdrop: Rectangle {
        width: ov.modelData.width; height: ov.modelData.height
        color: Theme.c.outer
        Image {
            anchors.fill: parent
            source: ov.blurReady ? "file://" + ov.blurred + "?" + Theme.wallRev : ""
            fillMode: Image.PreserveAspectCrop
            smooth: true
        }
        Rectangle { anchors.fill: parent; color: Qt.alpha(Theme.c.outer, 0.38) }
    }
    // the same behind the bar
    PanelWindow {
        screen: ov.modelData
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.namespace: "saltator-overview-back"
        WlrLayershell.layer: WlrLayer.Bottom
        Backdrop {}
    }

    Item {
        id: back
        anchors.fill: parent
        clip: true
        focus: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: e => {
            e.accepted = true;
            if (e.key === Qt.Key_Escape) Theme.open = "";
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) ov.go();
            else if (e.key === Qt.Key_Left) ov.move(-1, 0);
            else if (e.key === Qt.Key_Right) ov.move(1, 0);
            else if (e.key === Qt.Key_Up) ov.move(0, -1);
            else if (e.key === Qt.Key_Down) ov.move(0, 1);
            else if (e.key === Qt.Key_PageUp) ov.row(-1);
            else if (e.key === Qt.Key_PageDown) ov.row(1);
            else if (e.key === Qt.Key_Backtab) ov.step(-1);
            else if (e.key === Qt.Key_Tab) ov.step(1);
            else if (e.key === Qt.Key_Delete) { if (ov.cur?.pic) ov.act(["close", ov.cur.pic.win.ref]); }
            else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) { const w = ov.order[e.key - Qt.Key_1]; if (w) ov.goWin(w); }
            else e.accepted = false;
        }

        Backdrop {
            x: Theme.settings.bar_position === "left" ? parent.width - width : 0
            y: Theme.settings.bar_position === "top" ? parent.height - height : 0
        }
        MouseArea {
            property int turned: 0
            anchors.fill: parent
            onClicked: Theme.open = ""
            onWheel: e => { turned += e.angleDelta.y; if (Math.abs(turned) >= 120) { ov.row(turned > 0 ? -1 : 1); turned = 0; } }
        }

        Item {
            id: strip
            x: Math.round((back.width - ov.tw) / 2)
            y: Math.round((back.height - ov.th) / 2 - ov.lastRow * (ov.th + ov.gap))
            width: ov.tw
            property bool moving: false
            Behavior on y { enabled: strip.moving; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            // in place at once when it opens, gliding after that
            Timer { interval: 150; running: true; onTriggered: strip.moving = true }

            // ---- workspaces
            Repeater {
                model: ScriptModel { values: ov.list.map(w => String(w.id)) }
                Item {
                    id: tile
                    required property string modelData
                    required property int index
                    readonly property var ws: ov.list[index] ?? ({})
                    y: index * (ov.th + ov.gap)
                    width: ov.tw; height: ov.th
                    Image {
                        anchors.fill: parent
                        source: "file://" + ov.wall + "?" + Theme.wallRev
                        sourceSize.width: ov.tw
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"
                        readonly property bool target: held.pic !== null && held.over === tile.index && held.pic.row !== tile.index
                        visible: target || tileArea.containsMouse || ov.sel === "ws" + tile.modelData
                        border.width: 2
                        border.color: target ? Theme.c.bright : Theme.c.fg
                    }
                    MouseArea {
                        id: tileArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ov.goSpace(tile.ws)
                    }
                }
            }

            // ---- windows
            Repeater {
                model: ScriptModel { values: ov.stack }
                Rectangle {
                    id: pic
                    required property string modelData
                    required property int index
                    readonly property var p: ov.picBy[modelData] ?? ({ win: {}, x: 0, y: 0, w: 1, h: 1, row: 0, n: 0 })
                    readonly property bool sel: ov.sel === modelData
                    readonly property bool dragged: held.pic?.id === modelData
                    x: Math.round(p.x + (dragged ? held.dx : 0))
                    y: Math.round(p.y + p.row * (ov.th + ov.gap) + (dragged ? held.dy : 0))
                    width: Math.max(8, Math.round(p.w)); height: Math.max(8, Math.round(p.h))
                    z: dragged ? 1000 : index
                    opacity: dragged ? 0.8 : 1
                    color: Theme.c.bg
                    Image {
                        anchors.fill: parent
                        source: ov.shots[pic.modelData] ? "file://" + ov.dir + "/" + pic.modelData + ".png?" + ov.shots[pic.modelData] : ""
                        cache: false
                        asynchronous: true
                        smooth: true
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -border.width
                        color: "transparent"
                        border.width: pic.sel ? 2 : 1
                        border.color: pic.sel ? Theme.c.fg : Theme.c.mid
                    }
                    MouseArea {
                        id: area
                        property point from
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: pic.dragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                        onPressed: e => from = mapToItem(back, e.x, e.y)
                        onPositionChanged: e => {
                            if (!(pressedButtons & Qt.LeftButton)) return;
                            const q = mapToItem(back, e.x, e.y);
                            if (!pic.dragged && Math.hypot(q.x - from.x, q.y - from.y) < 8) return;
                            held.pic = pic.p;
                            held.dx = q.x - from.x; held.dy = q.y - from.y;
                            const in_ = q.y - strip.y, r = Math.floor(in_ / (ov.th + ov.gap));
                            held.over = q.x >= strip.x && q.x < strip.x + ov.tw && in_ - r * (ov.th + ov.gap) < ov.th ? r : -1;
                        }
                        onReleased: e => {
                            if (held.pic) {
                                const to = ov.list[held.over], from = held.pic;
                                if (to && from.row !== held.over) {
                                    if (ov.sel === from.id) ov.sel = "";     // the view stays here
                                    ov.act(["send", from.win.ref, to.index, to.output]);
                                }
                                held.pic = null;
                            } else if (e.button === Qt.MiddleButton) ov.act(["close", pic.p.win.ref]);
                            else ov.goWin(pic.p.win);
                        }
                        onCanceled: held.pic = null
                    }
                    // its number, the key that goes there
                    Rectangle {
                        visible: pic.p.n >= 1 && pic.p.n <= 9 && pic.width > 60 && pic.height > 50
                        x: 7; y: 7
                        width: 34; height: 34
                        color: Qt.alpha(Theme.c.outer, 0.9)
                        Text {
                            anchors.centerIn: parent
                            text: pic.p.n
                            font.family: Theme.font; font.pixelSize: 26; font.bold: true
                            color: Theme.c.fg
                        }
                    }
                    // title along the bottom
                    Rectangle {
                        visible: pic.height > 50
                        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 2 }
                        width: Math.min(name.implicitWidth + 12, pic.width - 8); height: 20
                        color: Qt.alpha(Theme.c.outer, 0.9)
                        Text {
                            id: name
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, pic.width - 20)
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: pic.p.win.title || pic.p.win.app_id || ""
                            font.family: Theme.font; font.pixelSize: 13
                            color: Theme.c.fg
                        }
                    }
                    // close
                    Rectangle {
                        anchors { right: parent.right; top: parent.top }
                        width: 15; height: 15
                        color: shutArea.containsMouse ? "#ff6b6b" : "#c8e05555"
                        MouseArea {
                            id: shutArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ov.act(["close", pic.p.win.ref])
                        }
                    }
                }
            }
        }
        QtObject {
            id: held
            property var pic: null
            property real dx: 0
            property real dy: 0
            property int over: -1
        }
    }
}
