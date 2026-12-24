// now playing looks: cover (a big picture, the words under it), line (one row)
import QtQuick

Item {
    id: root
    property var ctx
    property string look
    property real availH: 0
    readonly property var player: ctx.player
    readonly property string title: ""
    readonly property bool clickable: true
    readonly property bool shown: player !== null && !!player?.trackTitle
    function clicked() { if (player?.canTogglePlaying) player.togglePlaying(); }
    function wheel(d) { if (d > 0) { if (player?.canGoPrevious) player.previous(); } else if (player?.canGoNext) player.next(); }
    readonly property real done: player && player.length > 0 ? Math.max(0, Math.min(1, (ctx.pos ?? 0) / player.length)) : 0
    implicitHeight: load.item ? load.item.implicitHeight : 0

    Loader { id: load; width: parent.width; sourceComponent: root.look === "cover" ? cCover : cLine }
    Component {
        id: cCover
        Column {
            spacing: 6
            Rectangle {
                width: root.availH > 0 ? Math.max(48, Math.min(root.width, root.availH - 50)) : root.width
                height: width
                anchors.horizontalCenter: parent.horizontalCenter
                color: Theme.c.bg_alt
                LookText { anchors.centerIn: parent; visible: art.status !== Image.Ready; raw: "♪"; tr: false; px: 52; color: Theme.c.mid }
                Image {
                    id: art
                    anchors.fill: parent
                    source: root.player?.trackArtUrl ?? ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 512; sourceSize.height: 512
                    opacity: root.player?.isPlaying ? 1 : 0.5
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 5; color: Theme.c.bg_alt }
                Rectangle { anchors.bottom: parent.bottom; width: Math.round(parent.width * root.done); height: 5; color: Theme.c.fg }
            }
            LookText { width: root.width; elide: Text.ElideRight; raw: root.player?.trackTitle ?? ""; tr: false; font.bold: true; color: Theme.c.bright }
            LookText { width: root.width; elide: Text.ElideRight; raw: root.player?.trackArtist ?? ""; tr: false }
        }
    }
    Component {
        id: cLine
        Item {
            implicitHeight: 24
            LookText { id: mark; raw: root.player?.isPlaying ? "▶" : "="; tr: false; grad: false; color: Theme.c.mid }
            LookText {
                x: 20
                width: root.width - 20
                elide: Text.ElideRight
                raw: (root.player?.trackTitle ?? "") + (root.player?.trackArtist ? "  ·  " + root.player.trackArtist : "")
                tr: false
                color: Theme.c.bright
            }
            Rectangle { y: 21; width: parent.width; height: 3; color: Theme.c.bg_alt }
            Rectangle { y: 21; width: Math.round(parent.width * root.done); height: 3; color: Theme.c.fg }
        }
    }
}
