// what's new: opens once after an update, later with `saltator news` or settings > About.
// the text is changelog.json (newest first); ~/.local/state/saltator/news_seen = the last version it was closed on
// (the installer writes it on a fresh install, those get the start guide instead)
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: news

    property var log: []
    property var shown: []          // the versions this window tells about
    readonly property string latest: log[0]?.version ?? ""
    readonly property string seenPath: Theme.home + "/.local/state/saltator/news_seen"

    // is version a newer than b; 0.1.11-hotfix comes after 0.1.11 and before 0.1.12
    function newer(a, b) {
        const nums = v => v.split(/[.-]/).map(p => /^\d+$/.test(p) ? Number(p) : 1), x = nums(a), y = nums(b);
        for (let i = 0; i < Math.max(x.length, y.length); i++)
            if ((x[i] || 0) !== (y[i] || 0)) return (x[i] || 0) > (y[i] || 0);
        return false;
    }
    function close() {
        Theme.newsOpen = false;
        if (latest) Quickshell.execDetached(["sh", "-c", 'mkdir -p "${1%/*}" && printf "%s\\n" "$2" >"$1"', "sh", seenPath, latest]);
    }
    readonly property bool asked: Theme.newsOpen
    onAskedChanged: if (asked && !shown.length) shown = log.slice(0, 1)

    Process {
        running: true
        command: ["sh", "-c", 'cat "$1" 2>/dev/null || echo; echo ---; cat "$2"', "sh", news.seenPath, Theme.home + "/.config/saltator/bar/changelog.json"]
        stdout: StdioCollector {
            onStreamFinished: {
                const cut = text.indexOf("---\n"), seen = text.slice(0, cut).trim();
                try { news.log = JSON.parse(text.slice(cut + 4)); } catch (e) { return; }
                // no file: an update from before there was a changelog, tell about the newest version only
                const fresh = seen ? news.log.filter(v => news.newer(v.version, seen)) : news.log.slice(0, 1);
                news.shown = fresh.length ? fresh : news.log.slice(0, 1);
                if (fresh.length) wait.start();
            }
        }
    }
    // not on top of the start guide or a game: after them
    Timer {
        id: wait
        interval: 1500
        repeat: true
        onTriggered: if (!Theme.welcomeOpen && !Theme.gameMode && !Theme.settingsOpen) { stop(); Theme.newsOpen = true; }
    }

    LazyLoader {
        active: Theme.newsOpen && news.shown.length > 0

        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => s.name === Theme.newsOutput) ?? Quickshell.screens[0]
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: Math.min(660, (screen?.width ?? 1280) - 40)
            implicitHeight: Math.min(head.height + list.height + foot.height + 84, (screen?.height ?? 720) - 80)
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "saltator-news"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

            Rectangle {
                anchors.fill: parent
                color: Theme.c.bg
                radius: Theme.round
                border.width: 2
                border.color: Theme.line
                focus: true
                Keys.onReturnPressed: news.close()
                Keys.onEnterPressed: news.close()
                Keys.onEscapePressed: news.close()
                Keys.onDownPressed: flick.contentY = Math.min(Math.max(0, flick.contentHeight - flick.height), flick.contentY + 60)
                Keys.onUpPressed: flick.contentY = Math.max(0, flick.contentY - 60)

                Column {
                    id: head
                    x: 24; y: 22
                    width: parent.width - 48
                    spacing: 6
                    GradText {
                        raw: "saltator " + news.latest.replace("-", " ").toUpperCase(); tr: false
                        font.family: Theme.font; font.pixelSize: 26; color: Theme.c.bright
                    }
                    GradText {
                        raw: Theme.ru ? "Что нового" : "What's new"; tr: false
                        font.family: Theme.font; font.pixelSize: 13; color: Theme.c.dim
                    }
                }

                Flickable {
                    id: flick
                    x: 24
                    y: head.y + head.height + 18
                    width: parent.width - 48
                    height: parent.height - y - foot.height - 40
                    contentHeight: list.height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: list
                        width: flick.width - 12
                        spacing: 16
                        Repeater {
                            model: news.shown
                            Column {
                                id: ver
                                required property var modelData
                                width: list.width
                                spacing: 14
                                GradText {
                                    visible: news.shown.length > 1
                                    raw: ver.modelData.version.replace("-", " ").toUpperCase(); tr: false
                                    font.family: Theme.font; font.pixelSize: 13; font.bold: true; color: Theme.c.bright
                                }
                                Repeater {
                                    model: ver.modelData.groups
                                    Column {
                                        id: grp
                                        required property var modelData
                                        width: ver.width
                                        spacing: 7
                                        GradText {
                                            raw: Theme.ru ? grp.modelData.ru : grp.modelData.en; tr: false
                                            font.family: Theme.font; font.pixelSize: 13; font.bold: true; color: Theme.c.bright
                                        }
                                        Repeater {
                                            model: grp.modelData.items
                                            Item {
                                                id: entry
                                                required property var modelData
                                                width: grp.width
                                                height: words.height
                                                Rectangle { x: 2; y: 5; width: 5; height: 5; radius: Theme.round ? 3 : 0; color: Theme.c.fg }
                                                GradText {
                                                    id: words
                                                    x: 18
                                                    width: parent.width - x
                                                    raw: Theme.ru ? entry.modelData.ru : entry.modelData.en; tr: false
                                                    wrapMode: Text.WordWrap
                                                    font.family: Theme.font; font.pixelSize: 13; color: Theme.c.fg
                                                }
                                            }
                                        }
                                    }
                                }
                                Repeater {
                                    model: ver.modelData.thanks ?? []
                                    GradText {
                                        required property var modelData
                                        width: ver.width
                                        raw: (Theme.ru ? "Спасибо: " : "Thanks to ") + modelData.name + (Theme.ru ? ", " + modelData.ru : ", who " + modelData.en); tr: false
                                        wrapMode: Text.WordWrap
                                        font.family: Theme.font; font.pixelSize: 13; color: Theme.c.bright
                                    }
                                }
                            }
                        }
                    }
                }
                Rectangle {
                    visible: flick.contentHeight > flick.height + 1
                    x: parent.width - 16; width: 4
                    y: flick.y + flick.height * flick.visibleArea.yPosition
                    height: flick.height * flick.visibleArea.heightRatio
                    radius: Theme.round ? 2 : 0
                    color: Theme.c.dim
                }

                Row {
                    id: foot
                    x: 24
                    y: parent.height - height - 20
                    spacing: 8
                    Block { text: Theme.ru ? "понятно" : "got it"; on: true; pad: 14; onClicked: news.close() }
                    Block { text: Theme.ru ? "на GitHub" : "on GitHub"; pad: 14; onClicked: { Quickshell.execDetached(["xdg-open", "https://github.com/ignatiliya1/saltator/releases/tag/v" + news.latest]); news.close(); } }
                }
            }
        }
    }
}
