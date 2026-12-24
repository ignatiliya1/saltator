// calendar looks: week (this week in one row), today (a big day number and what's on)
import QtQuick

Item {
    id: root
    property var ctx
    property string look
    property real availH: 0
    property bool editing: false
    readonly property string title: look === "week" ? Theme.fmt(ctx.now, "MMMM yyyy").toUpperCase() : ""
    readonly property bool clickable: true
    readonly property bool shown: true
    function iso(d) { return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0"); }
    function open(day) { Theme.calDate = day; Theme.output = ctx.modelData.name; Theme.open = "cal"; }
    readonly property string today: iso(ctx.now)
    function clicked() { open(today); }
    function wheel(d) {}
    implicitHeight: load.item ? load.item.implicitHeight : 0

    Loader { id: load; width: parent.width; sourceComponent: root.look === "week" ? cWeek : cToday }
    Component {
        id: cWeek
        Row {
            spacing: 2
            Repeater {
                model: 7
                Rectangle {
                    id: wd
                    required property int index
                    readonly property var parts: root.today.split("-").map(Number)
                    readonly property var date: new Date(parts[0], parts[1] - 1, parts[2] - (new Date(parts[0], parts[1] - 1, parts[2]).getDay() + 6) % 7 + index)
                    readonly property string day: root.iso(date)
                    readonly property bool now: day === root.today
                    readonly property bool task: { Agenda.items; return Agenda.tasksOn(day).some(t => !t.done); }
                    width: Math.floor((root.width - 12) / 7)
                    height: 48
                    radius: Theme.roundS
                    color: now ? Theme.c.fg : "transparent"
                    border.width: over.containsMouse && !now ? 1 : 0
                    border.color: Theme.c.fg
                    LookText {
                        width: parent.width; y: 6
                        horizontalAlignment: Text.AlignHCenter
                        raw: ["mo", "tu", "we", "th", "fr", "sa", "su"][wd.index]
                        grad: false
                        color: wd.now ? Theme.c.bg : wd.index >= 5 ? Theme.c.mid : Theme.c.dim
                    }
                    LookText {
                        width: parent.width; y: 23
                        horizontalAlignment: Text.AlignHCenter
                        raw: String(wd.date.getDate())
                        tr: false
                        grad: false
                        font.bold: wd.now || Agenda.hasHoliday(wd.day)
                        font.underline: Agenda.hasHoliday(wd.day)
                        color: wd.now ? Theme.c.bg : wd.day < root.today ? Theme.c.dim : Theme.shade(Theme.c.fg, wd.index / 7)
                    }
                    Rectangle {
                        visible: wd.task
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 42; width: 4; height: 3
                        color: wd.now ? Theme.c.bg : Theme.c.bright
                    }
                    MouseArea {
                        id: over
                        anchors.fill: parent
                        enabled: !root.editing
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.open(wd.day)
                    }
                }
            }
        }
    }
    Component {
        id: cToday
        Row {
            spacing: 14
            LookText {
                id: num
                raw: String(root.ctx.now.getDate())
                tr: false
                px: 65
                font.bold: true
                color: Theme.c.bright
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: root.width - num.width - 14
                spacing: 4
                LookText { raw: Theme.fmt(root.ctx.now, "dddd").toUpperCase(); font.letterSpacing: 2; color: Theme.c.bright }
                LookText { raw: Theme.fmt(root.ctx.now, "MMMM yyyy").toUpperCase(); font.letterSpacing: 1; color: Theme.c.mid }
                LookText {
                    readonly property var todo: { Agenda.items; return Agenda.tasksOn(root.today).filter(t => !t.done); }
                    width: parent.width
                    elide: Text.ElideRight
                    raw: todo.length ? todo.map(t => t.text).join(", ") : "nothing planned"
                    tr: !todo.length
                    color: todo.length ? Theme.c.fg : Theme.c.dim
                }
            }
        }
    }
}
