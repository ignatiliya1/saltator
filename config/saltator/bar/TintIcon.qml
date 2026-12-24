// an icon recolored in three palette tones (lightness -> shade..color..shine), without GPU effects (the bar renders in
// software, where MultiEffect colorization doesn't run): icontint.py makes it once per icon + tones into ~/.cache/saltator/icons
// source: icon name, file path, or image://icon/<name>[?path=dir] (tray); anything else (raw tray pixmaps) shows as is
import QtQuick
import Quickshell
import Quickshell.Widgets

Item {
    id: tint

    property string source
    property color color: Theme.c.fg     // main tone
    // (named for the dark shell; on a light one dark and light swap places, so icons never look like negatives)
    property color shade: Theme.between(Theme.c.bg, Theme.c.fg, 0.3)     // dark parts, still seen on the background
    property color shine: Theme.shade(Theme.c.fg, 0.85)              // highlights
    property real zoom: 1                // how much bigger it gets shown at times (dock)
    property bool failed: false          // no such icon, or unreadable: the original, if there is one
    property int size: 24

    // what icontint.py resolves: a file path or an icon name (with ?path= for apps shipping their own icons)
    readonly property string spec: {
        if (!source) return "";
        if (source.startsWith("file://")) return source.slice(7);
        if (source.startsWith("image://icon/")) return decodeURIComponent(source.slice(13));
        return source.includes("://") ? "" : source;
    }
    readonly property string hex: (Theme.light ? [shine, color, shade] : [shade, color, shine]).map(c => String(c).slice(-6)).join("-")
    readonly property string out: spec ? Theme.home + "/.cache/saltator/icons/" + hex + "/" + Qt.md5(spec) + ".png" : ""

    implicitWidth: size
    implicitHeight: size

    // a missing file can fail during creation, before onStatusChanged is hooked up: check once on completion too
    function check() {
        if (img.status === Image.Ready) failed = false;
        else if (img.status === Image.Error) { if (Theme.tintDone[out]) failed = true; else Theme.requestTint(spec, hex, out); }
    }
    onOutChanged: failed = false
    Component.onCompleted: check()

    Image {
        id: img
        anchors.fill: parent
        visible: !!tint.out && !tint.failed
        source: tint.out ? "file://" + tint.out + "?" + Theme.tintSerial : ""
        sourceSize.width: Math.ceil(tint.size * tint.zoom)
        sourceSize.height: Math.ceil(tint.size * tint.zoom)
        asynchronous: true
        cache: false
        smooth: true
        onStatusChanged: tint.check()
    }
    IconImage {
        anchors.fill: parent
        visible: !tint.out || tint.failed
        source: !visible || !tint.source ? "" : /^\/|:\/\//.test(tint.source) ? tint.source : Quickshell.iconPath(tint.source, "application-x-executable")
        implicitSize: tint.size
    }
}
