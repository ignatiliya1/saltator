// clock looks: stack (hours over minutes), words, binary (a column per digit), line
import QtQuick

Item {
    id: root
    property var ctx
    property string look
    property real availH: 0
    readonly property string title: ""
    readonly property bool clickable: true
    readonly property bool shown: true
    function clicked() { Theme.toggle("timer", ctx.modelData.name); }
    function wheel(d) {}

    readonly property string hm: Theme.clockTest ? Theme.clockTestTime : Theme.fmt(ctx.now, "HH:mm")
    readonly property int hh: Number(hm.slice(0, 2))
    readonly property int mm: Number(hm.slice(3, 5))
    implicitHeight: load.item ? load.item.implicitHeight : 0

    readonly property var en: ["twelve", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven"]
    readonly property var ruSmall: ["ноль", "один", "два", "три", "четыре", "пять", "шесть", "семь", "восемь", "девять", "десять", "одиннадцать", "двенадцать",
        "тринадцать", "четырнадцать", "пятнадцать", "шестнадцать", "семнадцать", "восемнадцать", "девятнадцать"]
    function ruNum(n) { return n < 20 ? ruSmall[n] : ["двадцать", "тридцать", "сорок", "пятьдесят"][Math.floor(n / 10) - 2] + (n % 10 ? " " + ruSmall[n % 10] : ""); }
    readonly property string words: {
        if (Theme.ru) return ruNum(hh % 24) + "\n" + (mm % 60 === 0 ? "ровно" : (mm < 10 ? "ноль " : "") + ruNum(mm % 60));
        // the nearest five minutes
        const m = Math.round(mm / 5) * 5 % 60, h = hh + (Math.round(mm / 5) * 5 > 30 ? 1 : 0), name = en[h % 12];
        if (m === 0) return name + "\no'clock";
        const part = { 5: "five", 10: "ten", 15: "quarter", 20: "twenty", 25: "twenty five", 30: "half" }[m > 30 ? 60 - m : m];
        return part + (m > 30 ? " to\n" : " past\n") + name;
    }

    Loader {
        id: load
        width: parent.width
        sourceComponent: ({ stack: cStack, words: cWords, binary: cBinary, line: cLine })[root.look] ?? cStack
    }
    Component {
        id: cStack
        Column {
            readonly property int px: Math.max(26, Math.min(root.width * 0.8, root.availH > 0 ? (root.availH - 20) / 2.1 : 999))
            spacing: 0
            Repeater {
                model: [root.hm.slice(0, 2), root.hm.slice(3, 5)]
                LookText {
                    required property string modelData
                    required property int index
                    anchors.horizontalCenter: parent.horizontalCenter
                    raw: modelData
                    tr: false
                    px: parent.px
                    font.bold: true
                    lineHeight: 0.85
                    color: index ? Theme.c.mid : Theme.c.bright
                }
            }
            LookText {
                anchors.horizontalCenter: parent.horizontalCenter
                raw: Theme.fmt(root.ctx.now, "ddd dd MMM").toUpperCase()
                font.letterSpacing: 1
            }
        }
    }
    Component {
        id: cWords
        LookText {
            raw: root.words
            tr: false
            px: root.availH > 0 ? Math.min(root.availH / 2.6, root.width / 10) : 26
            wrapMode: Text.WordWrap
            font.bold: true
            color: Theme.c.bright
            grad: false
        }
    }
    Component {
        id: cBinary
        Item {
            readonly property string digits: root.hm.replace(":", "") + Theme.fmt(root.ctx.now, "ss")
            readonly property real cell: Math.floor(Math.min((root.width - 12) / 6.9, root.availH > 0 ? (root.availH - 20) / 4.4 : 999))
            implicitHeight: bins.height
            Row {
                id: bins
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4
                Repeater {
                    model: 6
                    Column {
                        id: bin
                        required property int index
                        readonly property int value: Number(parent.parent.digits[index] ?? 0)
                        // a wider gap between hours, minutes and seconds
                        leftPadding: index && index % 2 === 0 ? 8 : 0
                        spacing: 4
                        Repeater {
                            model: [8, 4, 2, 1]
                            Rectangle {
                                required property int modelData
                                readonly property bool lit: (bin.value & modelData) > 0
                                // digits that never get that high have no cell there
                                opacity: modelData > [2, 9, 5, 9, 5, 9][bin.index] ? 0 : 1
                                width: Math.max(8, bin.parent.parent.cell - 4); height: width
                                radius: Theme.roundS
                                color: lit ? Theme.shade(Theme.c.fg, bin.index / 6) : Theme.c.bg_alt
                            }
                        }
                        LookText {
                            width: Math.max(8, bin.parent.parent.cell - 4)
                            horizontalAlignment: Text.AlignHCenter
                            raw: String(bin.value)
                            tr: false
                            color: Theme.c.dim
                        }
                    }
                }
            }
        }
    }
    Component {
        id: cLine
        Item {
            implicitHeight: lt.implicitHeight
            LookText { id: lt; raw: root.hm; tr: false; px: 26; font.bold: true; color: Theme.c.bright }
            LookText {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                raw: Theme.fmt(root.ctx.now, "dddd  dd MMM").toUpperCase()
                font.letterSpacing: 1
            }
        }
    }
}
