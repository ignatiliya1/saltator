#!/usr/bin/env python3
"""digits.py FAMILY: what the digits of a font look like, for the tall desktop clock (bar/TallTime.qml), as JSON.

In a box of about normal proportions the clock shows the font's own outlines. Stretched several times they turn into
fat bars, so a tall box gets the clock's own drawn digits with the habits of the font.
{"w": widest digit, "h": tallest, "pen": stroke width, "look": {...}, "d": {"0": [[[x, y]...]...]}}
em = 1; x from the middle of the digit, y down from its top
"""
import ctypes as C
import ctypes.util
import json
import subprocess
import sys

P, L, I, US, SH = C.c_void_p, C.c_long, C.c_int, C.c_ushort, C.c_short


class Vec(C.Structure):
    _fields_ = [("x", L), ("y", L)]


class Outline(C.Structure):
    _fields_ = [("n_contours", SH), ("n_points", SH), ("points", P), ("tags", P), ("contours", P), ("flags", I)]


class Bitmap(C.Structure):
    _fields_ = [("rows", C.c_uint), ("width", C.c_uint), ("pitch", I), ("buffer", P), ("grays", US),
                ("mode", C.c_ubyte), ("pmode", C.c_ubyte), ("palette", P)]


class Slot(C.Structure):
    _fields_ = [("library", P), ("face", P), ("next", P), ("index", C.c_uint), ("generic", P * 2), ("metrics", L * 8),
                ("lha", L), ("lva", L), ("advance", Vec), ("format", I), ("bitmap", Bitmap), ("left", I), ("top", I),
                ("outline", Outline)]


class Face(C.Structure):
    _fields_ = [("num_faces", L), ("face_index", L), ("face_flags", L), ("style_flags", L), ("num_glyphs", L),
                ("family", C.c_char_p), ("style", C.c_char_p), ("nsizes", I), ("sizes", P), ("ncharmaps", I),
                ("charmaps", P), ("generic", P * 2), ("bbox", L * 4), ("upem", US), ("asc", SH), ("desc", SH),
                ("height", SH), ("maw", SH), ("mah", SH), ("upos", SH), ("uthick", SH), ("glyph", C.POINTER(Slot))]


V = C.POINTER(Vec)
F1, F2, F3 = C.CFUNCTYPE(I, V, P), C.CFUNCTYPE(I, V, V, P), C.CFUNCTYPE(I, V, V, V, P)


class Funcs(C.Structure):
    _fields_ = [("move", F1), ("line", F1), ("conic", F2), ("cubic", F3), ("shift", I), ("delta", L)]


def font_file(family):
    def ask(q):
        r = subprocess.run(["fc-match", "-f", "%{family}\t%{file}\t%{index}", q], capture_output=True, text=True).stdout
        return (r.split("\t") + ["", "", ""])[:3]
    esc = "".join("\\" + c if c in "-:,\\" else c for c in family)
    for q in (esc + ":bold", esc):
        fam, path, index = ask(q)
        if family in fam.split(","):
            return path, int(index or 0)
    return None, 0


def contours(ft, face, ch):
    """flattened, in em, y down"""
    if ft.FT_Load_Char(face, C.c_ulong(ord(ch)), 1):   # FT_LOAD_NO_SCALE
        return []
    out, em = [], face.contents.upem or 1000
    pt = lambda v: (v.contents.x / em, -v.contents.y / em)

    def move(a, _):
        out.append([pt(a)])
        return 0

    def line(a, _):
        out[-1].append(pt(a))
        return 0

    def conic(b, a, _):
        p, q, r = out[-1][-1], pt(b), pt(a)
        for i in range(1, 13):
            t = i / 12
            out[-1].append(tuple((1 - t) ** 2 * p[k] + 2 * t * (1 - t) * q[k] + t * t * r[k] for k in (0, 1)))
        return 0

    def cubic(b, c, a, _):
        p, q, s, r = out[-1][-1], pt(b), pt(c), pt(a)
        for i in range(1, 17):
            t = i / 16
            out[-1].append(tuple((1 - t) ** 3 * p[k] + 3 * t * (1 - t) ** 2 * q[k] + 3 * t * t * (1 - t) * s[k] + t ** 3 * r[k] for k in (0, 1)))
        return 0
    fn = Funcs(F1(move), F1(line), F2(conic), F3(cubic), 0, 0)
    if ft.FT_Outline_Decompose(C.byref(face.contents.glyph.contents.outline), C.byref(fn), None):
        return []
    done = []
    for c in out:
        q = []
        for a in c:
            if not q or abs(a[0] - q[-1][0]) + abs(a[1] - q[-1][1]) > 1e-4:
                q.append(a)
        while len(q) > 1 and abs(q[0][0] - q[-1][0]) + abs(q[0][1] - q[-1][1]) <= 1e-4:
            q.pop()
        if len(q) > 2:
            done.append(q)
    return done


def runs(cs, y):
    """where the ink is along one height"""
    hit = []
    for c in cs:
        for a, b in zip(c, c[1:] + c[:1]):
            if (a[1] <= y) != (b[1] <= y):
                hit.append((a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]), 1 if b[1] > a[1] else -1))
    hit.sort()
    out, wind, start = [], 0, 0
    for x, d in hit:
        if wind == 0:
            start = x
        wind += d
        if wind == 0:
            out.append((start, x))
    return out



def look(g, pen):
    """the habits of a font, read off a few lines through its digits"""
    def box(ch):
        xs, ys = [p[0] for c in g[ch] for p in c], [p[1] for c in g[ch] for p in c]
        return min(xs), max(xs), min(ys), max(ys)

    def cut(ch, k):
        x0, x1, y0, y1 = box(ch)
        return runs(g[ch], y0 + (y1 - y0) * k)
    wide = lambda r: r[1] - r[0]
    mid = lambda r: (r[0] + r[1]) / 2
    x0, x1, _, _ = box("0")
    core = [r for r in cut("0", 0.5) if r[0] < (x0 + x1) / 2 < r[1]]
    zero = ""
    if core and len(cut("0", 0.5)) > 1:
        lean = [min(cut("0", k), key=lambda r: abs(mid(r) - (x0 + x1) / 2)) for k in (0.44, 0.56)]
        zero = "slash" if mid(lean[0]) - mid(lean[1]) > pen * 0.12 else "dot"
    top = cut("0", 0.04)
    tip, leg = cut("7", 0.985), cut("7", 0.85)
    stem = cut("4", 0.97)
    foot = cut("1", 0.985)
    return {
        "zero": zero,
        "square": bool(tip and leg and wide(tip[0]) > wide(leg[0]) * 0.75),
        "boxy": bool(top and top[-1][1] - top[0][0] > (x1 - x0) * 0.93),
        "open4": bool(stem) and not any(a < mid(stem[0]) < b for a, b in cut("4", 0.15)),
        "straight6": all(len(cut("6", k)) == 1 for k in (0.12, 0.16, 0.2)),
        "straight9": all(len(cut("9", k)) == 1 for k in (0.8, 0.84, 0.88)),
        "foot1": bool(foot) and foot[-1][1] - foot[0][0] > pen * 1.8,
    }


def main():
    path, index = font_file(sys.argv[1])
    if not path:
        sys.exit("no such font")
    ft = C.CDLL(ctypes.util.find_library("freetype") or "libfreetype.so.6")
    lib, face = P(), C.POINTER(Face)()
    ft.FT_Load_Char.argtypes = [P, C.c_ulong, C.c_int32]
    ft.FT_Outline_Decompose.argtypes = [P, P, P]
    if ft.FT_Init_FreeType(C.byref(lib)) or ft.FT_New_Face(lib, path.encode(), L(index), C.byref(face)):
        sys.exit("can't open the font")
    glyphs = {ch: contours(ft, face, ch) for ch in "0123456789"}
    if not all(glyphs.values()):
        sys.exit("no outlines (a bitmap font?)")
    ys = [p[1] for c in glyphs["0"] for p in c]
    mid = sorted(b - a for k in (0.3, 0.35, 0.4, 0.6, 0.65, 0.7)
                 for a, b in [min(runs(glyphs["0"], min(ys) + (max(ys) - min(ys)) * k), key=lambda r: r[1] - r[0])])
    pen = mid[len(mid) // 2]
    out = {"pen": round(pen, 4), "w": 0, "h": 0, "look": look(glyphs, pen), "d": {}}
    for ch, cs in glyphs.items():
        xs, ys = [p[0] for c in cs for p in c], [p[1] for c in cs for p in c]
        c, top = (min(xs) + max(xs)) / 2, min(ys)
        out["w"] = max(out["w"], round(max(xs) - min(xs), 4))
        out["h"] = max(out["h"], round(max(ys) - top, 4))
        out["d"][ch] = [[[round(x - c, 4), round(y - top, 4)] for x, y in q] for q in cs]
    print(json.dumps(out, separators=(",", ":")))


if __name__ == "__main__":
    main()
