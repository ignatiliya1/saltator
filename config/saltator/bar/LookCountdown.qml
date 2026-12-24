// countdown looks: big (one huge number), line
import QtQuick

Item {
    id: root
    property var ctx
    property var inst: ({})
    property string look
    property real availH: 0
    readonly property string title: ""
    readonly property bool clickable: false
    readonly property bool shown: true
    function clicked() {}
    function wheel(d) {}
    readonly property var when: {
        const m = /^(\d{4})-(\d{1,2})-(\d{1,2})(?:[ T](\d{1,2}):(\d{2}))?$/.exec((inst.when ?? "").trim());
        return m ? new Date(+m[1], +m[2] - 1, +m[3], +(m[4] ?? 0), +(m[5] ?? 0)) : null;
    }
    readonly property real remain: when ? when.getTime() - ctx.now.getTime() : 0
    readonly property real abs: Math.abs(remain)
    // the biggest unit that isn't zero
    readonly property var big: abs >= 86400000 ? [Math.floor(abs / 86400000), "days"] : abs >= 3600000 ? [Math.floor(abs / 3600000), "hours"] : [Math.floor(abs / 60000), "min"]
    readonly property string what: (inst.text || "") + (when && remain < 0 ? (inst.text ? "  ·  " : "") + Theme.tr("SINCE").toLowerCase() : "")
    implicitHeight: when ? (look === "big" ? bigCol.implicitHeight : lineRow.implicitHeight) : hint.implicitHeight
    LookText { id: hint; visible: !root.when; width: parent.width; wrapMode: Text.WordWrap; raw: "set a date in the edit bar"; color: Theme.c.dim }
    Column {
        id: bigCol
        visible: !!root.when && root.look === "big"
        width: parent.width
        LookText { anchors.horizontalCenter: parent.horizontalCenter; raw: String(root.big[0]); tr: false; px: root.availH > 0 ? Math.min(root.availH - 40, root.width / 2) : 78; font.bold: true; color: Theme.c.bright }
        LookText { anchors.horizontalCenter: parent.horizontalCenter; raw: root.big[1]; font.letterSpacing: 2; color: Theme.c.mid }
        LookText { visible: !!root.what; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; raw: root.what; tr: false }
    }
    Item {
        id: lineRow
        visible: !!root.when && root.look !== "big"
        width: parent.width
        implicitHeight: 18
        LookText { width: parent.width - left.width - 10; elide: Text.ElideRight; raw: root.what || Theme.fmt(root.when ?? new Date(), "d MMMM yyyy"); tr: false }
        LookText {
            id: left
            anchors.right: parent.right
            raw: Math.floor(root.abs / 86400000) + Theme.tr("d") + " " + Math.floor(root.abs % 86400000 / 3600000) + Theme.tr("h") + " " + Math.floor(root.abs % 3600000 / 60000) + Theme.tr("m")
            tr: false; font.bold: true; color: Theme.c.bright
        }
    }
}
