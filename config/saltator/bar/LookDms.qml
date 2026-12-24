// Discord DM looks: faces (pictures with a count), count (one number), line (one row, takes turns),
// call (a banner that is only there while somebody calls)
import QtQuick

Item {
    id: root
    property var ctx
    property string look
    property real availH: 0
    property bool editing: false
    // calls first; in the editor an empty card shows an example
    readonly property var dms: Notifs.dms.length || !editing ? Notifs.dms.filter(d => d.call).concat(Notifs.dms.filter(d => !d.call))
        : [{ name: "somebody", call: true, group: false, ringing: true, count: 1, at: Date.now(), pic: "" }, { name: "a friend", call: false, group: false, ringing: false, count: 3, at: Date.now(), pic: "" }]
    readonly property var rings: dms.filter(d => d.ringing)
    readonly property int total: dms.reduce((a, d) => a + d.count, 0)
    readonly property string title: look === "faces" ? "DISCORD DMS" : ""
    readonly property bool clickable: true
    readonly property bool shown: look !== "call" || rings.length > 0
    signal openIt()
    function clicked() { openIt(); }
    function wheel(d) {}
    property real glow: 0
    readonly property color siren: Qt.rgba(0.22 + 0.73 * glow, 0.04 + 0.1 * glow, 0.06 + 0.1 * glow, 1)
    SequentialAnimation on glow {
        running: root.rings.length > 0
        loops: Animation.Infinite
        NumberAnimation { from: 0; to: 1; duration: 450; easing.type: Easing.InOutSine }
        NumberAnimation { from: 1; to: 0; duration: 450; easing.type: Easing.InOutSine }
    }
    implicitHeight: load.item ? load.item.implicitHeight : 0

    Loader { id: load; width: parent.width; sourceComponent: ({ faces: cFaces, count: cCount, line: cLine, call: cCall })[root.look] ?? cFaces }
    Component {
        id: cFaces
        Flow {
            spacing: 8
            LookText { visible: !root.dms.length; raw: "no new messages"; color: Theme.c.dim }
            Repeater {
                model: root.dms
                Item {
                    id: fc
                    required property var modelData
                    width: 56; height: 74
                    Rectangle {
                        width: 56; height: 56
                        color: fc.modelData.ringing ? root.siren : fc.modelData.call ? Theme.c.fg : Theme.c.line ?? Theme.c.fg
                        LookFace { anchors.fill: parent; anchors.margins: fc.modelData.call ? 4 : 1; dm: fc.modelData }
                        Rectangle {
                            visible: fc.modelData.count > 1 || fc.modelData.call
                            anchors.right: parent.right; anchors.bottom: parent.bottom
                            width: badge.implicitWidth + 8; height: 17
                            color: fc.modelData.ringing ? root.siren : Theme.c.fg
                            LookText { id: badge; anchors.centerIn: parent; raw: fc.modelData.call ? "CALL" : String(fc.modelData.count); grad: false; font.bold: true; color: fc.modelData.ringing ? "#ffffff" : Theme.c.bg }
                        }
                    }
                    LookText { y: 59; width: 56; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; raw: fc.modelData.name; tr: false; grad: false }
                }
            }
        }
    }
    Component {
        id: cCount
        Column {
            LookText {
                anchors.horizontalCenter: parent.horizontalCenter
                raw: String(root.total); tr: false
                px: root.availH > 0 ? Math.min(root.availH - 20, root.width) : 65
                font.bold: true
                grad: !root.rings.length
                color: root.rings.length ? Qt.rgba(0.75 + 0.25 * root.glow, 0.12 + 0.2 * root.glow, 0.14 + 0.2 * root.glow, 1) : root.total ? Theme.c.bright : Theme.c.dim
            }
            LookText {
                width: root.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                raw: root.rings.length ? root.rings[0].name : "discord"
                tr: !root.rings.length
                color: Theme.c.mid
            }
        }
    }
    Component {
        id: cLine
        Rectangle {
            id: ln
            property int turn: 0
            // a ringing call stays, the rest take turns
            readonly property var dm: root.rings[0] ?? root.dms[turn % Math.max(1, root.dms.length)] ?? null
            readonly property bool ring: !!dm?.ringing
            implicitHeight: 24
            color: ring ? root.siren : "transparent"
            Timer { interval: 4000; repeat: true; running: root.dms.length > 1 && !ln.ring; onTriggered: ln.turn++ }
            LookText {
                id: kind
                x: ln.ring ? 8 : 0
                anchors.verticalCenter: parent.verticalCenter
                raw: !ln.dm ? "no new messages" : ln.dm.call ? "CALL" : ln.dm.group ? "group" : "msg"
                grad: false
                color: ln.ring ? "#ffffff" : Theme.c.dim
            }
            LookText {
                visible: !!ln.dm
                x: kind.x + kind.width + 10
                width: tail.x - x - 8
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                raw: ln.dm?.name ?? ""; tr: false; grad: !ln.ring; font.bold: ln.ring
                color: ln.ring ? "#ffffff" : Theme.c.bright
            }
            LookText {
                id: tail
                visible: !!ln.dm
                anchors.right: parent.right; anchors.rightMargin: ln.ring ? 8 : 0
                anchors.verticalCenter: parent.verticalCenter
                raw: ln.dm ? (ln.dm.count > 1 ? "x" + ln.dm.count + "  " : "") + Notifs.agoMs(ln.dm.at) : ""
                grad: false
                color: ln.ring ? "#ffffff" : Theme.c.mid
            }
        }
    }
    Component {
        id: cCall
        Rectangle {
            id: cl
            readonly property var dm: root.rings[0] ?? null
            implicitHeight: root.availH > 0 ? Math.max(64, root.availH) : 84
            radius: Theme.round
            color: root.siren
            Rectangle {
                id: face
                x: 12; anchors.verticalCenter: parent.verticalCenter
                width: 60; height: 60
                color: "#ffffff"
                LookFace { anchors.fill: parent; anchors.margins: 2; dm: cl.dm }
            }
            Column {
                x: 86; width: parent.width - 98
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                LookText { raw: Theme.tr("INCOMING CALL") + (root.rings.length > 1 ? "  +" + (root.rings.length - 1) : ""); tr: false; grad: false; font.letterSpacing: 2; color: "#ffffff" }
                LookText { width: parent.width; elide: Text.ElideRight; raw: cl.dm?.name ?? ""; tr: false; grad: false; px: 26; font.bold: true; color: "#ffffff" }
            }
        }
    }
}
