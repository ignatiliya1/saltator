// a row whose choices are too many for buttons: click it to open the list, with a filter when it's long
// options: [{ v, n, font }]
// (its own file: new inline components in SettingsApp.qml break quickshell's live reload)
import QtQuick

Rectangle {
    id: drop
    property var host            // the settings window: search, and where the keyboard goes back to
    property string title
    property string desc
    property string tags
    property var options: []
    property var value
    property string shown: { const o = options.find(o => o.v === value); return o ? o.n : String(value ?? ""); }
    property bool trNames: false
    property bool opened: false
    signal chosen(var v)
    function pick(v) { opened = false; host.focusBack(); chosen(v); }
    default property alias control: extra.data
    readonly property bool matched: !host?.query || host.match(title + " " + desc + " " + tags + " " + Theme.tr(title) + " " + Theme.tr(desc))
    readonly property var hits: { const q = filter.text.trim().toLowerCase(); return q ? options.filter(o => o.n.toLowerCase().includes(q)) : options; }
    visible: matched
    width: parent ? parent.width : 0
    height: headRow.height + (opened ? body.implicitHeight + 12 : 0)
    color: dropHover.hovered && !opened ? Qt.tint(Theme.c.bg_alt, Qt.alpha(Theme.c.fg, 0.07)) : Theme.c.bg_alt
    radius: Theme.roundS
    HoverHandler { id: dropHover; onHoveredChanged: drop.host.point(drop, hovered) }
    Item {
        id: headRow
        width: parent.width
        height: Math.max(44, dropTexts.implicitHeight + 18)
        Column {
            id: dropTexts
            x: 14
            width: parent.width - 28 - dropCtl.width - 14
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            GradText { raw: drop.title; font.family: Theme.font; font.pixelSize: 13; color: Theme.c.bright }
        }
        Row {
            id: dropCtl
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Row { id: extra; spacing: 4; anchors.verticalCenter: parent.verticalCenter }
            Block {
                text: (drop.trNames ? Theme.tr(drop.shown) : drop.shown || Theme.tr("not set")) + (drop.opened ? "  ▴" : "  ▾")
                on: drop.opened
                onClicked: { drop.opened = !drop.opened; filter.clear(); if (drop.opened && filter.visible) filter.focusIn(); }
            }
        }
    }
    Column {
        id: body
        visible: drop.opened
        x: 12
        y: headRow.height
        width: parent.width - 24
        spacing: 6
        Field { id: filter; visible: drop.options.length > 9; width: 260; implicitHeight: 28; placeholder: "filter..."
            onAccepted: if (drop.hits.length) drop.pick(drop.hits[0].v)
            onEscaped: { drop.opened = false; host.focusBack(); } }
        ListView {
            width: parent.width
            height: Math.min(contentHeight, 230)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: drop.opened ? drop.hits : []
            delegate: Block {
                required property var modelData
                width: ListView.view.width
                height: 23
                text: drop.trNames ? Theme.tr(modelData.n) : modelData.n
                fontName: modelData.font || Theme.font
                on: modelData.v === drop.value
                onClicked: drop.pick(modelData.v)
            }
        }
    }
}
