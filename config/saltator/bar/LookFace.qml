// who wrote: the picture from the notification, or the first letter of the name
import QtQuick

Rectangle {
    property var dm: null
    color: Theme.c.bg_alt
    clip: true
    LookText { anchors.centerIn: parent; visible: pic.status !== Image.Ready; raw: Array.from(parent.dm?.name ?? "?")[0].toUpperCase(); tr: false; grad: false; px: 26; font.bold: true }
    Image { id: pic; anchors.fill: parent; source: parent.dm?.pic ?? ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 128; sourceSize.height: 128 }
}
