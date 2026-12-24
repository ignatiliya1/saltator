// start guide, full screen: language, wallpaper, where the bar and dock go, main apps, the keys to know.
// opens by itself once after a fresh install (~/.local/state/saltator/welcome), later with `saltator welcome`
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

LazyLoader {
    active: Theme.welcomeOpen

PanelWindow {
    id: win

    screen: Quickshell.screens.find(s => s.name === Theme.welcomeOutput) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    // makes room for the settings window ("arrange the monitors"), the wallpaper picker opens over it
    visible: !Theme.settingsOpen
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "saltator-welcome"
    WlrLayershell.keyboardFocus: Theme.open === "wall" ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

    readonly property var titles: ["", "Pick a wallpaper", "Bar and dock", "Your apps", "Keys to know"]
    property int step: 0
    property int dir: 1             // pages come from the right going on, from the left going back
    function go(d) {
        if (!ready || step + d < 0) return;
        if (step + d >= titles.length) { finish(null); return; }
        dir = d;
        step += d;
        if (step === 3 && !sys) sysList.running = true;
        if (step === 4) keyList.running = true;
    }

    // ---- sizes: twice the font on a big screen (Cozette is only sharp at 13, 26, 39...)
    readonly property bool big: height >= 900
    readonly property int fs: big ? 26 : 13
    readonly property real u: big ? 1.6 : 1
    readonly property int bodyW: Math.min(width - 120, big ? 1480 : 1060)

    // ---- in and out: columns grow over the screen, the page comes; at the end the other way round
    property real cover: 0
    property bool ready: false
    property bool closing: false
    property var after: null
    NumberAnimation { id: coverIn; target: win; property: "cover"; from: 0; to: 1; duration: 750; easing.type: Easing.InOutQuad; onFinished: win.ready = true }
    SequentialAnimation {
        id: coverOut
        PauseAnimation { duration: 180 }
        NumberAnimation { target: win; property: "cover"; to: 0; duration: 650; easing.type: Easing.InOutQuad }
        ScriptAction { script: { const f = win.after; Qt.callLater(() => { Theme.welcomeOpen = false; if (f) f(); }); } }
    }
    Component.onCompleted: coverIn.start()
    function finish(then) {
        if (closing) return;
        after = then;
        closing = true;
        ready = false;
        coverIn.stop();
        coverOut.start();
    }

    // ---- wallpapers: a handful out of the folder, "other ones" shuffles
    property var walls: []
    property int page: 0
    property string wallNow: ""
    property string wallBusy: ""
    readonly property int perPage: 8
    readonly property var shownWalls: walls.length ? Array.from({ length: Math.min(perPage, walls.length) }, (_, i) => walls[(page * perPage + i) % walls.length]) : []
    Process {
        running: true
        command: ["sh", "-c", 'saltator thumbs >/dev/null 2>&1; cat "$HOME/.local/state/saltator/source" 2>/dev/null || echo; find -L "$HOME/Pictures/Wallpapers" -maxdepth 1 -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \\) -printf "%f\\t%s\\n" | shuf']
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n");
                win.wallNow = l[0].trim();
                win.walls = l.slice(1).filter(x => x.includes("\t")).map(x => x.split("\t")).map(x => ({ path: Theme.home + "/Pictures/Wallpapers/" + x[0], thumb: Theme.home + "/.cache/saltator/thumbs/" + x[0] + "." + x[1] + ".jpg" }));
            }
        }
    }
    FileView { id: styleFile; path: Theme.home + "/.local/state/saltator/style"; printErrors: false }
    property string wallStyle: styleFile.text().trim() === "original" ? "original" : "duotone"
    Process { id: wallSet; onExited: { win.wallNow = win.wallBusy || win.wallNow; win.wallBusy = ""; } }
    function setWall(path) {
        if (wallSet.running || !path) return;
        wallBusy = path;
        wallSet.command = ["saltator", "theme", path, "--" + wallStyle];
        wallSet.running = true;
    }

    // ---- default apps: the same backend as settings > System
    property var sys: null
    property string err: ""
    readonly property string sysPy: Theme.home + "/.config/saltator/syscfg.py"
    Process {
        id: sysList
        command: ["python3", "-I", win.sysPy, "list"]
        stdout: StdioCollector { onStreamFinished: { try { win.sys = JSON.parse(text); } catch (e) { win.err = "couldn't read the installed apps"; } } }
    }
    Process {
        id: sysSet
        stdout: StdioCollector { onStreamFinished: { try { win.err = JSON.parse(text).error ?? ""; } catch (e) { win.err = "that didn't work"; } sysList.running = true; } }
    }
    function setApp(kind, a) {
        if (sysSet.running) return;
        if (kind === "terminal") Theme.set("terminal", a.cmd);
        if (kind === "files") Theme.set("files_app", a.id);
        sysSet.command = ["python3", "-I", sysPy, "default", kind, a.id];
        sysSet.running = true;
    }

    // ---- keys: whatever they are bound to now
    property var binds: []
    Process {
        id: keyList
        command: ["python3", "-I", Theme.home + "/.config/saltator/binds.py", "list"]
        stdout: StdioCollector { onStreamFinished: { try { win.binds = JSON.parse(text).binds ?? []; } catch (e) {} } }
    }
    readonly property var keys: [
        ["spawn saltator launcher", "open apps, search, calculate"], ["spawn saltator term|spawn foot", "terminal"],
        ["spawn saltator overview|overview-toggle", "see every workspace and window"], ["window-close", "close the window"],
        ["window-toggle-floating", "float a window, or tile it again"], ["spawn saltator panel", "sound, wifi, bluetooth, power"],
        ["spawn saltator settings", "settings"], ["spawn saltator wall", "change the wallpaper"], ["spawn saltator capture", "screenshot or record"],
        ["cheatsheet-toggle", "every other key"],
    ].map(k => ({ what: k[1], key: k[0].split("|").map(a => binds.find(b => b.action === a && b.key)?.key).find(x => x) ?? "" })).filter(k => k.key)

    // ---- pieces
    component Line: GradText { font.family: Theme.font; font.pixelSize: win.fs; color: Theme.c.fg; wrapMode: Text.WordWrap }
    component Btn: Rectangle {
        id: btn
        property string text
        property bool on: false
        property bool dimmed: false
        property bool trText: true
        signal clicked()
        implicitWidth: btnText.implicitWidth + 28 * win.u
        implicitHeight: btnText.implicitHeight + 14 * win.u
        color: on ? Theme.c.fg : Theme.c.bg_alt
        border.width: 2
        border.color: btnArea.containsMouse ? Theme.c.bright : color
        scale: btnArea.pressed ? 0.94 : 1
        Behavior on scale { NumberAnimation { duration: 90 } }
        Behavior on color { ColorAnimation { duration: 160 } }
        Line { id: btnText; anchors.centerIn: parent; wrapMode: Text.NoWrap; raw: btn.text; tr: btn.trText; color: btn.on ? Theme.c.bg : btn.dimmed ? Theme.c.dim : Theme.c.fg }
        MouseArea { id: btnArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: btn.clicked() }
    }
    // one page: slides in while the last one slides out
    component Stage: Item {
        id: stg
        property int index
        readonly property bool shown: win.ready && win.step === index
        property real t: 0
        anchors.fill: parent
        visible: t > 0.01
        enabled: shown
        opacity: t
        transform: Translate { x: (1 - stg.t) * 90 * win.u * (stg.shown ? win.dir : -win.dir) }
        onShownChanged: { move.stop(); move.start(); }
        SequentialAnimation {
            id: move
            PauseAnimation { duration: stg.shown ? 140 : 0 }
            NumberAnimation { target: stg; property: "t"; to: stg.shown ? 1 : 0; duration: stg.shown ? 260 : 140; easing.type: Easing.OutCubic }
        }
    }
    // comes up a moment after the page does; `order` = its turn
    component Rise: Item {
        id: rise
        property int order: 0
        property bool shown: parent?.risen ?? false
        property real t: 0
        implicitWidth: childrenRect.width
        implicitHeight: childrenRect.height
        opacity: Math.min(1, t)
        transform: Translate { y: (1 - rise.t) * 34 }
        onShownChanged: { up.stop(); if (shown) up.start(); else t = 0; }
        Component.onCompleted: if (shown) up.start()
        SequentialAnimation {
            id: up
            PauseAnimation { duration: 200 + rise.order * 70 }
            NumberAnimation { target: rise; property: "t"; from: 0; to: 1; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
        }
    }
    // bar or dock in the little screen: leaves one edge, comes in on the other
    component Strip: Item {
        id: strip
        property string pos
        property string at: pos
        property var parts: [[0, 1]]    // [start, length] along it
        property int thick: 10
        property int len: 100
        property int inset: 4
        property real t: 1
        readonly property bool up: at === "left" || at === "right"
        readonly property real off: (1 - t) * (thick + inset + 6)
        width: up ? thick : len
        height: up ? len : thick
        x: at === "left" ? inset - off : at === "right" ? parent.width - thick - inset + off : (parent.width - width) / 2
        y: at === "top" ? inset - off : at === "bottom" ? parent.height - thick - inset + off : (parent.height - height) / 2
        onPosChanged: swap.restart()
        SequentialAnimation {
            id: swap
            NumberAnimation { target: strip; property: "t"; to: 0; duration: 150; easing.type: Easing.InQuad }
            ScriptAction { script: strip.at = strip.pos }
            NumberAnimation { target: strip; property: "t"; to: 1; duration: 260; easing.type: Easing.OutBack }
        }
        Repeater {
            model: strip.parts
            Rectangle {
                required property var modelData
                x: strip.up ? 0 : modelData[0] * strip.len
                y: strip.up ? modelData[0] * strip.len : 0
                width: strip.up ? strip.thick : modelData[1] * strip.len
                height: strip.up ? modelData[1] * strip.len : strip.thick
                color: Theme.c.fg
            }
        }
    }

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: win.finish(null)
        Keys.onReturnPressed: win.go(1)
        Keys.onEnterPressed: win.go(1)
        Keys.onRightPressed: win.go(1)
        Keys.onLeftPressed: win.go(-1)
        MouseArea { anchors.fill: parent }

        // ---- background
        Repeater {
            model: 16
            Rectangle {
                required property int index
                readonly property real part: Math.max(0, Math.min(1, win.cover * 1.9 - index / 16 * 0.9))
                x: Math.floor(index * win.width / 16)
                width: Math.floor((index + 1) * win.width / 16) - x
                height: Math.ceil(win.height * part)
                y: win.closing ? 0 : win.height - height
                color: Theme.c.bg
                Behavior on color { ColorAnimation { duration: 500 } }
            }
        }
        // the wallpaper shines through; a new one fades in over the old one
        Item {
            anchors.fill: parent
            Repeater {
                id: pics
                model: 2
                property int front: 0
                Image {
                    id: photo
                    required property int index
                    property bool above: pics.front === index
                    anchors.fill: parent
                    sourceSize.width: Math.min(1280, win.width)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    z: above ? 1 : 0
                    opacity: win.ready && above && status === Image.Ready ? 0.22 : 0
                    Behavior on opacity { NumberAnimation { duration: 600 } }
                }
            }
        }
        function photoNow() {
            const next = pics.front ? 0 : 1;
            pics.itemAt(next).source = "file://" + Theme.home + "/.local/state/saltator/wall.png?" + Theme.wallRev;
            pics.front = next;
        }
        Component.onCompleted: photoNow()
        Connections { target: Theme; function onWallRevChanged() { back.photoNow(); } }
        id: back

        // pixels drifting up
        Item {
            anchors.fill: parent
            opacity: win.ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 300 } }
            property int tick: 0
            id: dust
            Timer { interval: 50; repeat: true; running: win.ready && win.visible; onTriggered: dust.tick++ }
            Repeater {
                model: 22
                Rectangle {
                    required property int index
                    readonly property real seed: (index * 0.618034) % 1
                    readonly property real speed: 0.6 + ((index * 0.37) % 1) * 1.6
                    readonly property int px: (index % 3 + 1) * 4
                    width: px; height: px
                    x: Math.round(seed * win.width + Math.sin(dust.tick / 40 + index) * 18)
                    y: Math.round(win.height + 20 - (dust.tick * speed + ((index * 0.271) % 1) * (win.height + 40)) % (win.height + 40))
                    color: Theme.c.fg
                    opacity: 0.12 + (index % 4) * 0.07
                }
            }
        }

        // ---- progress along the top
        Row {
            id: progress
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(28 * win.u)
            spacing: 6
            opacity: win.ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Repeater {
                model: win.titles.length
                Rectangle {
                    required property int index
                    width: Math.round(70 * win.u); height: Math.round(4 * win.u)
                    color: Theme.c.bg_alt
                    Rectangle {
                        height: parent.height
                        width: index <= win.step ? parent.width : 0
                        color: Theme.c.fg
                        Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }

        Item {
            id: body
            width: win.bodyW
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(64 * win.u)
            height: parent.height - y - Math.round(84 * win.u)

            // the title types itself
            GradText {
                id: title
                property string full: win.ready ? Theme.tr(win.titles[win.step]) : ""
                property int n: 0
                onFullChanged: { n = 0; typing.restart(); }
                Timer { id: typing; interval: 32; repeat: true; onTriggered: if (++title.n >= title.full.length) stop() }
                raw: full.slice(0, n) + (typing.running ? "█" : ""); tr: false
                font.family: Theme.font; font.pixelSize: win.big ? 52 : 39; font.bold: true; color: Theme.c.bright
            }

            Item {
                id: sheet
                y: Math.round((win.big ? 96 : 68))
                width: parent.width
                height: parent.height - y

                // ---- hello: the name hops in
                Stage {
                    index: 0
                    y: -sheet.y
                    Column {
                        id: hello
                        readonly property bool risen: parent.shown
                        anchors.centerIn: parent
                        spacing: Math.round(24 * win.u)
                        Row {
                            id: hop
                            anchors.horizontalCenter: parent.horizontalCenter
                            Repeater {
                                model: "saltator".split("")
                                Text {
                                    id: letter
                                    required property string modelData
                                    required property int index
                                    property real up: 0
                                    property real seen: 0
                                    text: modelData
                                    opacity: seen
                                    font.family: Theme.font; font.pixelSize: win.big ? 156 : 91; font.bold: true
                                    color: Theme.shade(Theme.c.fg, index / 7)
                                    transform: Translate { y: -letter.up }
                                    SequentialAnimation {
                                        running: hello.risen
                                        PauseAnimation { duration: 90 * letter.index }
                                        ParallelAnimation {
                                            NumberAnimation { target: letter; property: "seen"; to: 1; duration: 120 }
                                            NumberAnimation { target: letter; property: "up"; from: 260; to: 0; duration: 700; easing.type: Easing.OutBounce }
                                        }
                                        // then a wave now and then
                                        SequentialAnimation {
                                            loops: Animation.Infinite
                                            PauseAnimation { duration: 2600 }
                                            NumberAnimation { target: letter; property: "up"; to: 34 * win.u; duration: 170; easing.type: Easing.OutQuad }
                                            NumberAnimation { target: letter; property: "up"; to: 0; duration: 380; easing.type: Easing.OutBounce }
                                            PauseAnimation { duration: 400 }
                                        }
                                    }
                                }
                            }
                        }
                        Rise {
                            order: 9; shown: hello.risen
                            anchors.horizontalCenter: parent.horizontalCenter
                            Line { width: Math.min(implicitWidth, win.bodyW); horizontalAlignment: Text.AlignHCenter; raw: "a few quick choices and your desktop is ready." }
                        }
                        Row {
                            readonly property bool risen: hello.risen
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: Math.round(12 * win.u)
                            Repeater {
                                model: [["en", "English"], ["ru", "Русский"]]
                                Rise {
                                    required property var modelData
                                    required property int index
                                    order: 12 + index * 2; shown: hello.risen
                                    Btn { width: Math.round(190 * win.u); height: Math.round(52 * win.u); text: modelData[1]; trText: false; on: Theme.lang === modelData[0]; onClicked: Theme.set("lang", modelData[0]) }
                                }
                            }
                        }
                    }
                }

                // ---- wallpaper
                Stage {
                    id: s1
                    index: 1
                    Column {
                        y: Math.max(0, Math.round((sheet.height - height) * 0.4))
                        width: parent.width
                        spacing: Math.round(16 * win.u)
                        Line { width: parent.width; raw: win.walls.length ? "the colors of everything, apps too, come from it." : "put pictures into ~/Pictures/Wallpapers and they show up here and in the picker (Mod+Shift+W)." }
                        Grid {
                            id: wallGrid
                            columns: 4
                            spacing: Math.round(10 * win.u)
                            // two rows have to fit too
                            readonly property int cw: Math.min(Math.floor((sheet.width - 3 * spacing) / 4), Math.floor((sheet.height - 130 * win.u) / 2 * 16 / 9))
                            Repeater {
                                model: win.shownWalls
                                Rise {
                                    id: wallBox
                                    required property var modelData
                                    required property int index
                                    order: index; shown: s1.shown
                                    width: wallGrid.cw; height: Math.round(wallGrid.cw * 9 / 16)
                                    readonly property bool busy: win.wallBusy === modelData.path
                                    Rectangle {
                                        anchors.fill: parent
                                        color: win.wallNow === wallBox.modelData.path ? Theme.c.fg : Theme.c.bg_alt
                                        scale: wallArea.containsMouse ? 1.05 : 1
                                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                        Image {
                                            anchors.fill: parent
                                            anchors.margins: 4
                                            source: "file://" + wallBox.modelData.thumb.split("/").map(encodeURIComponent).join("/")
                                            sourceSize.width: 480
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                        }
                                        // being painted: blocks run along the bottom
                                        Rectangle {
                                            visible: wallBox.busy
                                            anchors.fill: parent; anchors.margins: 4
                                            color: Qt.alpha(Theme.c.bg, 0.65)
                                            clip: true
                                            Line { anchors.centerIn: parent; raw: "painting..."; color: Theme.c.bright }
                                            Row {
                                                anchors.bottom: parent.bottom
                                                spacing: 3
                                                Repeater {
                                                    model: 24
                                                    Rectangle { required property int index; width: wallGrid.cw / 24 - 3; height: 8; color: Theme.c.fg; opacity: (dust.tick - index + 240) % 12 < 5 ? 1 : 0.2 }
                                                }
                                            }
                                        }
                                        MouseArea { id: wallArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: win.setWall(wallBox.modelData.path) }
                                    }
                                }
                            }
                        }
                        Rise {
                            visible: win.walls.length > 0
                            order: 9; shown: s1.shown
                            Row {
                                spacing: Math.round(8 * win.u)
                                Btn { text: "other ones"; visible: win.walls.length > win.perPage; onClicked: win.page++ }
                                Btn { text: "all of them"; onClicked: Theme.toggle("wall", win.screen.name) }
                                Item { width: Math.round(24 * win.u); height: 1 }
                                Btn { text: "two colors"; on: win.wallStyle === "duotone"; onClicked: { win.wallStyle = "duotone"; win.setWall(win.wallNow); } }
                                Btn { text: "as it is"; on: win.wallStyle === "original"; onClicked: { win.wallStyle = "original"; win.setWall(win.wallNow); } }
                            }
                        }
                    }
                }

                // ---- bar and dock: a little screen that shows it
                Stage {
                    id: s2
                    index: 2
                    Rise {
                        id: mockBox
                        order: 0; shown: s2.shown
                        width: Math.round(sheet.width * 0.5); height: Math.round(width * 9 / 16)
                        y: Math.max(0, Math.round((sheet.height - height) / 2) - 20)
                        Rectangle {
                            id: mock
                            anchors.fill: parent
                            color: Theme.c.outer
                            border.width: 3; border.color: Theme.c.fg
                            Item {
                                id: glass
                                anchors.fill: parent
                                anchors.margins: 6
                                clip: true
                                readonly property int side: Math.round(width * 0.03)
                                function room(p) { return side * (Theme.barPos === p ? 2 : 1) + (Theme.dockPos === p && dockMock.visible ? side * 1.7 : 0); }
                                Image { anchors.fill: parent; source: "file://" + Theme.home + "/.local/state/saltator/wall.png?" + Theme.wallRev; sourceSize.width: 720; fillMode: Image.PreserveAspectCrop; asynchronous: true; opacity: 0.7 }
                                // two windows move out of the way
                                Repeater {
                                    model: 2
                                    Rectangle {
                                        id: fake
                                        required property int index
                                        readonly property real w0: (glass.width - glass.room("left") - glass.room("right") - glass.side) / 2
                                        x: glass.room("left") + index * (w0 + glass.side)
                                        y: glass.room("top")
                                        width: w0
                                        height: glass.height - glass.room("top") - glass.room("bottom")
                                        Behavior on x { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                                        Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                                        Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                                        Behavior on height { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                                        color: Theme.c.bg
                                        border.width: 2; border.color: Theme.c.mid
                                        Column {
                                            x: 12; y: 12; spacing: 7
                                            Repeater { model: [0.7, 0.45, 0.6, 0.3]; Rectangle { required property real modelData; width: (fake.width - 24) * modelData; height: 5; color: Theme.c.bg_alt } }
                                        }
                                    }
                                }
                                Strip {
                                    pos: Theme.barPos
                                    readonly property bool sideways: at === "left" || at === "right"
                                    thick: glass.side; inset: Theme.barStyle === "strip" ? 0 : 4
                                    len: (sideways ? glass.height : glass.width) * (({ narrow: 0.45, full: 1 })[Theme.settings.bar_width] ?? 0.62)
                                    parts: Theme.barStyle === "islands" ? [[0, 0.25], [0.4, 0.2], [0.75, 0.25]]
                                        : Theme.barStyle === "pills" ? [[0, 0.1], [0.12, 0.13], [0.4, 0.09], [0.51, 0.09], [0.74, 0.07], [0.83, 0.07], [0.92, 0.08]] : [[0, 1]]
                                }
                                Strip {
                                    id: dockMock
                                    readonly property bool on: (Theme.settings.dock ?? "auto") !== "off"
                                    pos: Theme.dockPos
                                    visible: opacity > 0.01
                                    opacity: on ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: 200 } }
                                    thick: glass.side * 1.3
                                    len: thick * 7
                                    inset: Theme.barPos === at ? glass.side + 10 : 6
                                    parts: [0, 1, 2, 3, 4].map(i => [i * 0.205, 0.17])
                                }
                            }
                        }
                    }
                    Column {
                        x: mockBox.width + Math.round(40 * win.u)
                        width: sheet.width - x
                        anchors.verticalCenter: mockBox.verticalCenter
                        spacing: Math.round(10 * win.u)
                        Repeater {
                            model: [
                                { t: "The bar", o: ["bottom", "top", "left", "right"], now: () => Theme.barPos, set: v => Theme.set("bar_position", v) },
                                { t: "", o: ["strip", "islands", "pills", "chips"], now: () => Theme.barStyle, set: v => Theme.set("bar_style", v) },
                                { t: "The dock, for your favorite apps", o: ["bottom", "top", "left", "right"], now: () => (Theme.settings.dock ?? "auto") === "off" ? "" : Theme.dockPos,
                                    set: v => Theme.setAll({ dock_position: v, dock: (Theme.settings.dock ?? "auto") === "off" ? "auto" : Theme.settings.dock ?? "auto" }) },
                                { t: "", o: ["auto", "always", "off"], n: ["on an empty screen", "always", "no dock"], now: () => Theme.settings.dock ?? "auto", set: v => Theme.set("dock", v) },
                            ]
                            Rise {
                                id: group
                                required property var modelData
                                required property int index
                                order: 2 + index * 2; shown: s2.shown
                                width: parent.width
                                implicitHeight: groupCol.implicitHeight
                                Column {
                                    id: groupCol
                                    width: parent.width
                                    spacing: Math.round(8 * win.u)
                                    Line { visible: !!group.modelData.t; width: parent.width; topPadding: group.index ? Math.round(14 * win.u) : 0; raw: group.modelData.t; color: Theme.c.mid }
                                    Flow {
                                        width: parent.width
                                        spacing: Math.round(6 * win.u)
                                        Repeater {
                                            model: group.modelData.o.length
                                            Btn {
                                                required property int index
                                                text: (group.modelData.n ?? group.modelData.o)[index]
                                                on: group.modelData.now() === group.modelData.o[index]
                                                onClicked: group.modelData.set(group.modelData.o[index])
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Rise {
                            visible: Quickshell.screens.length > 1 && Theme.compositor === "umbriel"
                            order: 11; shown: s2.shown
                            Btn { text: "arrange the monitors..."; dimmed: true; onClicked: { Theme.settingsPage = "monitors"; Theme.settingsOpen = true; } }
                        }
                    }
                }

                // ---- apps
                Stage {
                    id: s3
                    index: 3
                    Column {
                        y: Math.max(0, Math.round((sheet.height - height) * 0.4))
                        width: parent.width
                        spacing: Math.round(14 * win.u)
                        Line { width: parent.width; raw: win.err || (win.sys ? "what opens when you click a link or a folder, or press its key." : "looking at what's installed..."); color: win.err ? Theme.c.bright : Theme.c.fg }
                        Repeater {
                            model: win.sys ? [["browser", "Browser"], ["terminal", "Terminal"], ["files", "File manager"], ["text", "Text files"], ["music", "Music"]] : []
                            Rise {
                                id: kind
                                required property var modelData
                                required property int index
                                readonly property var info: win.sys?.defaults?.[modelData[0]] ?? ({ cur: "", apps: [] })
                                order: index * 2; shown: s3.shown
                                visible: info.apps.length > 0
                                width: sheet.width
                                implicitHeight: Math.max(kindName.height, choices.height)
                                Line { id: kindName; width: Math.round(150 * win.u); height: Math.round(14 * win.u) + win.fs * 1.2; verticalAlignment: Text.AlignVCenter; raw: kind.modelData[1]; color: Theme.c.mid }
                                Flow {
                                    id: choices
                                    x: kindName.width
                                    width: parent.width - x
                                    spacing: Math.round(6 * win.u)
                                    Repeater {
                                        // keeps its place when picked; the current one is always among them
                                        model: { const a = kind.info.apps, f = a.slice(0, 5); const c = a.find(x => x.id === kind.info.cur); return c && !f.includes(c) ? [c].concat(f.slice(0, 4)) : f; }
                                        Btn { required property var modelData; text: modelData.name; trText: false; on: modelData.id === kind.info.cur; onClicked: win.setApp(kind.modelData[0], modelData) }
                                    }
                                }
                            }
                        }
                    }
                }

                // ---- keys: one row after the other gets pressed
                Stage {
                    id: s4
                    index: 4
                    Column {
                        y: Math.max(0, Math.round((sheet.height - height) * 0.4))
                        width: parent.width
                        spacing: Math.round(9 * win.u)
                        Line { width: parent.width; bottomPadding: 6; raw: "Mod is the key with the Windows logo. everything here can be changed in the settings." }
                        Repeater {
                            model: win.keys
                            Rise {
                                id: keyRow
                                required property var modelData
                                required property int index
                                readonly property bool lit: s4.shown && Math.floor(dust.tick / 16) % Math.max(1, win.keys.length) === index
                                order: index; shown: s4.shown
                                width: sheet.width
                                implicitHeight: caps.height
                                Row {
                                    id: caps
                                    spacing: Math.round(5 * win.u)
                                    Repeater {
                                        model: keyRow.modelData.key.split("+")
                                        Item {
                                            id: cap
                                            required property string modelData
                                            width: capText.implicitWidth + Math.round(18 * win.u); height: win.fs + Math.round(13 * win.u)
                                            Rectangle { y: 4; width: parent.width; height: parent.height - 4; color: Theme.c.mid }
                                            Rectangle {
                                                y: keyRow.lit ? 4 : 0
                                                width: parent.width; height: parent.height - 4
                                                color: keyRow.lit ? Theme.c.fg : Theme.c.bg_alt
                                                Behavior on y { NumberAnimation { duration: 90 } }
                                                Behavior on color { ColorAnimation { duration: 120 } }
                                                Line { id: capText; anchors.centerIn: parent; wrapMode: Text.NoWrap; tr: false; raw: ({ Comma: ",", Slash: "/", Backspace: "⌫", Escape: "Esc" })[cap.modelData] ?? cap.modelData; color: keyRow.lit ? Theme.c.bg : Theme.c.bright }
                                            }
                                        }
                                    }
                                }
                                Line { x: Math.round(230 * win.u); height: caps.height; verticalAlignment: Text.AlignVCenter; raw: keyRow.modelData.what; color: keyRow.lit ? Theme.c.bright : Theme.c.fg }
                            }
                        }
                    }
                }
            }
        }

        // ---- on, back, out
        Item {
            width: win.bodyW
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(30 * win.u)
            height: nextBtn.height
            opacity: win.ready ? 1 : 0
            enabled: win.ready
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Btn { visible: win.step < win.titles.length - 1; text: "skip"; dimmed: true; onClicked: win.finish(null) }
            Btn { visible: win.step === win.titles.length - 1; text: "open the settings"; onClicked: win.finish(() => { Theme.settingsPage = "bar"; Theme.settingsOpen = true; }) }
            Row {
                anchors.right: parent.right
                spacing: Math.round(8 * win.u)
                Btn { text: "back"; visible: win.step > 0; onClicked: win.go(-1) }
                Btn { id: nextBtn; text: win.step === 0 ? "let's go" : win.step === win.titles.length - 1 ? "done" : "next"; on: true; onClicked: win.go(1) }
            }
        }
    }
}
}
