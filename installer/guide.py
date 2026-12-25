"""The installer's screen: the shell's start guide (config/saltator/bar/Guide.qml), drawn in a terminal.

One question per page. Pages slide, the title types itself, pixels drift up. While it installs the progress stays
on top and the log scrolls below. Python's standard library only; install.py has the choices and does the work.
"""
import base64
import json
import math
import os
import re
import select
import shutil
import sys
import termios
import textwrap
import time
import tty
import zlib

import guide_art as art

m = None            # install.py, set by run()
FPS = 24
PLAIN = os.environ.get("TERM", "") in ("linux", "vt220", "vt100")     # a text console: no drifting pixels, no mouse


def T(s):
    return m.T(s)


def ease(t):
    return 1 - (1 - min(1, max(0, t))) ** 3


def back(t):
    """past the end a little and back, like Easing.OutBack"""
    t = min(1, max(0, t)) - 1
    return t * t * (2.4 * t + 1.4) + 1


def bounce(t):
    t = min(1, max(0, t))
    for a, b, c in ((1 / 2.75, 0, 0), (2 / 2.75, 1.5 / 2.75, .75), (2.5 / 2.75, 2.25 / 2.75, .9375), (9, 2.625 / 2.75, .984375)):
        if t < a:
            return 7.5625 * (t - b) ** 2 + c
    return 1


# ---------------------------------------------------------------- the picture
class Canvas:
    """cells of (character, ink, ground, bold); only what changed is sent"""

    def __init__(self):
        self.w = self.h = 0
        self.old = []

    def begin(self, w, h):
        if (w, h) != (self.w, self.h):
            self.w, self.h, self.old = w, h, []
        self.cells = [(" ", m.FG, m.BG, False)] * (w * h)
        self.hits = []

    def text(self, x, y, s, ink=None, ground=None, bold=False, a=1.0):
        """a = how much of it is there (0..1); ground None = what's behind"""
        x, y = round(x), round(y)
        if a <= 0.02 or not 0 <= y < self.h:
            return
        ink = ink or m.FG
        for i, ch in enumerate(s):
            if 0 <= x + i < self.w:
                k = y * self.w + x + i
                under = self.cells[k][2]
                g = under if ground is None else m.mix(under, ground, a)
                self.cells[k] = (ch, m.mix(g if ground is not None else under, ink, a), g, bold)

    def px(self, x, y, color, a=1.0):
        """one pixel: a cell is 1 wide and 2 high"""
        x, y = math.floor(x), math.floor(y)
        if a <= 0.02 or not (0 <= x < self.w and 0 <= y < self.h * 2):
            return
        k = y // 2 * self.w + x
        ch, ink, ground, _ = self.cells[k]
        top, low = (ink, ground) if ch == "▀" else (ground, ground)
        if y % 2:
            low = m.mix(low, color, a)
        else:
            top = m.mix(top, color, a)
        self.cells[k] = ("▀", top, low, False) if top != low else (" ", top, low, False)

    def box(self, x, y, w, h, color, a=1.0):
        for yy in range(round(y), round(y + h)):
            for xx in range(round(x), round(x + w)):
                self.px(xx, yy, color, a)

    def pixels(self, x, y, s, color, a=1.0, scale=1):
        """Cozette, a pixel per half block (scale 2: four times that); y in pixels"""
        for i, ch in enumerate(s):
            if ch == "█":
                self.box(x + i * 6 * scale, y + 2 * scale, 5 * scale, 9 * scale, color, a)
            g = art.GLYPHS.get(ch)
            for r in range(13 if g else 0):
                bits = int(g[2 * r:2 * r + 2], 16)
                for b in range(6):
                    if bits >> (5 - b) & 1:
                        self.box(x + (i * 6 + b) * scale, y + r * scale, scale, scale, color, a)

    def end(self):
        out, last, at = [], None, None
        new = not self.old
        for k, c in enumerate(self.cells):
            if not new and c == self.old[k]:
                continue
            y, x = divmod(k, self.w)
            if at != k or x == 0:
                out.append(f"\033[{y + 1};{x + 1}H")
            if c[1:] != last:
                out.append("\033[0m" + ("\033[1m" if c[3] else "") + m.fg(c[1]) + m.bg(c[2]))
                last = c[1:]
            out.append(c[0])
            at = k + 1
        self.old = self.cells
        if out:
            # the whole picture at once, where the terminal can (mode 2026)
            sys.stdout.write("\033[?2026h" + "".join(out) + "\033[0m\033[?2026l")
            sys.stdout.flush()


# ---------------------------------------------------------------- keys and mouse
class Terminal:
    def __enter__(self):
        self.fd = sys.stdin.fileno()
        self.was = termios.tcgetattr(self.fd)
        self.buf = b""
        tty.setcbreak(self.fd)
        termios.tcflush(self.fd, termios.TCIFLUSH)      # what was typed while it installed isn't an answer
        a = termios.tcgetattr(self.fd)
        a[3] &= ~termios.ISIG       # ctrl-c comes in as a key
        termios.tcsetattr(self.fd, termios.TCSADRAIN, a)
        sys.stdout.write("\033[?1049h\033[?25l" + ("" if PLAIN else "\033[?1003h\033[?1006h"))
        sys.stdout.flush()
        return self

    def __exit__(self, *a):
        sys.stdout.write(("" if PLAIN else "\033[?1006l\033[?1003l") + "\033[0m\033[?25h\033[?1049l")
        sys.stdout.flush()
        termios.tcsetattr(self.fd, termios.TCSAFLUSH, self.was)

    KEYS = {"A": "UP", "B": "DOWN", "C": "RIGHT", "D": "LEFT", "Z": "BACK"}

    def events(self, wait):
        """keys as text, the mouse as ("move" | "click", x, y)"""
        if select.select([self.fd], [], [], max(0, wait))[0]:
            data = os.read(self.fd, 4096)
            if not data:
                raise EOFError
            self.buf += data
        out = []
        while self.buf:
            if hit := re.match(rb"\033\[<(\d+);(\d+);(\d+)([Mm])", self.buf):
                b, x, y = (int(hit[i]) for i in (1, 2, 3))
                if b == 0 and hit[4] == b"M" or b & 32:
                    out.append(("move" if b & 32 else "click", x - 1, y - 1))
            elif hit := re.match(rb"\033[\[O]([0-9;]*)([A-Za-z~])", self.buf):
                k = self.KEYS.get(hit[2].decode())
                if k:
                    out.append(k)
            elif self.buf[:1] == b"\033":
                if len(self.buf) > 1 and self.buf[1:2] in b"[O" and select.select([self.fd], [], [], 0.03)[0]:
                    break        # the rest is on its way
                hit = re.match(rb"\033", self.buf)
                out.append("ESC")
            else:
                n = 1 if self.buf[0] < 0xC0 else 2 if self.buf[0] < 0xE0 else 3 if self.buf[0] < 0xF0 else 4
                if len(self.buf) < n:
                    break
                ch = self.buf[:n].decode(errors="ignore")
                out.append({"\r": "ENTER", "\n": "ENTER", "\t": "TAB", "\x7f": "BACK", "\b": "BACK", "\x03": "ESC"}.get(ch, ch))
                self.buf = self.buf[n:]
                continue
            self.buf = self.buf[hit.end():]
        return out


# ---------------------------------------------------------------- what a choice means, in a line
SAYS = {
    "umbriel": "tiles windows by itself. saltator is made for this one first.",
    "hyprland": "tiles windows by itself. needs version 0.57 or newer.",
    "niri": "windows stand side by side in an endless row that you scroll.",
    "sway": "tiles windows, you decide where the screen splits.",
    "all": "set up all of them and pick one on the login screen.",
    "config:0": "saltator's config. yours is saved first and comes back when you uninstall.",
    "config:1": "yours stays as it is, saltator's is put next to it.",
    "walls:0": "all three packs.",
    "walls:1": "6 pictures, drawn on your computer.",
    "walls:2": "16 paintings and NASA photos in the public domain, downloaded from Wikimedia Commons.",
    "walls:3": "3 photos of the Mediterranean shore by saltator's author.",
    "walls:4": "no pictures. put your own into ~/Pictures/Wallpapers.",
    "sddm:0": "a login screen (SDDM) in the colors of your wallpaper. asks for your password.",
    "sddm:1": "the login screen stays as it is.",
    "font:0": "Cozette, the pixel font saltator is drawn with.",
    "font:1": "no new font.",
    "cursor:0": "Catppuccin cursors, always the one closest to your colors.",
    "cursor:1": "your cursor stays.",
    "terminal:0": "foot, fish and starship in your colors, and fish becomes your shell. your own files are saved.",
    "terminal:1": "foot, fish and starship in your colors. your shell stays.",
    "terminal:2": "your terminal and shell stay as they are.",
    "extras:0": "visualizer, screen recording, text and QR codes from screenshots, night light, lyrics, a music player.",
    "extras:1": "only what saltator needs.",
}
KEYS = [("Super+R", "open apps, search, calculate"), ("Super+Q", "terminal"), ("Super+Tab", "see every workspace and window"),
        ("Super+C", "close the window"), ("Super+S", "sound, wifi, bluetooth, power"), ("Super+,", "settings"),
        ("Super+Shift+W", "change the wallpaper")]
PAGES = [("", ["lang"]), ("Window manager", ["compositor", "config"]), ("Wallpapers", ["walls"]),
         ("Looks", ["sddm", "font", "cursor", "terminal"]), ("Extras", ["extras"]), ("Ready", [])]
NAMES = {"compositor": "Which one", "config": "Its config", "walls": "Pictures", "sddm": "Login screen", "font": "Font",
         "cursor": "Cursor", "terminal": "Terminal", "extras": "Extras"}


class Guide:
    def __init__(self, app, step=0, pages=PAGES, result=None):
        self.app, self.pages, self.result = app, pages, result     # result: (title, lines, [(button, answer)]) = one last page
        self.c = Canvas()
        self.step, self.dir, self.row = step, 1, 0
        self.gone = None                # the page that is leaving, and since when
        self.t0 = self.start = time.monotonic()
        self.mouse = (-1, -1)
        self.answer = None
        self.button = 0
        self.act = 0                    # reinstall / uninstall on the first page
        self.shots = {k: [zlib.decompress(base64.b85decode(s)) for s in v] for k, v in art.THUMBS.items()}

    def rows(self):
        """what ↑↓ go through on this page"""
        if self.result:
            return []
        rows = self.pages[self.step][1]
        return rows + ["acts"] if rows == ["lang"] and self.app.inst_ver else rows

    # ---- sizes
    def measure(self):
        w, h = shutil.get_terminal_size((80, 24))
        self.w, self.h = max(40, w), max(16, h)
        self.big = self.h >= 32 and self.w >= 90
        self.bw = min(self.w - (8 if self.w >= 70 else 2), 112)
        self.x0 = (self.w - self.bw) // 2
        self.y0 = (10 if self.big else 5) + max(0, (self.h - 42) // 4)      # a tall one: not all at the top
        self.y1 = self.h - (6 if self.big else 3)       # the page ends here
        self.bh = 3 if self.big else 1                  # a button

    # ---- pieces
    def rise(self, order):
        """how far the order-th thing of the page has come up: (rows down, visible)"""
        t = (self.age - 0.12 - order * 0.05) / 0.36
        return (1 - back(t)) * 3, min(1, max(0, t * 1.5)) * self.seen

    def btn(self, x, y, label, on=False, does=None, a=1.0, dim=False, focus=False, warn=False, tight=False):
        """a button; returns its width"""
        pad = 2 if self.big else 1
        w, h = len(label) + 2 * pad, 1 if tight else self.bh
        x, y = round(x + self.shift), round(y)
        hover = does and x <= self.mouse[0] < x + w and y <= self.mouse[1] < y + h
        ground = m.WARN if warn and (on or hover) else m.BRIGHT if hover and on else m.FG if on else m.mix(m.ALT, m.FG, .25) if hover else m.ALT
        ink = m.BG if on or (warn and hover) else m.WARN if warn else m.DIM if dim and not hover else m.FG
        if h == 3:
            self.c.text(x, y, "▄" * w, ground, a=a)
            self.c.text(x, y + 2, "▀" * w, ground, a=a)
        self.c.text(x, y + h // 2, label.center(w), ink, ground, bold=on, a=a)
        if focus and on:
            self.c.text(x, y + h // 2, "▸" if not PLAIN else ">", m.BG, ground, True, a)
        if does and a > .5:
            self.c.hits.append((x, y, w, h, does))
        return w

    def say(self, x, y, s, color=None, a=1.0, width=None, bold=False):
        """text, wrapped; returns the rows it took"""
        rows = textwrap.wrap(s, max(12, width or self.bw)) or [""]
        for i, r in enumerate(rows):
            self.c.text(x + self.shift, y + i, r, color, a=a, bold=bold)
        return len(rows)

    # ---- the frame around the pages
    def frame(self, now):
        c = self.c
        self.measure()
        c.begin(self.w, self.h)
        up = now - self.start
        ready = min(1, max(0, (up - .55) / .3))
        # pixels drifting up
        if not PLAIN:
            for i in range(22):
                seed, speed, px = i * .618034 % 1, 5 + i * .37 % 1 * 12, i % 2 + 1
                H = self.h * 2
                y = H + 2 - (up * speed + i * .271 % 1 * (H + 4)) % (H + 4)
                c.box(math.floor(seed * self.w + math.sin(up / 2 + i) * 3), math.floor(y), px, px, m.FG, (.10 + i % 4 * .06) * ready)
        n = len(self.pages)
        if not self.result:
            seg = 9 if self.w >= 90 else 5
            x = (self.w - n * (seg + 1) + 1) // 2
            for i in range(n):
                part = ease((now - self.t0) / .35) if i == self.step and self.dir > 0 else 1 if i <= self.step else 0
                c.text(x + i * (seg + 1), 1, "▀" * seg, m.ALT, a=ready)
                c.text(x + i * (seg + 1), 1, "▀" * round(seg * part), m.FG, a=ready)
        # the page that leaves, then the one that comes
        if self.gone and now - self.gone[1] < .14:
            t = (now - self.gone[1]) / .14
            self.age, self.seen, self.shift = 9, 1 - t, round(-self.dir * 8 * t)
            self.page(self.gone[0], now)
            c.hits = []
        else:
            t = ease((now - self.t0 - (.12 if self.gone else .6)) / .26)
            self.age = now - self.t0 - (.12 if self.gone else .6)
            self.seen, self.shift = t, round(self.dir * 8 * (1 - t))
            self.page(self.step, now)
        self.shift = 0
        self.nav(ready)
        # the start: columns grow over the screen
        if up < .75:
            cover = up / .75
            cover = 2 * cover * cover if cover < .5 else 1 - (2 - 2 * cover) ** 2 / 2
            for i in range(16):
                part = max(0, min(1, cover * 1.9 - i / 16 * .9))
                a, b = i * self.w // 16, (i + 1) * self.w // 16
                for y in range(round(self.h * (1 - part))):
                    for x in range(a, b):
                        c.cells[y * self.w + x] = (" ", (0, 0, 0), (0, 0, 0), False)
        c.end()

    def title(self, text, now):
        full = T(text)
        n = int(max(0, self.age) / .032)
        s = full[:n] + ("█" if n < len(full) else "")
        if self.big and len(full) * 6 <= self.bw:
            self.c.pixels(self.x0 + self.shift, 5, s, m.BRIGHT, self.seen)
        else:
            self.c.text(self.x0 + self.shift, 3, s, m.BRIGHT, bold=True, a=self.seen)

    def nav(self, a):
        y = self.h - (4 if self.big else 2)
        r = self.x0 + self.bw
        if self.result:
            x = self.x0
            for i, (label, ans) in enumerate(self.result[2]):
                x += self.btn(x, y, T(label), i == self.button, lambda ans=ans: self.finish(ans), a, focus=True, warn=ans == "yes!") + 1
            self.c.text(x + 2, y + self.bh // 2, T("←→ pick   enter"), m.FAINT, a=a)
            return
        last = self.step == len(self.pages) - 1
        self.btn(self.x0, y, T("quit"), dim=True, does=lambda: self.finish("exit"), a=a)
        go = T(("update" if self.app.inst_ver else "install") if last else "let's go" if self.step == 0 else "next")
        pad = 4 if self.big else 2
        x = r - len(go) - pad
        self.btn(x, y, go, True, lambda: self.go(1), a)
        if self.step:
            self.btn(x - len(T("back")) - pad - 1, y, T("back"), does=lambda: self.go(-1), a=a)
        hint = T("↑↓ ←→ choose   enter next   backspace back") if self.step else T("↑↓ ←→ choose   enter next   esc quit")
        room = x - len(T("back")) - pad - 3 - (self.x0 + len(T("quit")) + pad + 2)
        if len(hint) <= room:
            self.c.text(self.x0 + len(T("quit")) + pad + 2 + (room - len(hint)) // 2, y + self.bh // 2, hint, m.FAINT, a=a)

    # ---- pages
    def page(self, i, now):
        if self.result:
            return self.last(now)
        name, rows = self.pages[i]
        if name:
            self.title(name, now)
        getattr(self, ("hello", "windows", "walls", "looks", "extras", "ready")[i])(now, rows)

    def choices(self, x, y, key, order, width, tight=False):
        """a row of buttons for an option; returns the rows it took"""
        o = self.app.opt(key)
        focus = self.rows()[self.row:self.row + 1] == [key]
        dy, a = self.rise(order)
        cx, cy, h = x, y, 1 if tight else self.bh
        for j, ch in enumerate(o.choices):
            label = T(ch)
            w = len(label) + (4 if self.big else 2)
            if cx > x and cx + w > x + width:
                cx, cy = x, cy + h
            self.btn(cx, cy + dy, label, j == o.value, lambda j=j: self.pick(key, j), a, focus=focus, tight=tight)
            cx += w + 1
        return cy + h - y

    def about(self, key):
        o = self.app.opt(key)
        return T(SAYS.get(o.choices[o.value]) if key == "compositor" else SAYS[f"{key}:{o.value}"])

    def label(self, x, y, key, order):
        focus = self.rows()[self.row:self.row + 1] == [key]
        dy, a = self.rise(order)
        self.c.text(x + self.shift, y + dy, T(NAMES[key]), m.BRIGHT if focus else m.DIM, bold=focus, a=a)

    def hello(self, now, rows):
        c = self.c
        inst = self.app.inst_ver
        scale = 2 if self.w >= 104 and self.h >= 34 else 1
        block = 11 * scale // 2 + 1 + 3 + self.bh + (self.bh + 1 if inst else 0)
        logo = self.h - block >= 26 and not PLAIN
        top = max(3, (self.h - 4 - block - (17 if logo else 0)) // 2)
        if logo:
            _, a = self.rise(12)
            lx = (self.w - len(m.LOGO[0])) // 2 + self.shift
            for yy, line in enumerate(m.LOGO):
                for xx, ch in enumerate(line):
                    if ch in m.LOGO_PAL:
                        c.px(lx + xx, top * 2 + yy, m.LOGO_PAL[ch], a)
            top += 16
        x = (self.w - 48 * scale) // 2 + self.shift
        for i, ch in enumerate("saltator"):
            t = self.age - .09 * i
            hop = (1 - bounce(t / .7)) * 30
            wave = (self.age - 2.6 - .09 * i) % 3.6 if self.age > 2.6 + .09 * i else 9     # then a wave now and then
            if wave < .55:
                hop += 4 * scale * (1 - (1 - wave / .17) ** 2 if wave < .17 else 1 - bounce((wave - .17) / .38))
            c.pixels(x + i * 6 * scale, top * 2 - 2 * scale - round(hop), ch, m.mix(m.FG, m.BRIGHT, i / 7), min(1, max(0, t / .12)) * self.seen, scale)
        y = top + 11 * scale // 2 + 1
        dy, a = self.rise(13)
        line = T("a few quick choices and your desktop is ready.") if not inst else \
            T(f"version {inst} is installed, this is {self.app.ver}.") if inst != self.app.ver else T(f"version {inst} is installed.")
        c.text((self.w - len(line)) // 2 + self.shift, y + dy, line, m.FG, a=a)
        y += 2
        pad = 4 if self.big else 2
        langs = [("en", "English"), ("ru", "Русский")] if m.lang_ru else [("en", "English")]
        bx = (self.w - sum(len(n) + pad + 1 for _, n in langs) + 1) // 2
        for i, (code, n) in enumerate(langs):
            dy, a = self.rise(16 + i * 2)
            bx += self.btn(bx, y + dy, n, m.LANG == code, lambda code=code: setattr(m, "LANG", code), a, focus=self.row == 0) + 1
        if inst:
            y += self.bh + 1
            acts = [("reinstall", "ask-reinstall"), ("uninstall", "ask-uninstall")]
            bx = (self.w - sum(len(T(n)) + pad + 1 for n, _ in acts) + 1) // 2
            for i, (n, ans) in enumerate(acts):
                dy, a = self.rise(20 + i * 2)
                bx += self.btn(bx, y + dy, T(n), self.row == 1 and self.act == i, lambda ans=ans: self.finish(ans), a, dim=True, focus=True, warn=n == "uninstall") + 1

    def screen(self, x, y, w, h, now, a):
        """a little screen: windows open one by one the way this window manager does it (x, w in columns, y, h in pixels)"""
        c = self.c
        which = self.app.comps()[int(now / 4.8) % len(self.app.comps())]
        c.box(x, y, w, h, m.FG, a)
        x, y, w, h = x + 1, y + 1, w - 2, h - 2
        shot = self.shots["classics"][0]
        for yy in range(h):
            for xx in range(w):
                k = (yy * art.THUMB_H // h * art.THUMB_W + xx * art.THUMB_W // w) * 3
                lum = (shot[k] * 3 + shot[k + 1] * 6 + shot[k + 2]) / 2550
                c.px(x + xx, y + yy, m.mix(m.BG, m.FG, .08 + lum * .4), a)
        t = now % 4.8
        n = min(3, int(t / 1.2) + 1)
        part = ease((t % 1.2) / .45) if t < 3.6 else 1
        area = h - 3

        def tiles(n):
            if which == "niri":     # columns of half a screen; the view follows the newest
                off = max(0, n - 2) * .5
                return [(i * .5 - off + (.25 if n == 1 else 0), 0, .5, 1) for i in range(n)]
            return {1: [(0, 0, 1, 1)], 2: [(0, 0, .5, 1), (.5, 0, .5, 1)], 3: [(0, 0, .5, 1), (.5, 0, .5, .5), (.5, .5, .5, .5)]}[n]
        new, old = tiles(n), tiles(n - 1) if n > 1 else []
        for i, r in enumerate(new):
            vis = a
            if i < len(old):
                r = tuple(p + (q - p) * part for p, q in zip(old[i], r))
            else:
                s = .5 + part / 2
                r, vis = (r[0] + r[2] * (1 - s) / 2, r[1] + r[3] * (1 - s) / 2, r[2] * s, r[3] * s), a * part
            x1, x2 = x + 1 + r[0] * (w - 1), x + r[0] * (w - 1) + r[2] * (w - 1)
            y1, y2 = y + 1 + r[1] * area, y + r[1] * area + r[3] * area
            for yy in range(round(y1), round(y2)):
                for xx in range(max(x, round(x1)), min(x + w, round(x2))):
                    edge = yy in (round(y1), round(y2) - 1) or xx in (round(x1), round(x2) - 1)
                    line = (yy - round(y1)) % 3 == 2 and 1 < xx - round(x1) < (x2 - x1) * (.7, .45, .6)[(yy // 3 + i) % 3] and yy < y1 + 9
                    c.px(xx, yy, (m.FG if i == n - 1 else m.DIM) if edge else m.ALT if line else m.BG, vis)
        c.box(x + w * .2, y + h - 1, w * .6, 1, m.FG, a)       # the bar
        return which

    def windows(self, now, rows):
        side = self.w >= 90
        x = self.x0
        y = self.y0
        width = self.bw
        if side or self.h >= 34:
            sw = 46 if side else min(40, self.bw)
            sh = min(26, (self.y1 - y) * 2 - 2)
            dy, a = self.rise(0)
            which = self.screen(x + self.shift, y * 2 + round(dy * 2), sw, sh, now, a)
            if len(self.app.comps()) > 1:
                self.c.text(x + self.shift, y + sh // 2 + dy, which, m.DIM, a=a)
            if side:
                x, width = x + sw + 4, self.bw - sw - 4
            else:
                y += sh // 2 + 2
        for i, key in enumerate(rows):
            self.label(x, y, key, 1 + i * 3)
            y += 1 + self.choices(x, y + 1, key, 2 + i * 3, width)
            y += self.say(x, y, self.about(key), m.DIM, self.rise(3 + i * 3)[1], width) + 1
        have = [m.COMP_NAME[c] for c in m.COMPOSITORS if shutil.which(m.COMP_EXE[c])]
        if have and y < self.y1:
            self.say(x, y, T("already on this computer: ") + ", ".join(have), m.DIM, self.rise(9)[1], width)

    def walls(self, now, rows):
        y, v = self.y0, self.app.opt("walls").value
        w = min(32, (self.bw - 4) // 3)
        h = w * 9 // 16 // 2 * 2
        if (self.y1 - y) >= h // 2 + self.bh + 4:
            for i, pack in enumerate(("generated", "classics", "coast")):
                dy, a = self.rise(i * 2)
                on = v in (0, i + 1)
                x = self.x0 + self.shift + i * (w + 2)
                shots = self.shots[pack]
                t = now / 2.6 + i / 3
                one, two, part = shots[int(t) % len(shots)], shots[(int(t) + 1) % len(shots)], max(0, t % 1 * 5 - 4)
                py = y * 2 + round(dy * 2)
                for yy in range(h):
                    for xx in range(w):
                        k = (yy * art.THUMB_H // h * art.THUMB_W + xx * art.THUMB_W // w) * 3
                        p = m.mix(one[k:k + 3], two[k:k + 3], part) if part else tuple(one[k:k + 3])
                        if not on:      # not taken: only its shadow
                            p = m.mix(m.BG, m.DIM, (p[0] * 3 + p[1] * 6 + p[2]) / 5100)
                        self.c.px(x + xx, py + yy, p, a)
                self.c.text(x, y + h // 2 + dy, T(pack), m.BRIGHT if on else m.DIM, a=a)
                if a > .5:
                    self.c.hits.append((x, y, w, h // 2 + 1, lambda i=i: self.pick("walls", i + 1)))
            y += h // 2 + 2
        y += self.choices(self.x0, y, "walls", 6, self.bw)
        a = self.rise(8)[1]
        y += 1 if self.big else 0
        y += self.say(self.x0, y, self.about("walls"), m.FG, a)
        if y < self.y1:
            self.say(self.x0, y, T("the colors of everything come from the wallpaper. any picture works."), m.DIM, a)

    def looks(self, now, rows):
        y = self.y0
        room = self.y1 - y
        tight = room < len(rows) * (self.bh + 2)
        lw = 16
        for i, key in enumerate(rows):
            self.label(self.x0, y + (0 if tight else self.bh // 2), key, i * 2)
            took = self.choices(self.x0 + lw, y, key, i * 2 + 1, self.bw - lw, tight)
            if not tight:
                self.say(self.x0 + lw, y + took, self.about(key), m.DIM, self.rise(i * 2 + 2)[1], self.bw - lw)
                took += 1
            y += took + (1 if room >= len(rows) * (took + 1) else 0)
        if tight:
            self.say(self.x0, y + 1, self.about(rows[self.row]), m.DIM, self.rise(9)[1])

    def extras(self, now, rows):
        x, y = self.x0, self.y0
        y += self.choices(x, y, "extras", 0, self.bw)
        y += self.say(x, y, self.about("extras"), m.DIM, self.rise(1)[1]) + 1
        pk = self.app.wanted()
        miss = [p for p in pk if not self.app.have(p[0])]
        have = len(pk) - len(miss)
        a = self.rise(3)[1]
        n = min(48, self.bw - 30)
        fill = round(n * have / max(1, len(pk)) * ease((self.age - .3) / .7))
        self.c.text(x + self.shift, y, "█" * fill, m.FG, a=a)
        self.c.text(x + self.shift + fill, y, "█" * (n - fill), m.ALT, a=a)
        self.c.text(x + self.shift + n + 2, y, T(f"{have} of {len(pk)} packages are here"), m.FG, a=a)
        y += 2
        if not miss:
            self.say(x, y, T("nothing to download."), m.DIM, a)
            return
        self.c.text(x + self.shift, y, T("to install:"), m.DIM, a=a)
        cols = max(1, self.bw // 24)
        rows_ = max(1, self.y1 - y - 2)
        show = miss if len(miss) <= cols * rows_ else miss[:cols * rows_ - 1]
        rows_ = min(rows_, -(-len(miss) // cols))
        for i, p in enumerate(show):
            star = (m.pkg_name(p[0]) or p[0]) not in self.app.repo
            dy, a = self.rise(4 + (i % rows_) * .5 + i // rows_)
            self.c.text(x + self.shift + i // rows_ * 24, y + 1 + i % rows_ + dy, m.clip(p[0], 21) + ("*" if star else ""), m.FG, a=a)
        if len(show) < len(miss):
            self.c.text(x + self.shift + (cols - 1) * 24, y + rows_, T(f"and {len(miss) - len(show)} more"), m.DIM, a=self.rise(8)[1])
        if any((m.pkg_name(p[0]) or p[0]) not in self.app.repo for p in miss):
            self.say(x, self.y1 - 1, "* " + T("built / downloaded" if m.NATIVE else "from the AUR"), m.DIM, self.rise(9)[1])

    def ready(self, now, rows):
        x, y = self.x0, self.y0
        gap = 2 if self.y1 - y >= 22 else 1
        for i, (k, v) in enumerate(self.app.plan()):
            dy, a = self.rise(i)
            lit = int(now / .8) % 12 == i
            self.c.text(x + self.shift, y + dy, T(k), m.BRIGHT if lit else m.DIM, a=a)
            for r, line in enumerate(textwrap.wrap(T(v), self.bw - 16)[:gap]):
                self.c.text(x + self.shift + 16, y + r + dy, line, m.BRIGHT if lit else m.FG, a=a)
            y += gap
        y += 1
        if y < self.y1 - 1:
            y += self.say(x, y, T("your old files are saved first, in ~/.local/share/saltator/backups."), m.DIM, self.rise(9)[1])
        if y < self.y1:
            self.say(x, y, T("it may ask for your password to install packages."), m.DIM, self.rise(10)[1])

    def last(self, now):
        name, lines, _ = self.result
        self.title(name, now)
        x, y = self.x0, self.y0
        lit = int(now / .8) % max(1, len(lines))
        for i, ln in enumerate(lines):
            if y >= self.y1:
                break
            dy, a = self.rise(i)
            if isinstance(ln, str):
                y += self.say(x, y + round(dy), ln, m.FG, a)
                continue
            keys, what = ln
            cx = x + self.shift
            for cap in keys.split("+"):
                self.c.text(cx, y + dy, f" {cap} ", m.BG if lit == i else m.BRIGHT, m.FG if lit == i else m.ALT, a=a)
                cx += len(cap) + 3
            self.c.text(x + self.shift + 22, y + dy, T(what), m.BRIGHT if lit == i else m.FG, a=a)
            y += 2 if self.y1 - self.y0 >= len(lines) * 2 else 1

    # ---- what the keys do
    def finish(self, answer):
        self.answer = answer

    def pick(self, key, j):
        self.app.opt(key).value = j
        rows = self.pages[self.step][1]
        if key in rows:
            self.row = rows.index(key)

    def go(self, d):
        now = time.monotonic()
        if self.step + d >= len(self.pages):
            return self.finish("update" if self.app.inst_ver else "install")
        if self.step + d < 0:
            return
        self.gone, self.t0, self.dir = (self.step, now), now, d
        self.step += d
        self.row = 0

    def key(self, k):
        rows = self.rows()
        if isinstance(k, tuple):
            self.mouse = k[1:]
            if k[0] == "click":
                for x, y, w, h, does in reversed(self.c.hits):
                    if x <= k[1] < x + w and y <= k[2] < y + h:
                        does()
                        break
        elif k in ("ESC", "q", "й"):
            self.finish("exit")
        elif k in ("L", "д", "Д") and m.lang_ru:
            m.LANG = "en" if m.LANG == "ru" else "ru"
        elif self.result:
            n = len(self.result[2])
            if k in ("LEFT", "RIGHT", "TAB", "h", "l"):
                self.button = (self.button + (-1 if k in ("LEFT", "h") else 1)) % n
            elif k in ("ENTER", " "):
                self.finish(self.result[2][self.button][1])
        elif k == "ENTER" and rows[self.row:self.row + 1] == ["acts"]:
            self.finish(("ask-reinstall", "ask-uninstall")[self.act])
        elif k == "ENTER":
            self.go(1)
        elif k == "BACK":
            self.go(-1)
        elif k in ("UP", "DOWN", "TAB", "k", "j") and rows:
            self.row = (self.row + (-1 if k in ("UP", "k") else 1)) % len(rows)
        elif k in ("LEFT", "RIGHT", " ", "h", "l"):
            d = -1 if k in ("LEFT", "h") else 1
            if rows[self.row:self.row + 1] == ["acts"]:
                self.act = 1 - self.act
            elif rows[:1] == ["lang"]:
                if m.lang_ru:
                    m.LANG = "en" if m.LANG == "ru" else "ru"
            elif rows:
                o = self.app.opt(rows[self.row])
                o.value = (o.value + d) % len(o.choices)

    def show(self):
        """until something is decided; returns it"""
        with Terminal() as term:
            while self.answer is None:
                now = time.monotonic()
                self.frame(now)
                try:
                    for k in term.events(1 / (10 if PLAIN else FPS) - (time.monotonic() - now)):
                        self.key(k)
                        if self.answer is not None:
                            break
                except (EOFError, OSError):
                    return "exit"
        return self.answer


# ---------------------------------------------------------------- while it installs
class Progress:
    """the strip on top stays, the log scrolls under it"""
    ROWS = 5

    def __init__(self, title, steps):
        self.title, self.steps, self.at, self.now = title, steps, -1, ""

    def __enter__(self):
        self.on = sys.stdout.isatty() and shutil.get_terminal_size().lines >= 16
        if self.on:
            sys.stdout.write("\033[2J")
            self.draw()
            sys.stdout.write(f"\033[{self.ROWS + 1};1H")
            sys.stdout.flush()
        return self

    def __exit__(self, *a):
        if self.on:
            sys.stdout.write("\0337\033[r\0338\033[0m")
            sys.stdout.flush()

    def step(self, name):
        name = name.split(" (")[0].split(":")[0]
        if name in self.steps:
            self.at = max(self.at, self.steps.index(name))
        self.now = name
        if self.on:
            self.draw()

    def draw(self):
        w, h = shutil.get_terminal_size()
        n = len(self.steps)
        seg = max(1, min(9, (w - 4) // n - 1))
        ground = m.bg(m.BG)
        bar = " ".join(m.fg(m.FG if i <= self.at else m.ALT) + "▀" * seg for i in range(n))
        name = T(self.now) if self.now in self.steps else ""
        head = "  " + m.fg(m.BRIGHT) + m.BOLD + "saltator" + m.R + ground + m.fg(m.DIM) + "  " + T(self.title) + ("  ·  " + m.fg(m.FG) + name if name else "")
        rows = ["", "  " + bar, "", head, ""]
        # the cursor stays where the log is; the region is set again in case the window changed its size
        out = f"\0337\033[{self.ROWS + 1};{h}r"
        for i, r in enumerate(rows[:self.ROWS]):
            out += f"\033[{i + 1};1H{m.R}{ground}\033[2K{r}{m.R}"
        sys.stdout.write(out + "\0338")
        sys.stdout.flush()


def news(ver):
    """what's new in this version, for the page after an update"""
    try:
        log = json.load(open(f"{m.REPO}/config/saltator/bar/changelog.json"))
        one = next(e for e in log if e["version"] == ver)
        return ["· " + (i.get(m.LANG) or i["en"]) for g in one["groups"] for i in g["items"]]
    except (OSError, ValueError, KeyError, StopIteration):
        return []


def run(installer):
    global m
    m = installer
    if not sys.stdin.isatty() or not sys.stdout.isatty():
        sys.exit("saltator installer: run it in a terminal")
    app = m.App()
    step = 0
    while True:
        what = Guide(app, step).show()
        step = 0
        if what == "exit":
            return
        if what.startswith("ask-"):
            what = what[4:]
            text = {"reinstall": "This wipes ~/.config/saltator (your settings are kept) and installs it again.",
                    "uninstall": "This removes saltator (configs, commands, login theme) and puts your old configs back. Your settings are kept in case you return."}[what]
            title = {"reinstall": "Reinstall?", "uninstall": "Uninstall?"}[what]
            if Guide(app, result=(title, [T(text)], [("no, go back", "no"), (f"yes, {what}", "yes!")])).show() != "yes!":
                continue
        fresh = not app.inst_ver
        ok, notes = m.act(app, what)
        notes = [re.split(r"  (?:Keys|Клавиши): ", n)[0] for n in notes]     # the page shows them itself
        if ok is None:          # it says why on the screen
            m.pause()
            continue
        if what == "uninstall":
            Guide(app, result=("Removed", notes + [T("packages, fonts and wallpapers stay. a backup is in ~/.local/share/saltator/backups.")], [("close", "exit")])).show()
            return
        lines = notes + [""] + ([k for k in KEYS] if fresh else news(app.ver))
        if Guide(app, result=("Done", lines, [("later", "exit"), ("reboot now", "reboot")] if fresh else [("close", "exit"), ("reboot now", "reboot")])).show() == "reboot":
            m.reboot()
        return
