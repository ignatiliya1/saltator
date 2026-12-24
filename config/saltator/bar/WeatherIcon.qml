// weather icons in two looks: blocky (12x12 pixel art) and roundy (smooth shapes), settings weather_icons (auto = the shell's style)
// colors: # / main = theme color (clouds), b = bright (sun, drops, flakes, bolt), d = dim (what's behind)
import QtQuick

Canvas {
    id: icon
    property string kind: "sun"
    property int size: 48           // blocky: whole pixels, so 12, 24, 36, 48 ...
    property string look: Theme.settings.weather_icons ?? "auto"
    readonly property bool blocky: { const s = look; return s === "auto" ? !Theme.roundy : s === "blocky"; }
    readonly property var tones: [String(Theme.c.fg), String(Theme.c.bright), String(Theme.between(Theme.c.bg, Theme.c.fg, 0.45)), String(Theme.shade(Theme.c.fg, 0.75))]
    width: size; height: size
    onKindChanged: requestPaint()
    onBlockyChanged: requestPaint()
    onTonesChanged: requestPaint()

    // World Weather Online codes, as wttr.in passes them on
    // o: { code, night, wind (km/h), moon ("Waxing Gibbous") }
    function pick(o) {
        const c = Number(o.code) || 113, is = (...l) => l.includes(c);
        const calm = is(113) ? (o.night ? moonOf(o.moon) : "sun") : is(116) ? (o.night ? "partlynight" : "partly") : is(119) ? "cloud" : is(122) ? "overcast" : "";
        if (calm) return (o.wind ?? 0) >= 40 ? "wind" : calm;
        return is(143, 248, 260) ? "fog"
            : is(200) ? "thunder" : is(386, 389) ? "storm" : is(392, 395) ? "snowstorm"
            : is(185, 263, 266, 281, 284) ? "drizzle"
            : is(176, 353) ? (o.night ? "rain" : "shower")
            : is(293, 296, 299, 302, 311, 314) ? "rain" : is(305, 308, 356, 359) ? "downpour"
            : is(182, 317, 320, 350, 362, 365, 374, 377) ? "sleet"
            : is(179, 323, 326, 368) ? "flurry" : is(227, 230) ? "blizzard" : is(329, 332, 335, 338, 371) ? "snow" : "cloud";
    }
    function moonOf(p) { return /new|crescent/i.test(p ?? "crescent") ? "crescent" : /quarter/i.test(p) ? "halfmoon" : "moon"; }

    readonly property var clouds: ["....####....", "..#######...", ".#########..", ".##########.", "############", "############", ".##########."]
    readonly property var sunCloud: [".......b..b.", "....b.......", "......bbb..b", ".....bbbbb..", "..####bbbb..", ".######bbb.b", "#########...", "##########..", "##########..", ".########..."]
    readonly property var art: ({
        sun: [".....bb.....", ".b........b.", "....####....", "...######...", "..########..", "b.########.b", "b.########.b", "..########..", "...######...", "....####....", ".b........b.", ".....bb....."],
        crescent: ["............", "....###..b..", "..####......", ".####.......", ".###.....b..", ".###........", ".####.......", ".#####....#.", "..#########.", "...#######..", ".....###....", "............"],
        halfmoon: ["............", "....##dd....", "..####dddd..", "..####dddd..", ".#####ddddd.", ".#####ddddd.", ".#####ddddd.", ".#####ddddd.", "..####dddd..", "..####dddd..", "....##dd....", "............"],
        moon: ["............", "....####....", "..########..", "..##dd####..", ".###dd#####.", ".########d#.", ".##########.", ".##d###dd##.", "..#####dd#..", "..########..", "....####....", "............"],
        partly: sunCloud.concat(["............", "............"]),
        partlynight: ["......bbb...", ".......bbb..", "........bbb.", "....###.bbb.", "..######bbb.", ".#######bb..", "#########...", "##########..", "##########..", ".########...", "............", "............"],
        cloud: ["............", "............"].concat(clouds, ["............", "............", "............"]),
        overcast: ["............", "......dddd..", "....dddddddd", "...###dddddd", ".######ddddd", ".#######dddd", "#########ddd", "##########d.", "##########..", ".########...", "............", "............"],
        fog: ["....####....", "..#######...", ".#########..", "############", "............", "bbbbbbbb.bbb", "............", ".bbb.bbbbbb.", "............", "bbbbbb.bbbb.", "............", "............"],
        wind: ["......###...", ".........#..", ".........#..", "#########...", "............", "bbbbbbbbbb..", "..........b.", "..........b.", "........bb..", "######......", "......#.....", "....##......"],
        drizzle: clouds.concat(["............", "..b...b...b.", "............", "....b...b...", "............"]),
        shower: sunCloud.concat(["..b..b..b...", ".b..b..b...."]),
        rain: clouds.concat(["............", "..b...b...b.", ".b...b...b..", "............", "...b...b...."]),
        downpour: clouds.concat(["..b..b..b..b", ".b..b..b..b.", "b..b..b..b..", "..b..b..b..b", ".b..b..b..b."]),
        sleet: clouds.concat(["............", "..b......b..", ".b..b.b.b...", ".....b......", "..b.b.b..b.."]),
        flurry: clouds.concat(["............", "..b.....b...", "............", ".....b....b.", "............"]),
        snow: clouds.concat(["............", "..b.....b...", ".bbb.b.bbb..", "..b.bbb.b...", ".....b......"]),
        blizzard: ["....####....", "..#######...", "###########.", "############", "............", "b..bbbbbbb..", "............", "..b.bb..b.bb", "............", ".bbbbbb..b..", "............", "b..b..bbbb.."],
        thunder: ["....####....", "..#######...", ".#########..", "############", "############", ".####bb####.", "....bb......", "...bbbbb....", ".....bb.....", "....bb......", "....b.......", "............"],
        storm: ["....####....", "..#######...", ".#########..", "############", "############", ".####bb####.", "....bb......", ".b.bbbbb..b.", "b....bb..b..", "....bb......", "..b.b....b..", ".b......b..."],
        snowstorm: ["....####....", "..#######...", ".#########..", "############", "############", ".####bb####.", "....bb......", ".b.bbbbb.b..", ".....bb.....", "b...bb....b.", "....b.......", "..b.....b..."],
    })

    onPaint: {
        const g = getContext("2d");
        g.reset();
        if (blocky) {
            const a = art[kind] ?? art.cloud, p = Math.max(1, Math.floor(size / 12)), pad = Math.floor((size - 12 * p) / 2);
            for (let y = 0; y < 12; y++) for (let x = 0; x < 12; x++) {
                const c = a[y][x];
                if (c === ".") continue;
                g.fillStyle = tones[c === "#" ? 0 : c === "b" ? 1 : 2];
                g.fillRect(pad + x * p, pad + y * p, p, p);
            }
            return;
        }
        // roundy: drawn in a 48x48 box
        g.scale(size / 48, size / 48);
        g.lineCap = "round"; g.lineJoin = "round";
        const [main, lit, dim, pale] = tones;
        const disc = (x, y, r, c) => { g.fillStyle = c; g.beginPath(); g.arc(x, y, r, 0, 2 * Math.PI); g.fill(); };
        const cut = f => { g.globalCompositeOperation = "destination-out"; f(); g.globalCompositeOperation = "source-over"; };
        const line = (c, w, ...p) => { g.strokeStyle = c; g.lineWidth = w; g.beginPath(); g.moveTo(p[0], p[1]); for (let i = 2; i < p.length; i += 2) g.lineTo(p[i], p[i + 1]); g.stroke(); };
        const sun = (x, y, r, ray) => {
            disc(x, y, r, lit);
            for (let i = 0; i < 8; i++) { const a = i * Math.PI / 4, s = Math.sin(a), k = Math.cos(a); line(lit, ray, x + k * (r + ray * 1.6), y + s * (r + ray * 1.6), x + k * (r + ray * 2.6), y + s * (r + ray * 2.6)); }
        };
        // k: scale, spread: a bit fatter, to cut a gap around it
        const cloud = (x, y, k, c, spread) => {
            const e = spread ?? 0, r = (cx, cy, cr) => { g.beginPath(); g.arc(x + cx * k, y + cy * k, cr * k + e, 0, 2 * Math.PI); g.fill(); };
            g.fillStyle = c;
            r(9, 17, 8); r(18, 10, 10); r(29, 15, 9);
            g.fillRect(x + 9 * k, y + 13 * k - e, 20 * k, 12 * k + 2 * e);
            r(29, 16, 9);
        };
        const behind = (x, y, k) => cut(() => cloud(x, y, k, "#000", 2.5));
        const crescent = (x, y, r, c) => { disc(x, y, r, c); cut(() => disc(x + r * 0.5, y - r * 0.35, r * 0.85, "#000")); };
        const drop = (x, y, l) => line(lit, 3, x, y, x - l * 0.35, y + l);
        const flake = (x, y, r) => { for (let i = 0; i < 3; i++) { const a = Math.PI / 6 + i * Math.PI / 3; line(lit, r > 3 ? 1.8 : 2.4, x - Math.cos(a) * r, y - Math.sin(a) * r, x + Math.cos(a) * r, y + Math.sin(a) * r); } };
        const bolt = () => {
            const p = [[27, 22], [17, 35], [24, 35], [20, 46], [32, 31], [25, 31], [29, 22]];
            const path = () => { g.beginPath(); p.forEach((q, i) => i ? g.lineTo(q[0], q[1]) : g.moveTo(q[0], q[1])); g.closePath(); };
            cut(() => { path(); g.lineWidth = 5; g.strokeStyle = "#000"; g.stroke(); });
            path(); g.fillStyle = lit; g.fill(); g.lineWidth = 1.5; g.strokeStyle = lit; g.stroke();
        };
        const top = () => cloud(5, 3, 1, main);
        const gust = (c, y, x1, x2, r, up) => {
            g.strokeStyle = c; g.lineWidth = 3.4; g.beginPath(); g.moveTo(x1, y); g.lineTo(x2, y);
            if (up) g.arc(x2, y - r, r, Math.PI / 2, -Math.PI * 0.9, true); else g.arc(x2, y + r, r, -Math.PI / 2, Math.PI * 0.9, false);
            g.stroke();
        };
        switch (kind) {
        case "sun": sun(24, 24, 10, 3.2); break;
        case "crescent": crescent(22, 25, 16, main); disc(37, 13, 2, lit); disc(42, 24, 1.4, lit); break;
        case "halfmoon": disc(24, 24, 16, dim); g.fillStyle = main; g.beginPath(); g.arc(24, 24, 16, Math.PI / 2, Math.PI * 1.5); g.fill(); break;
        case "moon": disc(24, 24, 16, main); disc(18, 19, 3.6, dim); disc(30, 28, 4.6, dim); disc(20, 32, 2.2, dim); disc(31, 16, 1.8, dim); break;
        case "partly": sun(31, 15, 8, 2.6); behind(3, 17, 0.95); cloud(3, 17, 0.95, main); break;
        case "partlynight": crescent(32, 14, 11, lit); behind(3, 17, 0.95); cloud(3, 17, 0.95, main); break;
        case "overcast": cloud(16, 5, 0.8, dim); behind(2, 15, 1); cloud(2, 15, 1, main); break;
        case "fog": top(); cut(() => g.fillRect(0, 21, 48, 10)); line(main, 3.4, 8, 24, 36, 24); line(lit, 3.4, 4, 32, 26, 32); line(lit, 3.4, 34, 32, 43, 32); line(main, 3.4, 10, 40, 38, 40); break;
        case "wind": gust(main, 18, 5, 29, 5.5, true); gust(lit, 25, 5, 37, 5.5, true); gust(main, 32, 5, 24, 5, false); break;
        case "drizzle": top(); drop(15, 34, 4); drop(25, 38, 4); drop(35, 34, 4); break;
        case "shower": sun(31, 12, 7.5, 2.4); behind(3, 11, 0.9); cloud(3, 11, 0.9, main); drop(13, 39, 5); drop(22, 39, 5); drop(31, 39, 5); break;
        case "rain": top(); drop(15, 33, 9); drop(25, 35, 9); drop(35, 33, 9); break;
        case "downpour": top(); drop(12, 32, 9); drop(20, 34, 12); drop(28, 32, 12); drop(36, 34, 10); break;
        case "sleet": top(); drop(14, 33, 8); flake(24, 39, 4); drop(37, 33, 8); break;
        case "flurry": top(); disc(15, 36, 2, lit); disc(26, 41, 2, lit); disc(35, 35, 2, lit); break;
        case "snow": top(); flake(13, 36, 4.2); flake(25, 41, 4.2); flake(36, 35, 4.2); break;
        case "blizzard": top(); line(lit, 2.6, 5, 34, 20, 34); flake(29, 35, 3.6); line(lit, 2.6, 37, 34, 44, 34); flake(11, 42, 3.6); line(lit, 2.6, 19, 42, 38, 42); break;
        case "thunder": top(); bolt(); break;
        case "storm": top(); bolt(); drop(12, 33, 8); drop(38, 33, 8); break;
        case "snowstorm": top(); bolt(); flake(11, 37, 3.8); flake(38, 37, 3.8); break;
        default: cloud(5, 11, 1, main);
        }
    }
}
