#!/usr/bin/env python3
# palette icons for the bar (bar/TintIcon.qml). the bar renders in software
# (QT_QUICK_BACKEND=software) where MultiEffect colorization doesn't run, so icons are recolored here once:
# each pixel's lightness picks a color on a ramp dark tone - main tone - highlight, the icon keeps its own transparency.
# args: triples  <spec> <dark>-<main>-<highlight> <out>  (hex without #); spec is a file path or an icon name ("name?path=dir")
import configparser, math, os, struct, subprocess, sys, zlib
from urllib.parse import parse_qs

HOME = os.path.expanduser("~")

BASES = [f"{HOME}/.local/share/icons", f"{HOME}/.icons"] + [
    os.path.join(d, "icons") for d in os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":") if d]

def themes():
    # qt6ct theme (what the bar uses), then the gtk one, each followed by what it inherits, hicolor last
    picked = []
    qt = configparser.ConfigParser()
    qt.read(f"{HOME}/.config/qt6ct/qt6ct.conf")
    gtk = configparser.ConfigParser()
    gtk.read(f"{HOME}/.config/gtk-3.0/settings.ini")
    todo = [qt.get("Appearance", "icon_theme", fallback=""), gtk.get("Settings", "gtk-icon-theme-name", fallback="")]
    while todo:
        t = todo.pop(0)
        if not t or t in picked or t == "hicolor":
            continue
        picked.append(t)
        for base in BASES:
            idx = configparser.ConfigParser(interpolation=None)
            try:
                idx.read(os.path.join(base, t, "index.theme"))
                inherits = idx.get("Icon Theme", "Inherits", fallback="")
            except configparser.Error:
                continue
            if inherits:
                todo[0:0] = [x.strip() for x in inherits.split(",")]
                break
    return picked + ["hicolor"]

INDEX = None

def index():
    # name -> best file, first theme that has it wins; scalable svg beats the biggest png
    global INDEX
    if INDEX is None:
        INDEX = {}
        for theme in themes():
            found = {}
            for base in BASES:
                root = os.path.join(base, theme)
                for d, _, files in os.walk(root):
                    nums = [int(x) for x in d.replace("x", "/").replace("@", "/").split("/") if x.isdigit()]
                    for f in files:
                        name, ext = os.path.splitext(f)
                        if ext not in (".svg", ".png"):
                            continue
                        size = 10000 if ext == ".svg" else max(nums, default=0)
                        if size > found.get(name, ("", -1))[1]:
                            found[name] = (os.path.join(d, f), size)
            for name, (path, _) in found.items():
                INDEX.setdefault(name, path)
    return INDEX

def find(name, extra=None):
    if extra:
        for ext in ("svg", "png", "xpm"):
            p = os.path.join(extra, f"{name}.{ext}")
            if os.path.isfile(p):
                return p
    if name in index():
        return INDEX[name]
    for ext in ("svg", "png", "xpm"):
        p = f"/usr/share/pixmaps/{name}.{ext}"
        if os.path.isfile(p):
            return p
    return None

SIZE = 128

def pixels(src):
    """the icon as RGBA bytes: empty margins cut off, so every icon ends up equally big"""
    r = subprocess.run(["magick", "-background", "none", "-density", "384", src + ("[0]" if src.endswith(".ico") else ""), "-colorspace", "sRGB", "-alpha", "set", "-compose", "Copy", "-bordercolor", "none", "-border", "1", "-compose", "Over",
                        "(", "+clone", "-alpha", "extract", "-threshold", "4%", "-trim", "-set", "option:box", "%wx%h%O", "+delete", ")",
                        "-crop", "%[box]", "+repage", "-filter", "Lanczos", "-resize", f"{SIZE - 6}x{SIZE - 6}",
                        "-gravity", "center", "-extent", f"{SIZE}x{SIZE}", "-depth", "8", "rgba:-"],
                       stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    return r.stdout if len(r.stdout) == SIZE * SIZE * 4 else None

def ramp(tones):
    """256 colors: dark tone, main tone a bit above the middle, highlight"""
    c = [[int(t[-6:][i:i + 2], 16) for i in (0, 2, 4)] for t in tones]
    out = []
    for n in range(256):
        t = n / 255
        a, b, k = (c[0], c[1], t / 0.58) if t < 0.58 else (c[1], c[2], (t - 0.58) / 0.42)
        out.append(bytes(round(x + (y - x) * k) for x, y in zip(a, b)))
    return out

def levels(px):
    """lightness 0..255 -> place on the ramp, so each icon uses all of it"""
    hist = [0] * 256
    light = bytearray(SIZE * SIZE)
    for i in range(SIZE * SIZE):
        r, g, b, a = px[4 * i:4 * i + 4]
        # partly by the strongest channel: plain luma turns saturated blue and red almost black
        v = light[i] = int(0.7 * (0.3 * r + 0.59 * g + 0.11 * b) + 0.3 * max(r, g, b))
        hist[v] += a
    total = sum(hist) or 1
    def at(share):
        n = 0
        for v, c in enumerate(hist):
            n += c
            if n >= total * share:
                return v
        return 255
    lo, hi = at(0.02), at(0.98)
    if hi - lo < 28:            # one flat color (most tray icons): the main tone
        return light, [148] * 256
    # low contrast is stretched, but not into noise
    if hi - lo < 100:
        mid = (lo + hi) / 2
        lo, hi = mid - 50, mid + 50
    t = [max(0.0, min(1.0, (v - lo) / (hi - lo))) for v in range(256)]
    mean = max(0.05, min(0.95, sum(c * x for c, x in zip(hist, t)) / total))
    # mostly black or mostly white icons move towards the main tone
    g = max(0.6, min(1.7, math.log(0.52) / math.log(mean)))
    return light, [round(255 * x ** g) for x in t]

def png(path, rgba):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
    rows = b"".join(b"\0" + rgba[y * SIZE * 4:(y + 1) * SIZE * 4] for y in range(SIZE))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", SIZE, SIZE, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(rows, 6)) + chunk(b"IEND", b""))

def one(spec, tones, out):
    if spec.startswith("/"):
        src = spec
    else:
        name, _, query = spec.partition("?")
        src = find(name, (parse_qs(query).get("path") or [None])[0])
    if not src or not os.path.isfile(src):
        return
    px = pixels(src)
    if not px:
        return
    light, place = levels(px)
    colors = ramp(tones.split("-"))
    rgba = b"".join(colors[place[light[i]]] + px[4 * i + 3:4 * i + 4] for i in range(SIZE * SIZE))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    png(out + ".tmp", rgba)
    os.replace(out + ".tmp", out)

# one at a time: magick's svg reader drops files when several run in parallel
if __name__ == "__main__":
    args = sys.argv[1:]
    for i in range(0, len(args) - 2, 3):
        one(*args[i:i + 3])
