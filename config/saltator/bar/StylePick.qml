// settings > Style & fonts: the two styles as little screens; a click switches everything over
import QtQuick

Row {
    id: sp
    property var host
    readonly property bool matched: !!host?.query && host.match("style blocky roundy look theme serpantinum pixel round " + Theme.tr("Style"))
    visible: !host?.query || matched
    width: parent ? parent.width : 0
    height: 176
    spacing: 8
    bottomPadding: 8
    signal chosen(string v)
    Repeater {
        model: [{ id: "blocky", d: "square, outlined, pixels" }, { id: "roundy", d: "soft, filled, joined to the edges" }]
        Rectangle {
            id: tile
            required property var modelData
            readonly property bool rnd: modelData.id === "roundy"
            readonly property bool on: Theme.roundy === rnd
            width: (sp.width - 8) / 2
            height: 168
            radius: Theme.roundS
            color: Theme.c.bg_alt
            border.width: on ? 2 : tileArea.containsMouse ? 1 : 0
            border.color: Theme.c.fg
            Rectangle {
                id: mini
                x: 12; y: 12
                width: parent.width - 24; height: 108
                color: Theme.between(Theme.c.bg, Theme.c.fg, 0.3)
                radius: tile.rnd ? 8 : 0
                clip: true
                // bar
                Rectangle { width: parent.width; height: 14; color: Theme.c.bg; topLeftRadius: mini.radius; topRightRadius: mini.radius }
                Repeater {
                    model: [[4, 34, 0], [mini.width / 2 - 20, 40, 0], [mini.width - 60, 26, 1], [mini.width - 31, 26, 1]]
                    Rectangle {
                        required property var modelData
                        x: modelData[0]; y: tile.rnd ? 2 : 5
                        width: modelData[1]; height: tile.rnd ? 10 : 4
                        radius: tile.rnd ? 4 : 0
                        color: tile.rnd ? (modelData[2] ? Theme.c.fg : Theme.c.bg_alt) : Theme.c.fg
                    }
                }
                // a card with its meters
                Rectangle {
                    x: 14; y: 26; width: 92; height: 58
                    radius: tile.rnd ? 9 : 0
                    color: Theme.c.bg
                    border.width: tile.rnd ? 0 : 2
                    border.color: Theme.c.fg
                    WeatherIcon { x: 8; y: 8; size: 24; kind: "partly"; look: tile.modelData.id }
                    Repeater {
                        model: tile.rnd ? 1 : 8
                        Rectangle { required property int index; x: 10 + index * 9; y: 42; width: tile.rnd ? 50 : 7; height: 7; radius: tile.rnd ? 3.5 : 0; color: index < 6 ? Theme.c.fg : Theme.c.bg_alt }
                    }
                }
                // dock
                Rectangle {
                    width: 84; height: 20
                    x: (parent.width - width) / 2
                    y: tile.rnd ? parent.height - height : parent.height - height - 5
                    color: Theme.c.bg
                    topLeftRadius: tile.rnd ? 7 : 0; topRightRadius: tile.rnd ? 7 : 0
                    border.width: tile.rnd ? 0 : 1; border.color: Theme.c.fg
                    Row {
                        anchors.centerIn: parent
                        spacing: 5
                        Repeater { model: 5; Rectangle { width: 10; height: 10; radius: tile.rnd ? 3 : 0; color: Theme.c.fg } }
                    }
                }
            }
            GradText { x: 14; y: 128; raw: tile.modelData.id; font.family: Theme.font; font.pixelSize: 13; font.bold: true; color: Theme.c.bright }
            GradText { x: 14; y: 145; width: parent.width - 28; elide: Text.ElideRight; raw: tile.modelData.d; font.family: Theme.font; font.pixelSize: 13; color: Theme.c.dim }
            MouseArea { id: tileArea; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sp.chosen(tile.modelData.id) }
        }
    }
}
