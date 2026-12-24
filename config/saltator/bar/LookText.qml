// the shell's 13px text, for the card looks (Look*.qml)
import QtQuick

GradText {
    property int px: 13
    font.family: Theme.font
    // whole multiples of cozette's 13px grid stay crisp
    font.pixelSize: Math.max(13, Math.round(px / 13) * 13)
    color: Theme.c.fg
}
