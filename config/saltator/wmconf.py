"""Hyprland, niri and sway for the settings app: what binds.py and syscfg.py do on Umbriel, in their words.

Shortcuts are changed where they stand in the config (one per line). Monitors, mouse and keyboard go to a file of
their own, saltator-settings, that the config includes last; it is written whole from keys.json ("wm" > compositor).
Keys are named like Umbriel's everywhere here: Mod+Shift+Comma.
"""
import json
import os
import re
import shlex
import shutil
import subprocess

HOME = os.path.expanduser("~")
CONF = os.environ.get("XDG_CONFIG_HOME") or f"{HOME}/.config"
BACKUPS = f"{HOME}/.local/share/saltator/backups/system"
NAMES = {"hyprland": "Hyprland", "niri": "niri", "sway": "sway"}
# the configs with the shortcuts in them (the live one first), the settings file, and how it is included where
KEYS = {"hyprland": ["hypr/config/keybinds.lua"], "niri": ["niri/config.kdl", "niri/config.saltator.kdl"],
        "sway": ["sway/config", "sway/config.saltator"]}
MAIN = {"hyprland": ["hypr/hyprland.lua"], "niri": KEYS["niri"], "sway": KEYS["sway"]}
OWN = {"hyprland": "hypr/config/saltator-settings.lua", "niri": "niri/saltator-settings.kdl", "sway": "sway/saltator-settings"}
INCLUDE = {"hyprland": 'require("config/saltator-settings")', "niri": 'include optional=true "saltator-settings.kdl"',
           "sway": "include saltator-settings"}
REM = {"hyprland": "--", "niri": "//", "sway": "#"}


def compositor():
    e = os.environ
    return "hyprland" if e.get("HYPRLAND_INSTANCE_SIGNATURE") else "niri" if e.get("NIRI_SOCKET") else "sway" if e.get("SWAYSOCK") else "umbriel"


def run(*cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=10)
    except (OSError, subprocess.TimeoutExpired) as e:
        return subprocess.CompletedProcess(cmd, 1, "", str(e))


def ask(*cmd):
    try:
        return json.loads(run(*cmd).stdout)
    except ValueError:
        return None


def read(path):
    try:
        return open(path).read()
    except OSError:
        return ""


def write(path, text):
    path = os.path.realpath(path)
    keep = BACKUPS + path
    if os.path.exists(path) and not os.path.exists(keep):
        os.makedirs(os.path.dirname(keep), exist_ok=True)
        shutil.copy2(path, keep)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path + ".tmp", "w") as f:
        f.write(text)
    if os.path.exists(path):
        shutil.copymode(path, path + ".tmp")
    os.replace(path + ".tmp", path)


def key_files(c):
    """where the shortcuts are; [] when it's a config this can't read"""
    out = [p for p in (f"{CONF}/{f}" for f in KEYS[c]) if os.path.exists(p)]
    return out if out and out[0].endswith(KEYS[c][0]) and binds(c, read(out[0]).split("\n")) else []


def change(c, new):
    """write {path: text}; if the compositor wouldn't take it, put everything back. returns an error or \"\""""
    old = {p: read(p) if os.path.exists(p) else None for p in new}
    for p, t in new.items():
        if t != old[p]:
            write(p, t)
    main, err = f"{CONF}/{MAIN[c][0]}", ""
    check = {"niri": ("niri", "validate", "-c", main), "sway": ("sway", "-C", "-c", main)}.get(c)
    if check and shutil.which(c) and (c == "niri" or compositor() == c) and run(*check).returncode:
        def put(texts):
            for p, t in texts.items():
                if t is not None:
                    write(p, t)
                elif os.path.exists(p):
                    os.unlink(p)
        put(old)
        if not run(*check).returncode:
            err = f"{c} doesn't take that"
        else:
            put(new)       # it had errors before this already
    if not err and compositor() == c:
        run(*{"hyprland": ("hyprctl", "reload"), "niri": ("niri", "msg", "action", "load-config-file"), "sway": ("swaymsg", "reload")}[c])
    return err


# ---- shortcuts
MODS = {"$mod": "Mod", "mod": "Mod", "super": "Mod", "mod4": "Mod", "win": "Mod", "ctrl": "Ctrl", "control": "Ctrl",
        "alt": "Alt", "mod1": "Alt", "shift": "Shift"}
# Umbriel's names of the keys that xkb calls something else than the same word in small letters
XKB = {"Backspace": "BackSpace", "BracketLeft": "bracketleft", "BracketRight": "bracketright", "Minus": "minus", "Equal": "equal",
       "Semicolon": "semicolon", "Apostrophe": "apostrophe", "Grave": "grave", "Backslash": "backslash", "Comma": "comma",
       "Period": "period", "Slash": "slash", "Space": "space"}
FROM_XKB = {v.lower(): k for k, v in XKB.items()}


def name_in(parts):
    """the compositor's words for a key -> Mod+Shift+Comma"""
    mods = [MODS.get(p.lower(), p) for p in parts[:-1]]
    k = parts[-1]
    return "+".join([m for m in ("Mod", "Ctrl", "Alt", "Shift") if m in mods] + [m for m in mods if m not in ("Mod", "Ctrl", "Alt", "Shift")]
                    + [k.upper() if len(k) == 1 else FROM_XKB.get(k.lower(), k)])


def name_out(c, key, mod="$mod"):
    *mods, k = key.split("+")
    k = XKB.get(k, k)
    if c == "sway":
        return "+".join([mod if m == "Mod" else m for m in mods] + [k.lower() if len(k) == 1 else k])
    if c == "niri":
        return "+".join(mods + [k])
    rest = " + ".join([m.upper() for m in mods if m != "Mod"] + [k])
    return ("M .. " if "Mod" in mods else "") + json.dumps(rest)


SWAY = re.compile(r"^()(#\s*)?(bindsym\s+(?:--\S+\s+)*)(\S+)(\s+)(\S.*)$")
NIRI = re.compile(r"^(\s*)(//\s*)?()([A-Za-z0-9_+:]+)((?:\s+[\w-]+=(?:\"[^\"]*\"|[^\s{]+))*\s*)(\{.*\})\s*$")
HYPR = re.compile(r'^()(--\s*)?(hl\.bind\()((?:M \.\. )?"[^"]*")(,\s*)(.+\))\s*$')
HYPR_MEDIA = re.compile(r'^(\s+)(--\s*)?(\{\s*)((?:M \.\. )?"[^"]*")(,\s*)("(?:[^"\\]|\\.)*",\s*(?:true|false)\s*\},?)\s*$')


def words(text):
    try:
        return shlex.split(text)
    except ValueError:
        return []


def action_of(c, text, sets):
    """what a bind does; "spawn COMMAND" for commands, like on Umbriel"""
    text = text.strip()
    if c == "sway":
        text = re.sub(r"(?<!\$)\$(\w+)", lambda m: sets.get(m[1], m[0]), text)
        if text.startswith("exec "):
            cmd = re.sub(r"^exec\s+(--no-startup-id\s+)?", "", text)
            w = words(cmd) if cmd.startswith("sh -c '") else []
            return "spawn " + (w[2].replace("$$", "$") if len(w) == 3 else cmd)
        return text
    if c == "niri":
        text = text[1:-1].strip().rstrip(";").strip()
        m = re.match(r"spawn(-sh)?\s+(\".*)$", text)
        return "spawn " + " ".join(words(m[2])) if m else text
    if text.startswith('"'):
        return "spawn " + words(text.split('",')[0] + '"')[0]
    text = text[:-1].strip()
    if text == "run(term)":
        return "spawn saltator term"
    m = re.match(r'run\(("(?:[^"\\]|\\.)*")\)$', text)
    if m:
        try:
            return "spawn " + json.loads(m[1])
        except ValueError:
            pass
    return text


def parsed(c, line, depth):
    if c == "sway":
        return SWAY.match(line) if depth == 0 else None
    if c == "niri":
        return NIRI.match(line) if depth == 1 else None
    return HYPR.match(line) or HYPR_MEDIA.match(line)


def binds(c, lines):
    """[(index, key, action, off)]; the game mode's own ones left out"""
    out, depth, inside, sets = [], 0, False, {}
    for i, ln in enumerate(lines):
        if c == "sway" and (m := re.match(r"set\s+\$(\w+)\s+(.+)$", ln)):
            sets[m[1]] = m[2].strip()
        bare = ln.strip()
        if c == "niri" and depth == 0:
            inside = bare.startswith("binds")
        m = parsed(c, ln, depth) if c != "niri" or inside else None
        if m:
            raw = json.loads(m[4].removeprefix("M .. ")).replace(" ", "") if c == "hyprland" else m[4]
            parts = (["Mod"] if m[4].startswith("M ..") else []) + raw.split("+")
            act = action_of(c, m[6], sets)
            if act and all(parts) and not parts[-1].startswith("mouse:") and (c != "sway" or "$" not in parts[-1]):
                out.append((i, name_in(parts), act, bool(m[2])))
        elif not bare.startswith(REM[c]) and c != "hyprland":
            depth += ln.count("{") - ln.count("}")
    return out


def set_key(c, lines, i, new):
    m = next(m for d in (0, 1) if (m := parsed(c, lines[i], d)))
    indent, _, head, key, gap, rest = m.groups()
    if new:
        lines[i] = f"{indent}{head}{name_out(c, new, sway_mod(lines))}{gap}{rest}"
    elif not m[2]:
        lines[i] = f"{indent}{REM[c]} {head}{key}{gap}{rest}"


def sway_mod(lines):
    return "$mod" if any(re.match(r"set\s+\$mod\s", ln) for ln in lines) else "Mod4"


def add_line(c, lines, key, cmd):
    """a shortcut that runs cmd, after the others"""
    k, text = name_out(c, key, sway_mod(lines)), json.dumps(cmd, ensure_ascii=False)
    if c == "sway":
        # , ; and $ mean something to sway itself
        run_ = "sh -c " + shlex.quote(cmd.replace("$", "$$")) if re.search(r"[;,$\"'\\#\[\]]", cmd) else cmd
        new = f"bindsym --no-repeat {k} exec {run_}"
        at = next((i for i, ln in enumerate(lines) if ln.startswith("include saltator-")), len(lines))
    elif c == "niri":
        new = f"    {k} repeat=false {{ spawn-sh {text}; }}"
        depth, at, inside = 0, len(lines), False
        for i, ln in enumerate(lines):
            if depth == 0 and ln.strip().startswith("binds"):
                inside = True
            if not ln.strip().startswith("//"):
                depth += ln.count("{") - ln.count("}")
            if inside and depth == 0:
                at = i
                break
    else:
        new = f"hl.bind({k}, run({text}))"
        at = len(lines)
    while at > 0 and not lines[at - 1].strip():
        at -= 1
    pad = "    " if c == "niri" else ""
    title = f"{pad}{REM[c]} Custom (from saltator settings)"
    lines[at:at] = ([] if title in lines else ["", title]) + [new] + ([""] if c == "sway" and at < len(lines) and lines[at].strip() else [])


SAYS = [   # (how the action looks, group, words)
    (r"kill$|close-window|hl\.dsp\.window\.close", "windows", "close window"),
    (r"exit$|quit\b|hl\.dsp\.exit", "apps & shell", "log out"),
    (r"reload$", "apps & shell", "reload the config"),
    (r"mode game$|hl\.dsp\.submap", "apps & shell", "game mode"),
    (r"show-hotkey-overlay", "apps & shell", "show all keybinds"),
    (r"toggle-keyboard-shortcuts-inhibit", "apps & shell", "pass all keys to the app"),
    (r"toggle-overview", "windows", "overview"),
    (r"maximize-column|.*mode = \"maximized\"", "windows", "maximize window"),
    (r"fullscreen|hl\.dsp\.window\.fullscreen", "windows", "fullscreen"),
    (r"floating toggle|toggle-window-floating|hl\.dsp\.window\.float", "windows", "float / tile window"),
    (r"layout toggle|toggle-column-tabbed-display|hl\.dsp\.layout", "windows", "switch tiling layout"),
    (r"switch-preset-column-width", "windows", "next column width"),
    (r"resize shrink width|set-column-width \"-|.*resize.*x = -", "windows", "narrower window"),
    (r"resize grow width|set-column-width \"\+|.*resize.*x = [1-9]", "windows", "wider window"),
    (r"resize shrink height|set-window-height \"-|.*resize.*y = -", "windows", "shorter window"),
    (r"resize grow height|set-window-height \"\+|.*resize.*y = [1-9]", "windows", "taller window"),
    (r"function\(\) go\(.*- 1|focus-workspace-up", "workspaces", "previous workspace"),
    (r"function\(\) go\(.*\+ 1|focus-workspace-down", "workspaces", "next workspace"),
    (r"function\(\) send\(.*- 1|move-column-to-workspace-up", "workspaces", "move window to the previous workspace"),
    (r"function\(\) send\(.*\+ 1|move-column-to-workspace-down", "workspaces", "move window to the next workspace"),
]


def say(action):
    """(group, words) for an action that isn't a command"""
    for pat, group, text in SAYS:
        if re.match(pat, action):
            return group, text
    if m := re.match(r"(?:workspace number|focus-workspace) (\d+)$", action):
        return "workspaces", "go to workspace " + m[1]
    if m := re.match(r"move(?: container to workspace number|-column-to-workspace) (\d+)$", action):
        return "workspaces", "move window to workspace " + m[1]
    if m := re.match(r"(focus|move)\b.*?\b(left|right|up|down)\b", action) or re.match(r"hl\.dsp\.(focus|window\.move)\(.*direction = \"(\w+)\"", action):
        way = {"l": "left", "r": "right", "u": "up", "d": "down"}.get(m[2], m[2])
        return "windows", ("focus " if m[1] == "focus" else "move window ") + way
    return "windows", action.replace("-", " ")


# ---- mouse, touchpad, keyboard: the names of the settings page are Umbriel's
def body(text, name):
    """what's in `name { }` of a KDL text, the last one"""
    out = ""
    for m in re.finditer(rf"(?m)(?:^|[{{;])\s*{name}\s*\{{", text):
        depth, i = 1, m.end()
        while i < len(text) and depth:
            depth += {"{": 1, "}": -1}.get(text[i], 0)
            i += 1
        out += text[m.end():i - 1] + "\n"
    return out


def inputs(c, saved):
    """what's set now, as far as it can be told; the page's own changes (saved) last"""
    out = {"mouse": {}, "touchpad": {}, "keyboard": {}}
    if c == "hyprland":
        def opt(name):
            o = ask("hyprctl", "getoption", "input:" + name, "-j") or {}
            return next((o[k] for k in ("str", "float", "int", "bool") if k in o), None)
        for sect, key, name in (("mouse", "sensitivity", "sensitivity"), ("mouse", "accel_profile", "accel_profile"),
                                ("mouse", "natural_scroll", "natural_scroll"), ("mouse", "left_handed", "left_handed"),
                                ("touchpad", "tap", "touchpad:tap-to-click"), ("touchpad", "natural_scroll", "touchpad:natural_scroll"),
                                ("touchpad", "disable_while_typing", "touchpad:disable_while_typing"), ("keyboard", "layout", "kb_layout"),
                                ("keyboard", "options", "kb_options"), ("keyboard", "repeat_delay", "repeat_delay"), ("keyboard", "repeat_rate", "repeat_rate")):
            v = opt(name)
            if v not in (None, "", "[[EMPTY]]"):
                out[sect][key] = v
    elif c == "sway":
        for d in ask("swaymsg", "-r", "-t", "get_inputs") or []:
            lib, sect = d.get("libinput", {}), {"pointer": "mouse", "touchpad": "touchpad", "keyboard": "keyboard"}.get(d.get("type"))
            if sect == "keyboard":
                out[sect].update({k: d[k] for k in ("repeat_delay", "repeat_rate") if k in d})
            elif sect:
                for key, name in (("sensitivity", "accel_speed"), ("accel_profile", "accel_profile"), ("natural_scroll", "natural_scroll"),
                                  ("left_handed", "left_handed"), ("tap", "tap"), ("disable_while_typing", "dwt")):
                    if name in lib:
                        out[sect][key] = lib[name] == "enabled" if lib[name] in ("enabled", "disabled") else lib[name]
        text = "".join(read(f"{CONF}/sway/{f}") + "\n" for f in ("config", "saltator-local"))
        for key, name in (("layout", "xkb_layout"), ("options", "xkb_options")):
            hit = re.findall(rf"(?m)^[^#\n]*\b{name}\s+\"?([^\s\"]+)", text)
            if hit:
                out["keyboard"][key] = hit[-1]
    elif c == "niri":
        text = re.sub(r"(?m)^\s*//.*$", "", "".join(read(f"{CONF}/niri/{f}") + "\n" for f in ("config.kdl", "saltator-local.kdl")))
        text = body(text, "input")
        for sect in ("mouse", "touchpad"):
            t = body(text, sect)
            for key, name in (("natural_scroll", "natural-scroll"), ("left_handed", "left-handed"), ("tap", "tap"), ("disable_while_typing", "dwt")):
                if (sect, key) not in (("mouse", "tap"), ("mouse", "disable_while_typing"), ("touchpad", "left_handed")):
                    out[sect][key] = bool(re.search(rf"(?m)(^|;)\s*{name}\s*(;|$)", t))
            if m := re.findall(r"accel-speed\s+(-?[\d.]+)", t):
                out[sect]["sensitivity"] = float(m[-1])
            if m := re.findall(r"accel-profile\s+\"(\w+)\"", t):
                out[sect]["accel_profile"] = m[-1]
        t = body(text, "keyboard")
        for key, pat in (("layout", r"\blayout\s+\"([^\"]+)\""), ("options", r"\boptions\s+\"([^\"]+)\""),
                         ("repeat_delay", r"repeat-delay\s+(\d+)"), ("repeat_rate", r"repeat-rate\s+(\d+)")):
            if m := re.findall(pat, t):
                out["keyboard"][key] = int(m[-1]) if m[-1].isdigit() else m[-1]
    for path, v in saved.items():
        sect, key = path.split(".", 1)
        out.setdefault(sect, {})[key] = v
    return out


def bad_input(path, v):
    """values end up in a config: only what the page can send"""
    ok = {"sensitivity": lambda: isinstance(v, (int, float)) and not isinstance(v, bool) and -1 <= v <= 1,
          "accel_profile": lambda: v in ("flat", "adaptive"),
          "layout": lambda: isinstance(v, str) and re.fullmatch(r"[A-Za-z0-9_,()-]+", v),
          "options": lambda: isinstance(v, str) and re.fullmatch(r"[A-Za-z0-9_:,]*", v),
          "repeat_delay": lambda: type(v) is int and 0 < v < 5000, "repeat_rate": lambda: type(v) is int and 0 < v < 500}
    sect, _, key = path.partition(".")
    if sect not in ("mouse", "touchpad", "keyboard") or not ok.get(key, lambda: isinstance(v, bool))():
        return "that isn't a value for " + path
    return ""


def input_text(c, saved):
    yes = {"sway": {True: "enabled", False: "disabled"}, "hyprland": {True: "true", False: "false"}}.get(c, {})
    val = lambda v: yes[v] if isinstance(v, bool) and yes else str(v)
    out = []
    if c == "sway":
        names = {"sensitivity": "pointer_accel", "disable_while_typing": "dwt", "layout": "xkb_layout", "options": "xkb_options"}
        for path, v in saved.items():
            sect, key = path.split(".", 1)
            out.append(f"input type:{'pointer' if sect == 'mouse' else sect} {names.get(key, key)} " + (val(v) or '""'))
    elif c == "hyprland":
        names = {"tap": '["tap_to_click"]', "layout": "kb_layout", "options": "kb_options"}
        top, pad = [], []
        for path, v in saved.items():
            sect, key = path.split(".", 1)
            line = f"{names.get(key, key)} = {json.dumps(v)}"
            if path == "touchpad.sensitivity":
                for d in (ask("hyprctl", "devices", "-j") or {}).get("mice", []):
                    if "touchpad" in d["name"]:
                        out.append(f"hl.device({{ name = {json.dumps(d['name'])}, sensitivity = {json.dumps(v)} }})")
            else:
                (pad if sect == "touchpad" else top).append(line)
        if pad:
            top.append("touchpad = { " + ", ".join(pad) + " }")
        if top:
            out.insert(0, "hl.config({ input = { " + ", ".join(top) + " } })")
    elif saved:
        # niri may take a later mouse { } for the whole truth: every value of a section that has a change
        now = inputs(c, saved)
        for sect in ("mouse", "touchpad", "keyboard"):
            if not any(p.startswith(sect + ".") for p in saved):
                continue
            names = {"sensitivity": "accel-speed", "accel_profile": "accel-profile", "natural_scroll": "natural-scroll",
                     "left_handed": "left-handed", "disable_while_typing": "dwt", "repeat_delay": "repeat-delay", "repeat_rate": "repeat-rate"}
            rows, xkb = [], []
            for key, v in now[sect].items():
                if key in ("layout", "options"):
                    xkb.append(f"{key} {json.dumps(v)}")
                elif v is not False:
                    rows.append(names.get(key, key) + ("" if v is True else " " + json.dumps(v)))
            if xkb:
                rows.append("xkb { " + "; ".join(xkb) + "; }")
            out += [f"    {sect} {{", *(f"        {r}" for r in rows), "    }"]
        out = ["input {", *out, "}"]      # one block: it takes no second one in a file
    return out


def niri_flags(text, saved):
    """niri has switches that are only ever on: one turned off here has to go from the config itself"""
    names = {"natural_scroll": "natural-scroll", "left_handed": "left-handed", "tap": "tap", "disable_while_typing": "dwt"}
    off = {(p.split(".")[0], names[p.split(".")[1]]) for p, v in saved.items() if v is False and p.split(".")[1] in names}
    lines, path = text.split("\n"), []
    for i, ln in enumerate(lines):
        bare = ln.strip()
        if bare.startswith("//"):
            continue
        if path[:1] == ["input"] and len(path) == 2 and (path[1], bare.rstrip(";")) in off:
            lines[i] = ln.replace(bare, "// " + bare)
        for ch in re.findall(r"([\w-]*)[^{}]*(\{)|(\})", bare):
            path = path + [ch[0]] if ch[1] else path[:-1]
    return "\n".join(lines)


# ---- monitors
TURN = ["normal", "90", "180", "270", "flipped", "flipped-90", "flipped-180", "flipped-270"]


def monitors(c):
    """syscfg.py's list, from the compositor"""
    raw = []
    if c == "sway":
        for o in ask("swaymsg", "-r", "-t", "get_outputs") or []:
            modes = [(m["width"], m["height"], m["refresh"]) for m in o.get("modes", [])]
            cur = o.get("current_mode") or {}
            raw.append({"name": o["name"], "make": o, "on": o["active"], "modes": modes, "cur": (cur["width"], cur["height"], cur["refresh"]) if cur.get("width") else None,
                        "scale": o.get("scale"), "transform": o.get("transform"), "vrr": "always" if o.get("adaptive_sync_status") == "enabled" else "disabled",
                        "x": o["rect"]["x"], "y": o["rect"]["y"], "vrrs": ["disabled", "always"]})
    elif c == "niri":
        for name, o in (ask("niri", "msg", "--json", "outputs") or {}).items():
            modes, l = [(m["width"], m["height"], m["refresh_rate"]) for m in o["modes"]], o.get("logical") or {}
            raw.append({"name": name, "make": o, "on": bool(l), "modes": modes, "cur": modes[o["current_mode"]] if o.get("current_mode") is not None else None,
                        "scale": l.get("scale"), "transform": str(l.get("transform", "normal")).lower().replace("flipped9", "flipped-9").replace("flipped1", "flipped-1").replace("flipped2", "flipped-2"),
                        "vrr": "always" if o.get("vrr_enabled") else "disabled", "x": l.get("x", 0), "y": l.get("y", 0), "vrrs": ["disabled", "always"]})
    else:
        for o in ask("hyprctl", "monitors", "all", "-j") or []:
            modes = [(int(m[1]), int(m[2]), round(float(m[3]) * 1000)) for m in (re.match(r"(\d+)x(\d+)@([\d.]+)", x) for x in o.get("availableModes", [])) if m]
            on, cur = not o.get("disabled"), (o["width"], o["height"], round(o["refreshRate"] * 1000))
            near = [m for m in modes if m[:2] == cur[:2] and abs(m[2] - cur[2]) < 100]
            raw.append({"name": o["name"], "make": o, "on": on, "modes": modes, "cur": (near[0] if near else cur) if on and cur[0] else None,
                        "scale": o.get("scale"), "transform": TURN[o.get("transform", 0)], "vrr": "always" if o.get("vrr") else "disabled",
                        "x": o.get("x", 0), "y": o.get("y", 0), "vrrs": ["disabled", "fullscreen", "always"]})
    out = []
    for r in raw:
        cur = r["cur"] or (r["modes"] or [(1920, 1080, 60000)])[0]
        modes, seen = [], set()
        for m in [cur] + sorted(r["modes"], reverse=True):
            k = (m[0], m[1], round(m[2] / 1000))
            if k not in seen:
                seen.add(k)
                modes.append({"w": m[0], "h": m[1], "mhz": m[2]})
        modes.sort(key=lambda m: (-m["w"] * m["h"], -m["w"], -m["mhz"]))
        scale = r["scale"] if (r["scale"] or 0) > 0 else 1
        out.append({"name": r["name"], "id": "", "label": " ".join(f"{r['make'].get('make') or ''} {r['make'].get('model') or ''}".split()),
                    "enabled": r["on"], "modes": modes, "w": cur[0], "h": cur[1], "mhz": cur[2], "scale": round(scale, 3),
                    "transform": r["transform"] or "normal", "vrr": r["vrr"], "vrrs": r["vrrs"], "x": max(r["x"], -99999), "y": max(r["y"], -99999)})
    return out


def sized(t):
    """1920x1080@59.94 with the three digits the compositors compare"""
    m = re.match(r"(\d+x\d+)(?:@([\d.]+))?$", t["mode"])
    return m[1], f"{float(m[2]):.3f}" if m[2] else ""


def monitor_line(c, name, t):
    size, rate = sized(t)
    x, y = t["position"]
    q = json.dumps(name)
    if c == "sway":
        if not t["enabled"]:
            return f"output {q} disable"
        return f"output {q} enable mode {size}{'@' + rate + 'Hz' if rate else ''} position {x} {y} scale {t['scale']} transform {t['transform']} " \
               f"adaptive_sync {'off' if t['vrr'] == 'disabled' else 'on'}"
    if c == "niri":
        if not t["enabled"]:
            return f"output {q} {{\n    off\n}}"
        vrr = {"always": "    variable-refresh-rate\n", "fullscreen": "    variable-refresh-rate on-demand=true\n"}.get(t["vrr"], "")
        return f'output {q} {{\n    mode "{size}{"@" + rate if rate else ""}"\n    scale {t["scale"]}\n    position x={x} y={y}\n' \
               f'    transform "{t["transform"]}"\n{vrr}}}'
    if not t["enabled"]:
        return f"hl.monitor({{ output = {q}, disabled = true }})"
    return f'hl.monitor({{ output = {q}, disabled = false, mode = "{size}{"@" + rate if rate else ""}", position = "{x}x{y}", scale = "{t["scale"]}", ' \
           f'transform = {TURN.index(t["transform"])}, vrr = {["disabled", "always", "fullscreen"].index(t["vrr"])} }})'


def live(c, setup):
    """monitors on first, off last; nothing is saved"""
    err = ""
    for name, t in sorted(setup.items(), key=lambda kv: not kv[1]["enabled"]):
        if t["transform"] not in TURN:
            return "no such rotation: " + str(t["transform"])
        if c == "sway":
            rs = [run("swaymsg", monitor_line(c, name, t))]
        elif c == "hyprland":
            rs = [run("hyprctl", "eval", monitor_line(c, name, t))]
        elif not t["enabled"]:
            rs = [run("niri", "msg", "output", name, "off")]
        else:
            size, rate = sized(t)
            say_ = lambda *a: run("niri", "msg", "output", name, *a)
            rs = [say_("on"), say_("mode", size + ("@" + rate if rate else "")), say_("scale", str(t["scale"])), say_("transform", t["transform"]),
                  say_("position", "set", "--", *map(str, t["position"]))]
            if any(m["name"] == name and m["vrr"] != t["vrr"] for m in monitors(c)):
                rs.append(say_("vrr", "off" if t["vrr"] == "disabled" else "on"))
        for r in rs:
            text = (r.stderr or r.stdout).strip()
            if r.returncode or (c == "hyprland" and text != "ok"):
                err = err or text.split("\n")[0][:200] or f"{NAMES[c]} didn't answer"
    return err


# ---- the settings file
def settings_text(c, j):
    return "\n".join([f"{REM[c]} written by saltator (settings > Monitors, Mouse & keyboard): change it there, this file is replaced",
                      *[monitor_line(c, n, t) for n, t in j.get("output", {}).items()], *input_text(c, j.get("input", {})), ""])


def save_settings(c, j):
    """j = {"output": {name: table}, "input": {path: value}} into saltator-settings; returns an error or \"\""""
    mains = [p for p in (f"{CONF}/{f}" for f in MAIN[c]) if os.path.exists(p)]
    if not mains or not mains[0].endswith(MAIN[c][0]):
        return f"no {NAMES[c]} config ({MAIN[c][0]}) to edit"
    new = {f"{CONF}/{OWN[c]}": settings_text(c, j)}
    for p in mains:
        t = read(p)
        if c == "niri":
            t = niri_flags(t, j.get("input", {}))
        if INCLUDE[c] not in t.split("\n"):
            t = t.rstrip("\n") + "\n" + INCLUDE[c] + "\n"
        new[p] = t
    return change(c, new)
