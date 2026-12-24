// small line icons for the roundy bar (drawn, so no icon font is needed)
import QtQuick

Canvas {
    id: gl
    property string name
    property color color: Theme.c.fg
    property real level: 1          // speaker waves
    width: 16; height: 16
    onNameChanged: requestPaint()
    onColorChanged: requestPaint()
    onLevelChanged: requestPaint()
    onPaint: {
        const g = getContext("2d");
        g.reset();
        g.strokeStyle = g.fillStyle = String(color);
        g.lineWidth = 1.7; g.lineCap = "round"; g.lineJoin = "round";
        const path = (...p) => { g.beginPath(); g.moveTo(p[0], p[1]); for (let i = 2; i < p.length; i += 2) g.lineTo(p[i], p[i + 1]); };
        const arc = (x, y, r, a, b) => { g.beginPath(); g.arc(x, y, r, a * Math.PI, b * Math.PI); g.stroke(); };
        switch (name) {
        case "vol":
            path(2, 6.2, 4.5, 6.2, 8, 3, 8, 13, 4.5, 9.8, 2, 9.8); g.closePath(); g.fill(); g.stroke();
            if (level <= 0) { path(11, 6, 14.5, 10); g.stroke(); path(14.5, 6, 11, 10); g.stroke(); }
            else { arc(8.6, 8, 3, -0.28, 0.28); if (level > 0.5) arc(8.6, 8, 5.8, -0.28, 0.28); }
            break;
        case "wifi":
            g.beginPath(); g.arc(8, 12.4, 1.5, 0, 2 * Math.PI); g.fill();
            arc(8, 12.4, 4.6, -0.76, -0.24); arc(8, 12.4, 8.2, -0.76, -0.24);
            break;
        case "off": arc(8, 8, 5.5, 0, 2); path(4.2, 4.2, 11.8, 11.8); g.stroke(); break;
        case "bt": g.lineWidth = 1.5; path(4.4, 5, 11.4, 11, 8, 14, 8, 2, 11.4, 5, 4.4, 11); g.stroke(); break;
        case "bell":
            g.beginPath(); g.moveTo(3, 11.5); g.quadraticCurveTo(4.6, 10, 4.6, 6.6); g.arc(8, 6.2, 3.4, Math.PI, 0); g.quadraticCurveTo(11.4, 10, 13, 11.5); g.closePath(); g.fill(); g.stroke();
            path(7, 14, 9, 14); g.stroke(); break;
        case "lock": g.fillRect(3.5, 7.5, 9, 6.5); arc(8, 6.6, 3, 1, 2); break;
        case "apps": for (const x of [4.2, 11.8]) for (const y of [4.2, 11.8]) { g.beginPath(); g.arc(x, y, 2.2, 0, 2 * Math.PI); g.fill(); } break;
        case "menu": for (const y of [4, 8, 12]) { path(3, y, 13, y); g.stroke(); } break;
        }
    }
}
