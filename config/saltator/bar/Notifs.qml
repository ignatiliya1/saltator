// notification daemon (replaces swaync while saltator runs): keeps history, feeds the popups and the center
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Singleton {
    id: notifs

    readonly property var list: server.trackedNotifications.values   // oldest first
    property var popups: []      // newest first, shown on the focused output
    property int unread: 0
    property var times: ({})     // id -> arrival ms, for "5m ago"
    // not looked at yet (dock badges): the center, or going to the app, clears them
    property var freshIds: ({})
    readonly property var fresh: list.filter(n => n && freshIds[n.id])
    function markSeen(match) {
        const f = {};
        for (const n of fresh) if (match && !match(n)) f[n.id] = true;
        freshIds = f;
    }
    readonly property bool dnd: !!Theme.settings.dnd
    // game mode: popups wait (settings game_quiet), afterwards one line says how many came
    readonly property bool gaming: Theme.gameMode && Theme.settings.game_quiet !== false
    property int missed: 0
    onGamingChanged: {
        if (gaming) { missed = 0; popups = []; }
        else if (missed > 0) {
            Quickshell.execDetached(["notify-send", "-e", "-a", "saltator", Theme.tr("while you played"), Theme.tr("notifications") + ": " + missed]);
            missed = 0;
        }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date now: clock.date

    function ago(n) {
        const s = Math.max(0, (now.getTime() - (times[n.id] ?? now.getTime())) / 1000);
        return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + "m" : s < 86400 ? Math.floor(s / 3600) + "h" : Math.floor(s / 86400) + "d";
    }

    // Discord private messages and calls for the desktop widget, newest first: { name, app, call, group, ringing, count, at, pic, note }.
    // Names only, in memory only: the message text is never kept. Server messages are titled "name (#channel, ...)"
    property var dms: []
    // the picture in a notification lives as long as the notification: hold on to those in the list
    property var held: []
    onDmsChanged: {
        const keep = dms.map(d => d.note).filter(n => n);
        for (const n of keep) if (!held.includes(n)) n.Retainable.lock();
        for (const n of held) if (n && !keep.includes(n)) n.Retainable.unlock();
        held = keep;
    }
    readonly property int ringMax: 60000
    function agoMs(t) {
        const s = Math.max(0, (now.getTime() - t) / 1000);
        return s < 60 ? "now" : s < 3600 ? Math.floor(s / 60) + "m" : s < 86400 ? Math.floor(s / 3600) + "h" : Math.floor(s / 86400) + "d";
    }
    function noteDm(n) {
        const from = (n.appName || "") + " " + (n.desktopEntry || "");
        const app = /yapfast/i.test(from) ? "yapfast" : /discord|vesktop/i.test(from) ? "discord" : "";
        if (!app) return;
        // Discord wraps each part of a title in invisible isolates (U+2068/9). A server message is titled
        // "name (#channel, category)": two parts in the brackets, or one that starts with #
        const plain = s => String(s || "").replace(/[\u2066-\u2069\u200e\u200f]/g, "").trim();
        const raw = String(n.summary || "").trim(), body = plain(n.body);
        let title = plain(raw);
        // Yapfast: "name", "name in group", "name in #channel (server)"; its update notices are titled "Yapfast ..."
        const yap = app === "yapfast", place = yap ? title.match(/^(.+?) in (.+)$/) : null;
        if (yap && /^yapfast\b/i.test(title)) return;
        const server = yap ? / in #.* \(.*\)$/.test(title) : /\(#/.test(title) || /\(\u2068[^\u2069]*\u2069, \u2068[^\u2069]*\u2069\)$/.test(raw);
        // a group chat has one part: "name (group)"
        const group = !server && yap ? !!place || / is calling$/.test(body) : !server && / \(\u2068[^\u2069]*\u2069\)$/.test(raw);
        if (!title || server) return;
        // the same look as Discord's own
        if (place) title = place[1] + " (" + place[2] + ")";
        // the whole text has to match: "started a call that lasted ..." is over, and people type about calls
        const call = /^(incoming (video |voice )?call|.{1,40} started a (video |voice )?call)\W*$/i.test(body) || yap && /^.{1,40} is calling$/.test(body);
        const same = dms.find(d => d.name === title && d.call === call);
        const at = Date.now();
        // both clients open: the second one's copy of the same message
        if (same && same.app !== app && at - same.at < 5000) return;
        // a call rings until Discord closes its notification (or ringMax)
        if (call) n.closed.connect(() => notifs.endRing(d => d.at === at));
        dms = [{ name: title, app: app, call: call, group: group, ringing: call, count: (same?.count ?? 0) + 1, at: at, pic: String(n.image || ""), note: n }].concat(dms.filter(d => d !== same)).slice(0, 8);
    }
    function endRing(match) {
        if (dms.some(d => d.ringing && match(d)))
            dms = dms.map(d => d.ringing && match(d) ? Object.assign({}, d, { ringing: false }) : d);
    }
    Timer {
        interval: 1000; repeat: true
        running: notifs.dms.some(d => d.ringing)
        onTriggered: notifs.endRing(d => Date.now() - d.at > notifs.ringMax)
    }

    // popup timed out / clicked away: transient ones leave, the rest stay in history
    function hide(n) {
        popups = popups.filter(p => p && p !== n);
        if (n && n.transient) n.expire();
    }
    function dismiss(n) {
        popups = popups.filter(p => p && p !== n);
        n.dismiss();
    }
    function clear() {
        popups = [];
        for (const n of list.slice()) n.dismiss();
        unread = 0;
    }
    function toggleDnd() { Theme.set("dnd", !dnd); }

    // DND also silences messaging apps (not during their calls) and event sounds: dndmute.py runs while it's on
    readonly property bool muteSounds: dnd && Theme.settings.dnd_mute !== false
    Process {
        running: notifs.muteSounds
        command: ["python3", "-I", Theme.home + "/.config/saltator/dndmute.py"]
    }
    // a bar that was killed during DND can leave apps muted: give them back their sound on start
    Process {
        running: !notifs.muteSounds
        command: ["python3", "-I", Theme.home + "/.config/saltator/dndmute.py", "--undo"]
    }

    // click on a card: run its default action if it has one
    function activate(n) {
        const def = n.actions.find(a => a.identifier === "default");
        const resident = n.resident;
        if (def) def.invoke();
        if (!resident) dismiss(n); else hide(n);
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        actionsSupported: true
        imageSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true

        onNotification: n => {
            n.tracked = true;
            Theme.bump("notifs", 1, 500, "notifs500");
            const t = Object.assign({}, notifs.times);
            t[n.id] = Date.now();
            notifs.times = t;
            notifs.unread++;
            notifs.freshIds = Object.assign({}, notifs.freshIds, { [n.id]: true });
            // carried over a shell reload: already seen, don't list or ring again
            if (!n.lastGeneration) notifs.noteDm(n);
            n.closed.connect(() => { notifs.popups = notifs.popups.filter(p => p && p !== n); });
            if (notifs.gaming && !notifs.dnd && n.urgency !== NotificationUrgency.Critical) notifs.missed++;
            if (!notifs.dnd && !notifs.gaming || n.urgency === NotificationUrgency.Critical)
                notifs.popups = [n].concat(notifs.popups.filter(p => p && p.id !== n.id)).slice(0, 5);
        }
    }
}
