// app dock on an edge of each screen (settings dock_position: bottom | top | left | right, dock_output: all | one
// monitor): pinned apps (settings dock_apps, desktop entry ids), then running ones, then a grip that opens the settings.
// click: open, or focus (again: next window of that app); middle click: new window; right-click: pin / close;
// drag: reorder (a running app dragged in among the pinned ones gets pinned); hover: magnify + window previews.
// settings dock: auto (on an empty screen, or touch its screen edge) | always | off
// windows: Umbriel via `umbriel subscribe windows` (shell.qml passes them in), niri / sway / Hyprland via
// the wlr foreign-toplevel list
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: dock

    required property var modelData
    property var wins: []           // Umbriel's window list, [] elsewhere
    property bool paused: false     // game mode
    screen: modelData

    readonly property string mode: ["always", "off"].includes(Theme.settings.dock) ? Theme.settings.dock : "auto"
    visible: mode !== "off" && !paused && Theme.dockOn(modelData.name) && !Theme.welcomeOpen

    readonly property bool umb: Theme.compositor === "umbriel"
    // one shape for both sources: { id, app, title, active, output, shown, full, w, h, tl }
    readonly property var windows: umb
        ? wins.map(w => ({ id: w.id, app: w.app_id || "", title: w.title || "", active: !!w.active, output: w.output,
            shown: !!w.visible, full: !!w.fullscreen, w: w.w || 0, h: w.h || 0, tl: null }))
        : ToplevelManager.toplevels.values.map(t => ({ id: "", app: t.appId || "", title: t.title || "", active: t.activated,
            output: t.screens.length ? t.screens[0].name : "", shown: true, full: t.fullscreen, w: 0, h: 0, tl: t }))

    // pins: settings, or the most launched apps until the first pin / unpin
    readonly property var pins: Theme.dockPins
    readonly property var items: {
        DesktopEntries.applications.values.length;
        const out = [];
        for (const id of pins) {
            const e = DesktopEntries.byId(id);
            if (e && !out.some(i => i.key === id)) out.push({ key: id, entry: e, pinned: true, wins: [], app: "" });
        }
        for (const w of windows) {
            if (!w.app) continue;
            const e = DesktopEntries.heuristicLookup(w.app);
            const key = e ? e.id : "app:" + w.app;
            let it = out.find(i => i.key === key);
            if (!it) { it = { key: key, entry: e, pinned: false, wins: [], app: w.app }; out.push(it); }
            it.wins.push(w);
        }
        return out;
    }
    // icons are made per key and look their app up here, so a window title change doesn't rebuild them
    readonly property var keys: items.map(i => i.key)
    readonly property var byKey: { const m = {}; for (const i of items) m[i.key] = i; return m; }
    readonly property int nPinned: items.filter(i => i.pinned).length
    readonly property var none: ({ key: "", entry: null, pinned: false, wins: [], app: "" })
    function nameOf(it) { return it.entry ? it.entry.name : it.app; }

    function setPins(list) { Theme.setDockPins(list); }
    function pin(it) { if (it.entry && !pins.includes(it.entry.id)) setPins(pins.concat([it.entry.id])); }
    function unpin(it) { setPins(pins.filter(p => p !== it.key)); }
    // the bar runs with QT_QUICK_BACKEND=software: keep it out of launched apps (same as the launcher)
    function launch(e) {
        if (!e) return;
        Theme.bumpLaunch(e.id);
        const clean = c => ["env", "-u", "QT_QUICK_BACKEND", "-u", "MALLOC_CONF"].concat(c);
        if (e.runInTerminal) Quickshell.execDetached(clean(Theme.inTerm(e.command)));
        else Quickshell.execDetached({ command: clean(e.command), workingDirectory: e.workingDirectory });
    }
    function focus(w) {
        if (w.tl) w.tl.activate();
        else Quickshell.execDetached(["umbriel", "msg", "window-focus", w.id]);
    }
    function close(w) {
        if (w.tl) w.tl.close();
        else Quickshell.execDetached(["umbriel", "msg", "window-close", w.id]);
    }
    function activate(it) {
        if (!it.wins.length) { launch(it.entry); return; }
        // focused already: step to its next window
        const i = it.wins.findIndex(w => w.active);
        focus(it.wins[i >= 0 ? (i + 1) % it.wins.length : 0]);
    }
    function openSettings() {
        Theme.settingsPage = "dock";
        if (!Theme.settingsOpen) Theme.toggle("settings", modelData.name);
    }

    // ---- badges: unread notifications per app (Notifs.fresh); looking at the app clears them
    readonly property bool badges: Theme.settings.dock_badges ?? true
    readonly property var unread: {
        const m = {};
        if (!badges) return m;
        for (const n of Notifs.fresh) {
            const k = keyFor(n);
            if (k) m[k] = (m[k] || 0) + 1;
        }
        return m;
    }
    function keyFor(n) {
        for (const s of [n.desktopEntry, n.appName]) {
            if (!s) continue;
            const id = s.replace(/\.desktop$/, "");
            const hit = items.find(i => i.key.toLowerCase() === id.toLowerCase() || i.key === "app:" + id
                || nameOf(i).toLowerCase() === id.toLowerCase());
            if (hit) return hit.key;
            const e = DesktopEntries.heuristicLookup(id);
            if (e && byKey[e.id]) return e.id;
        }
        return "";
    }
    function seen(key) { if (key && unread[key]) Notifs.markSeen(n => keyFor(n) === key); }
    readonly property string activeKey: items.find(i => i.wins.some(w => w.active))?.key ?? ""
    onActiveKeyChanged: Qt.callLater(() => dock.seen(dock.activeKey))
    onUnreadChanged: if (unread[activeKey]) Qt.callLater(() => dock.seen(dock.activeKey))

    // auto: up on a screen with no windows (Umbriel knows which are visible), or while the mouse is at it
    readonly property bool emptyHere: umb && !windows.some(w => w.output === modelData.name && w.shown)
    readonly property bool fullHere: windows.some(w => w.output === modelData.name && w.shown && w.full)
    property bool hot: false
    readonly property bool open: !fullHere && (mode === "always" || hot || menu.active || peek.active || dragKey !== "" || emptyHere)
    onOpenChanged: if (!open) { peek.active = false; tip.label = ""; }
    Timer { id: cool; interval: 600; onTriggered: dock.hot = false }

    // looks: settings dock_icon (px), dock_zoom (%), dock_opacity (%), dock_radius (px), dock_outline, dock_ticks
    readonly property int iconPx: Theme.dockIcon
    readonly property int cell: iconPx + 12
    readonly property real alpha: Math.max(0, Math.min(100, Theme.settings.dock_opacity ?? 72)) / 100
    readonly property int radius: Math.max(0, Math.min(40, Theme.settings.dock_radius ?? 18))
    readonly property bool outline: Theme.settings.dock_outline ?? true
    readonly property bool ticks: Theme.settings.dock_ticks ?? true
    readonly property bool previews: Theme.settings.dock_previews ?? true
    readonly property string iconStyle: Theme.settings.launcher_icons || "letters"
    readonly property string pos: Theme.dockPos
    readonly property bool side: pos === "left" || pos === "right"   // icons stack top to bottom
    // the bar is on the same edge of this screen: the dock sits past it
    readonly property bool byBar: Theme.barPos === pos && Theme.barOn(modelData.name)
    readonly property int lift: (byBar ? Theme.barGap + Theme.barThick : 0) + (Theme.dockJoined ? 0 : 8)

    // ---- layout along the edge ("main" axis). magnify: icons near the mouse grow, their neighbours a little; the row
    // stretches around the mouse, so the icon under it stays under it
    readonly property real zoomMax: Math.max(100, Math.min(200, Theme.settings.dock_zoom ?? 145)) / 100
    readonly property int grow: Math.ceil(cell * (zoomMax - 1))   // how far a magnified icon sticks out of the dock
    readonly property int step: cell + 2
    readonly property int lead: 5
    readonly property int gripLen: side ? 18 : 16
    readonly property int restLen: lead * 2 + (keys.length ? keys.length * step : side ? 0 : 180) + gripLen
    readonly property int restAt: Math.round(((side ? height : width) - restLen) / 2)
    property real mouse: 0          // along the edge, from the start of the resting dock
    readonly property bool zooming: hover.hovered && open && dragKey === "" && !menu.active && zoomMax > 1
    property real zoom: zooming ? 1 : 0
    Behavior on zoom { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
    readonly property var lay: {
        const n = keys.length, sizes = [], at = [];
        let x = lead, shift = 0;
        for (let i = 0; i < n; i++) {
            const d = Math.abs(mouse - (lead + (i + 0.5) * step)) / (step * 2.5);
            const s = zoom <= 0 || d >= 1 ? 1 : 1 + (zoomMax - 1) * zoom * (1 + Math.cos(Math.PI * d)) / 2;
            sizes.push(s); at.push(x);
            x += step * s;
        }
        if (zoom > 0 && n) {
            const m = mouse - lead, i = Math.floor(m / step);
            // where the spot under the mouse went, before shifting it back
            const went = m <= 0 ? m : i >= n ? x - lead + m - n * step : at[i] - lead + (m - i * step) * sizes[i];
            shift = m - went;
        }
        return { sizes: sizes, at: at, shift: shift, len: restLen + (n ? x - lead - n * step : 0) };
    }

    // ---- drag to reorder: the row stays as it is until the drop, icons only slide to their new places
    property string dragKey: ""
    property real dragAt: 0         // the dragged icon's middle, along the dock
    readonly property int dragTo: {
        if (!dragKey) return -1;
        const from = keys.indexOf(dragKey), i = Math.max(0, Math.floor((dragAt - lead) / step));
        if (from < nPinned) return Math.min(i, nPinned - 1);
        return i < nPinned ? i : from;
    }
    readonly property var order: {
        const o = keys.slice(), from = o.indexOf(dragKey);
        if (from >= 0 && dragTo >= 0) o.splice(dragTo, 0, o.splice(from, 1)[0]);
        return o;
    }
    function drop() {
        const k = dragKey, from = keys.indexOf(k), to = dragTo;
        if (from >= 0 && to !== from) {
            const l = keys.slice(0, nPinned).filter(x => x !== k);
            l.splice(to, 0, k);
            // pins of apps that aren't installed right now stay, at the end
            setPins(l.concat(pins.filter(p => !l.includes(p))));
        }
        dragKey = "";
    }

    readonly property int tipRoom: grow + (side ? 240 : 28)   // magnified icons + the app name, on the inner side
    readonly property int spill: zoomMax > 1 ? Math.ceil(step * (zoomMax - 1) * 2.5) + 4 : 0

    anchors.bottom: pos === "bottom"
    anchors.top: pos === "top"
    anchors.left: pos === "left"
    anchors.right: pos === "right"
    implicitWidth: side ? tipRoom + panel.width + lift : Math.max(restLen, 200) + 40 + spill * 2
    implicitHeight: side ? Math.max(restLen, 200) + 40 + spill * 2 : tipRoom + panel.height + lift
    color: "transparent"
    // -1: placed from the screen edge itself, not above the bar's zone (lift already clears the bar)
    exclusiveZone: -1   // an always-visible one keeps its room in DockRoom.qml
    WlrLayershell.namespace: "saltator-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // hidden: only a 3px strip on the screen edge takes the mouse; open by hover: the dock and the way to the edge;
    // open on its own (empty screen): just the dock, the bar next to it stays clickable
    mask: Region { item: !dock.open ? edge : dock.hot ? reach : panel }

    Item {
        id: edge
        x: dock.pos === "left" ? 0 : dock.pos === "right" ? dock.width - 3 : dock.restAt
        y: dock.pos === "top" ? 0 : dock.pos === "bottom" ? dock.height - 3 : dock.restAt
        width: dock.side ? 3 : dock.restLen
        height: dock.side ? dock.restLen : 3
    }
    // with the mouse on the dock: also the part magnified icons stick out into
    Item {
        id: reach
        readonly property int out: hover.hovered ? dock.grow : 0
        x: dock.pos === "left" ? 0 : dock.pos === "right" ? panel.x - out : panel.x
        y: dock.pos === "top" ? 0 : dock.pos === "bottom" ? panel.y - out : panel.y
        width: dock.pos === "left" ? panel.x + panel.width + out : dock.pos === "right" ? dock.width - x : panel.width
        height: dock.pos === "top" ? panel.y + panel.height + out : dock.pos === "bottom" ? dock.height - y : panel.height
    }

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (hovered) { cool.stop(); dock.hot = true; }
            else { cool.restart(); peek.quiet = false; }
        }
        onPointChanged: if (hovered) dock.mouse = (dock.side ? point.position.y : point.position.x) - dock.restAt
    }

    // name of the hovered app, on the inner side of the dock
    Rectangle {
        visible: tip.label !== "" && dock.open && !menu.active && !peek.active && dock.dragKey === ""
        readonly property int off: Math.round(dock.grow * dock.zoom)
        x: dock.pos === "left" ? panel.x + panel.width + off + 6 : dock.pos === "right" ? panel.x - off - width - 6
            : Math.max(0, Math.min(dock.width - width, tip.at - width / 2))
        y: dock.side ? tip.at - height / 2 : dock.pos === "top" ? panel.y + panel.height + off + 4 : panel.y - off - height - 4
        width: Math.min(tip.implicitWidth + 16, dock.side ? 234 : dock.width); height: 22
        clip: true
        radius: 8
        color: Theme.c.fg
        GradText { id: tip; property real at: 0; property string label: ""; anchors.centerIn: parent; raw: label; grad: false
            font.family: Theme.font; font.pixelSize: 13; color: Theme.c.bg }
    }

    Rectangle {
        id: panel
        // centered along the edge, slides off it when hidden
        x: dock.pos === "left" ? (dock.open ? dock.lift : -width - dock.grow - 4)
            : dock.pos === "right" ? (dock.open ? dock.tipRoom : dock.width + dock.grow + 4) : dock.restAt + dock.lay.shift
        y: dock.pos === "top" ? (dock.open ? dock.lift : -height - dock.grow - 4)
            : dock.pos === "bottom" ? (dock.open ? dock.tipRoom : dock.height + dock.grow + 4) : dock.restAt + dock.lay.shift
        Behavior on x { enabled: dock.side; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on y { enabled: !dock.side; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        width: dock.side ? dock.cell + 12 : dock.lay.len
        height: dock.side ? dock.lay.len : dock.cell + 12
        readonly property int r: Math.min(dock.radius, (dock.cell + 12) / 2)
        function corner(...edges) { return Theme.dockJoined && edges.includes(dock.pos) ? 0 : r; }
        radius: r
        topLeftRadius: corner("top", "left")
        topRightRadius: corner("top", "right")
        bottomLeftRadius: corner("bottom", "left")
        bottomRightRadius: corner("bottom", "right")
        color: Qt.alpha(Theme.c.bg, dock.alpha)
        border.width: dock.outline ? 1 : 0
        border.color: Qt.alpha(Theme.c.fg, 0.18)
        GradText {
            visible: dock.keys.length === 0 && !dock.side
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            raw: "open apps show up here"
            font.family: Theme.font; font.pixelSize: 13; color: Theme.c.mid
        }

        Repeater {
            model: ScriptModel { values: dock.keys }
            Item {
                id: slot
                required property string modelData
                readonly property var it: dock.byKey[modelData] ?? dock.none
                readonly property int at: dock.order.indexOf(modelData)
                readonly property bool active: it.wins.some(w => w.active)
                readonly property string name: dock.nameOf(it)
                readonly property bool dragged: dock.dragKey !== "" && dock.dragKey === modelData
                readonly property real s: dragged ? 1.12 : dock.lay.sizes[at] ?? 1
                readonly property real size: dock.cell * s
                property real main: dragged ? dock.dragAt - size / 2 : (dock.lay.at[at] ?? 0) + s
                Behavior on main { enabled: dock.dragKey !== "" && !slot.dragged; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                z: dragged ? 2 : 0
                // grows away from the screen edge
                x: dock.pos === "left" ? 6 : dock.pos === "right" ? panel.width - 6 - width : main
                y: dock.pos === "top" ? 6 : dock.pos === "bottom" ? panel.height - 6 - height : main
                width: size; height: size
                function middle() {
                    const p = slot.mapToItem(dock.contentItem, slot.width / 2, slot.height / 2);
                    return dock.side ? p.y : p.x;
                }
                Component.onDestruction: if (dragged) dock.dragKey = ""

                // gap between pinned and running-only apps
                Rectangle {
                    visible: slot.at > 0 && slot.at === dock.nPinned && dock.dragKey === ""
                    x: dock.side ? 12 : -2; y: dock.side ? -2 : slot.height - dock.cell + 12
                    width: dock.side ? dock.cell - 24 : 1; height: dock.side ? 1 : dock.cell - 24
                    color: Qt.alpha(Theme.c.fg, 0.3)
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: Math.min(12, dock.radius * 0.7)
                    color: area.containsMouse || slot.dragged ? Qt.alpha(Theme.c.fg, 0.14) : slot.active ? Qt.alpha(Theme.c.fg, 0.07) : "transparent"
                }
                // drawn once at the biggest size and scaled down, so magnifying never reloads an icon
                Item {
                    anchors.centerIn: parent
                    width: dock.iconPx; height: dock.iconPx
                    scale: slot.s
                    IconImage {
                        visible: dock.iconStyle === "color"
                        anchors.centerIn: parent
                        implicitSize: Math.round(dock.iconPx * dock.zoomMax)
                        scale: dock.iconPx / implicitSize
                        source: visible ? Quickshell.iconPath(slot.it.entry?.icon ?? slot.it.app, "application-x-executable") : ""
                    }
                    TintIcon {
                        visible: dock.iconStyle === "tinted"
                        anchors.centerIn: parent
                        size: dock.iconPx
                        zoom: dock.zoomMax
                        source: visible ? (slot.it.entry?.icon || slot.it.app || "application-x-executable") : ""
                    }
                    Rectangle {
                        visible: dock.iconStyle !== "color" && dock.iconStyle !== "tinted"
                        anchors.centerIn: parent
                        width: dock.iconPx - 4; height: dock.iconPx - 4
                        radius: Math.min(9, dock.radius * 0.5)
                        color: Qt.alpha(Theme.c.fg, 0.1)
                        GradText {
                            anchors.centerIn: parent
                            raw: {
                                const w = slot.name.split(/[\s\-_.]+/).filter(x => /^[A-Za-z0-9\u00C0-\uFFFF]/.test(x));
                                return (w.length > 1 ? w[0][0] + w[1][0] : (w[0] || "?").slice(0, 2)).toUpperCase();
                            }
                            font.family: Theme.font; font.pixelSize: 13; font.bold: true; color: Theme.c.fg
                        }
                    }
                }
                // one tick per window (up to 3), the focused app's ticks long and bright; on the screen edge side
                Grid {
                    visible: dock.ticks
                    columns: dock.side ? 1 : 3
                    x: dock.pos === "left" ? 1 : dock.pos === "right" ? slot.width - width - 1 : Math.round((slot.width - width) / 2)
                    y: dock.pos === "top" ? 1 : dock.pos === "bottom" ? slot.height - height - 1 : Math.round((slot.height - height) / 2)
                    spacing: 3
                    Repeater {
                        model: Math.min(3, slot.it.wins.length)
                        Rectangle {
                            readonly property int len: slot.active ? 12 : 4
                            width: dock.side ? 3 : len; height: dock.side ? len : 3
                            radius: 1.5
                            color: slot.active ? Theme.c.bright : Qt.alpha(Theme.c.fg, 0.55)
                        }
                    }
                }
                // unread notifications
                Rectangle {
                    readonly property int n: dock.unread[slot.modelData] ?? 0
                    visible: n > 0
                    x: slot.width - width; y: 0
                    width: Math.max(height, count.implicitWidth + 8); height: 16
                    radius: 8
                    color: Theme.c.bright
                    border.width: 1
                    border.color: Theme.c.bg
                    GradText {
                        id: count
                        anchors.centerIn: parent
                        raw: parent.n > 99 ? "99+" : String(parent.n)
                        grad: false
                        font.family: Theme.font; font.pixelSize: 13; font.bold: true; color: Theme.c.bg
                    }
                }
                MouseArea {
                    id: area
                    property real from: 0
                    property bool moved: false
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    cursorShape: slot.dragged ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                    function along(m) {
                        const p = mapToItem(dock.contentItem, m.x, m.y);
                        return (dock.side ? p.y : p.x) - dock.restAt;
                    }
                    onContainsMouseChanged: if (containsMouse) {
                        tip.label = slot.name;
                        tip.at = slot.middle();
                        peek.enter(slot);
                    } else {
                        if (tip.label === slot.name) tip.label = "";
                        peek.leave(slot);
                    }
                    onPressed: m => { from = along(m); moved = false; }
                    onPositionChanged: m => {
                        if (!(pressedButtons & Qt.LeftButton) || !slot.it.entry) return;
                        const at = along(m);
                        if (!moved && Math.abs(at - from) < 8) return;
                        if (!moved) { moved = true; peek.shut(); dock.dragKey = slot.modelData; }
                        dock.dragAt = Math.max(dock.lead, Math.min(dock.lead + dock.keys.length * dock.step, at));
                    }
                    onReleased: if (slot.dragged) dock.drop()
                    onCanceled: if (slot.dragged) dock.dragKey = ""
                    onClicked: m => {
                        if (moved) return;
                        peek.shut();
                        peek.quiet = true;
                        if (m.button === Qt.MiddleButton) dock.launch(slot.it.entry);
                        else if (m.button === Qt.RightButton) {
                            menu.target = slot.it;
                            menu.at = slot.middle();
                            menu.active = true;
                        } else { dock.seen(slot.modelData); dock.activate(slot.it); }
                    }
                }
            }
        }

        // six dots at the end: the dock's settings
        Item {
            id: grip
            x: dock.side ? 0 : panel.width - width - 4
            y: dock.side ? panel.height - height - 4 : 0
            width: dock.side ? panel.width : dock.gripLen
            height: dock.side ? dock.gripLen : panel.height
            Grid {
                anchors.centerIn: parent
                columns: dock.side ? 3 : 2
                spacing: 3
                Repeater {
                    model: 6
                    Rectangle { width: 3; height: 3; radius: 1.5; color: gripArea.containsMouse ? Theme.c.bright : Qt.alpha(Theme.c.fg, 0.45) }
                }
            }
            MouseArea {
                id: gripArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onContainsMouseChanged: if (containsMouse) {
                    const p = grip.mapToItem(dock.contentItem, grip.width / 2, grip.height / 2);
                    tip.at = dock.side ? p.y : p.x;
                    tip.label = "dock settings";
                } else if (tip.label === "dock settings") tip.label = ""
                onClicked: { peek.shut(); peek.quiet = true; dock.openSettings(); }
            }
        }
    }

    // where a popup of this size goes: on the inner side of the dock, `out` px past it, centered on `at`
    function popX(w, at, out) {
        return pos === "left" ? panel.x + panel.width + out : pos === "right" ? panel.x - w - out : Math.max(0, at - w / 2);
    }
    function popY(h, at, out) {
        return side ? at - h / 2 : pos === "top" ? panel.y + panel.height + out : panel.y - h - out;
    }

    // ---- window previews: rest on an app with open windows; click one to go to it, x closes it
    LazyLoader {
        id: peek
        property string key: ""
        property string wanted: ""
        property real at: 0
        property real wantedAt: 0
        property bool quiet: false   // just clicked something here: no previews until the mouse has left the dock
        readonly property var wins: (dock.byKey[key] ?? dock.none).wins.slice(0, 6)
        active: false
        property string over: ""
        function enter(slot) {
            over = slot.modelData;
            peekShow.stop();
            if (!dock.previews || quiet || menu.active || dock.dragKey !== "") return;
            wanted = slot.it.wins.length ? slot.modelData : "";
            wantedAt = slot.middle();
            if (active && wanted === key) { peekShut.stop(); return; }
            // already looking at another app: switch quicker
            peekShow.interval = active ? 120 : 350;
            if (wanted) { peekShut.stop(); peekShow.restart(); }
            else peekShut.restart();
        }
        // the next icon's enter can come before this one's leave
        function leave(slot) {
            if (over !== slot.modelData) return;
            over = "";
            peekShow.stop();
            peekShut.restart();
        }
        function shut() { peekShow.stop(); peekShut.stop(); active = false; }
        onWinsChanged: if (active && !wins.length) Qt.callLater(peek.shut)

        PopupWindow {
            id: pk
            anchor.window: dock
            anchor.rect.x: dock.popX(implicitWidth, peek.at, dock.grow + 6)
            anchor.rect.y: dock.popY(implicitHeight, peek.at, dock.grow + 6)
            implicitWidth: cards.width + 16
            implicitHeight: cards.height + 16
            visible: true
            color: "transparent"
            // pictures: Umbriel's window ids are what grim -T takes, also for windows on other workspaces.
            // they live in the user's runtime dir (memory) and go away with the popup; elsewhere: titles only
            readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") + "/saltator-dock-" + dock.modelData.name
            property var shots: ({})
            readonly property int maxW: peek.wins.length > 3 ? 150 : 210
            readonly property int maxH: peek.wins.length > 3 ? 96 : 130
            Component.onDestruction: Quickshell.execDetached(["rm", "-rf", "--", dir])
            Process {
                running: dock.umb
                command: ["sh", "-c", 'd=$1; shift; mkdir -p -m 700 "$d" || exit 1; while [ $# -gt 1 ]; do '
                    + 'timeout 2 grim -l 1 -s "$2" -T "$1" "$d/$1.png" 2>/dev/null && echo "$1"; shift 2; done', "sh", pk.dir]
                    .concat(peek.wins.filter(w => w.w > 0 && w.h > 0)
                        .reduce((l, w) => l.concat([w.id, Math.min(1, 1.5 * Math.min(pk.maxW / w.w, pk.maxH / w.h)).toFixed(3)]), []))
                stdout: SplitParser { onRead: id => pk.shots = Object.assign({}, pk.shots, { [id]: true }) }
            }
            Rectangle {
                anchors.fill: parent
                radius: 12
                color: Qt.alpha(Theme.c.bg, 0.92)
                border.width: 1
                border.color: Qt.alpha(Theme.c.fg, 0.25)
                HoverHandler { onHoveredChanged: if (hovered) peekShut.stop(); else peekShut.restart() }
                Grid {
                    id: cards
                    x: 8; y: 8
                    columns: dock.side ? 1 : 6
                    spacing: 6
                    Repeater {
                        model: ScriptModel { values: peek.wins.map((w, i) => w.id || String(i)) }
                        Rectangle {
                            id: card
                            required property string modelData
                            readonly property var w: peek.wins.find((w, i) => (w.id || String(i)) === modelData) ?? ({ title: "", app: "", active: false, w: 0, h: 0 })
                            readonly property real k: w.w > 0 && w.h > 0 ? Math.min(pk.maxW / w.w, pk.maxH / w.h) : 0
                            width: pk.maxW + 8
                            height: 26 + (dock.umb ? pk.maxH + 4 : 0)
                            radius: 8
                            color: cardHover.hovered ? Qt.alpha(Theme.c.fg, 0.14) : w.active ? Qt.alpha(Theme.c.fg, 0.07) : "transparent"
                            HoverHandler { id: cardHover }
                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: m => {
                                    if (m.button === Qt.MiddleButton) { dock.close(card.w); return; }
                                    dock.seen(peek.key);
                                    dock.focus(card.w);
                                    peek.shut();
                                }
                            }
                            GradText {
                                x: 6; y: 5
                                width: parent.width - 12 - (shutBtn.visible ? shutBtn.width : 0)
                                elide: Text.ElideRight
                                raw: card.w.title || card.w.app
                                font.family: Theme.font; font.pixelSize: 13; color: card.w.active ? Theme.c.bright : Theme.c.fg
                            }
                            Block {
                                id: shutBtn
                                visible: cardHover.hovered
                                anchors.right: parent.right
                                anchors.rightMargin: 3
                                y: 2
                                text: "x"; pad: 6
                                onClicked: dock.close(card.w)
                            }
                            Image {
                                visible: status === Image.Ready
                                x: Math.round((parent.width - width) / 2)
                                y: 26 + Math.round((pk.maxH - height) / 2)
                                width: Math.round(card.w.w * card.k); height: Math.round(card.w.h * card.k)
                                source: pk.shots[card.modelData] ? "file://" + pk.dir + "/" + card.modelData + ".png" : ""
                                cache: false
                                asynchronous: true
                                smooth: true
                            }
                        }
                    }
                }
            }
        }
    }
    Timer {
        id: peekShow
        onTriggered: {
            if (!dock.open || !peek.wanted) return;
            peek.active = false;
            peek.key = peek.wanted;
            peek.at = peek.wantedAt;
            peek.active = true;
        }
    }
    Timer { id: peekShut; interval: 300; onTriggered: peek.active = false }

    // right-click menu: its own popup on the inner side of the dock
    LazyLoader {
        id: menu
        property var target: null
        property real at: 0
        active: false
        PopupWindow {
            id: pop
            anchor.window: dock
            anchor.rect.x: dock.popX(implicitWidth, menu.at, 6)
            anchor.rect.y: dock.popY(implicitHeight, menu.at, 6)
            implicitWidth: col.width + 8
            implicitHeight: col.height + 8
            visible: true
            color: "transparent"
            readonly property var it: menu.target
            Rectangle {
                anchors.fill: parent
                radius: 12
                color: Qt.alpha(Theme.c.bg, 0.92)
                border.width: 1
                border.color: Qt.alpha(Theme.c.fg, 0.25)
                HoverHandler { onHoveredChanged: if (!hovered) shut.restart(); else shut.stop() }
                Timer { id: shut; interval: 900; onTriggered: menu.active = false }
                Column {
                    id: col
                    x: 4; y: 4
                    padding: 4
                    spacing: 2
                    Repeater {
                        model: [
                            { t: pop.it.entry ? "new window" : "", f: () => dock.launch(pop.it.entry) },
                            { t: pop.it.pinned ? "unpin" : pop.it.entry ? "pin" : "", f: () => pop.it.pinned ? dock.unpin(pop.it) : dock.pin(pop.it) },
                            { t: pop.it.wins.length ? (pop.it.wins.length > 1 ? "close all" : "close") : "", f: () => pop.it.wins.forEach(w => dock.close(w)) },
                            { t: "edit dock…", f: () => dock.openSettings() },
                        ].filter(o => o.t)
                        Block {
                            required property var modelData
                            width: Math.max(implicitWidth, 120)
                            text: modelData.t
                            onClicked: { modelData.f(); menu.active = false; }
                        }
                    }
                }
            }
        }
    }
}
