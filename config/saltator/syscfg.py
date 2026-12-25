#!/usr/bin/env python3
"""Monitors, autostart, default apps, fonts, icons and cursor for the settings app.

  syscfg.py list                        JSON: everything the pages show
  syscfg.py try JSON                    monitors: apply [{name, enabled, mode, position, scale, transform, vrr}] live
                                        for 15 s; a guard process puts the old setup back unless `keep` comes
  syscfg.py keep | revert               ... save it to the config / go back now
  syscfg.py autostart on|off|remove ID  ~/.config/autostart (ID = file name)
  syscfg.py autostart add APPID | cmd NAME COMMAND
  syscfg.py default KIND APPID          default app (browser, files, terminal, images, ...)
  syscfg.py font app|mono|term FAMILY SIZE
  syscfg.py textscale N | icons THEME | cursor THEME|auto SIZE
  syscfg.py corners PX                  how round windows are
  syscfg.py apply                       monitors and corners again, after an update replaced the Umbriel configs
  syscfg.py run-autostart               start the autostart apps (sessions without systemd)

The first change to a file keeps a copy of it in ~/.local/share/saltator/backups/system.
"""
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
import wmconf

HOME = os.path.expanduser("~")
CONF = os.environ.get("XDG_CONFIG_HOME") or f"{HOME}/.config"
DATA = os.environ.get("XDG_DATA_HOME") or f"{HOME}/.local/share"
SALTATOR = f"{HOME}/.config/saltator"
UMB = f"{HOME}/.config/umbriel"
JOURNAL = f"{SALTATOR}/keys.json"      # shared with binds.py: what to put back after an update
BACKUPS = f"{HOME}/.local/share/saltator/backups/system"
TRIAL = f"{os.environ.get('XDG_RUNTIME_DIR') or '/tmp'}/saltator-monitors-{os.getuid()}.json"
SECONDS = 15
AUTO = f"{CONF}/autostart"
DATA_DIRS = [DATA] + [d for d in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if d]
CONF_DIRS = [d for d in (os.environ.get("XDG_CONFIG_DIRS") or "/etc/xdg").split(":") if d]
DESKTOPS = [d for d in (os.environ.get("XDG_CURRENT_DESKTOP") or "umbriel").split(":") if d]


# ---- files
def read(path):
    try:
        with open(path, encoding="utf-8", errors="surrogateescape") as f:
            return f.read()
    except OSError:
        return ""


def write(path, text):
    path = os.path.realpath(path)     # keep symlinked dotfiles links
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if os.path.exists(path):
        keep = BACKUPS + path
        if not os.path.exists(keep):
            os.makedirs(os.path.dirname(keep), exist_ok=True)
            shutil.copy2(path, keep)
    with open(path + ".tmp", "w", encoding="utf-8", errors="surrogateescape") as f:
        f.write(text)
    if os.path.exists(path):
        shutil.copymode(path, path + ".tmp")
    os.replace(path + ".tmp", path)


def ini_set(path, section, values):
    """key=value lines inside [section], the rest of the file untouched; a value of None drops the key"""
    lines = read(path).split("\n")
    if lines and lines[-1] == "":
        lines.pop()
    head = f"[{section}]"
    at = next((i for i, ln in enumerate(lines) if ln.strip() == head), None)
    if at is None:
        lines += ([""] if lines else []) + [head]
        at = len(lines) - 1
    for k, v in values.items():
        end = next((i for i in range(at + 1, len(lines)) if lines[i].startswith("[")), len(lines))
        hit = [i for i in range(at + 1, end) if lines[i].split("=", 1)[0].strip() == k and "=" in lines[i]]
        if v is None:
            for i in reversed(hit):
                del lines[i]
        elif hit:
            lines[hit[0]] = f"{k}={v}"
        else:
            while end > at + 1 and not lines[end - 1].strip():
                end -= 1
            lines.insert(end, f"{k}={v}")
    write(path, "\n".join(lines) + "\n")


def run(*cmd, **kw):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=10, **kw)
    except (OSError, subprocess.TimeoutExpired):
        return subprocess.CompletedProcess(cmd, 127, "", "")


def gset(key, value):
    run("gsettings", "set", "org.gnome.desktop.interface", key, value)


def gget(key):
    out = run("gsettings", "get", "org.gnome.desktop.interface", key).stdout.strip()
    return out[1:-1] if out[:1] == "'" else out


def settings():
    try:
        return json.loads(read(f"{SALTATOR}/settings.json"))
    except ValueError:
        return {}


# ---- monitors (Umbriel; the others: wmconf.py)
def outputs():
    try:
        return json.loads(run("umbriel", "outputs", "--json").stdout)
    except ValueError:
        return []


def out_conf(name):
    try:
        return json.loads(run("umbriel", "config", "get", f"output.{name}").stdout)
    except ValueError:
        return {}


def hz(mhz):
    return f"{mhz / 1000:.3f}".rstrip("0").rstrip(".")


def monitors():
    if compositor() != "umbriel":
        return wmconf.monitors(compositor())
    out = []
    for o in outputs():
        conf = out_conf(o["name"]) or out_conf(json.dumps(o.get("config_name") or o["name"]))
        cur = next((m for m in o["modes"] if m["current"]), None)
        want = re.match(r"(\d+)x(\d+)(?:@([\d.]+))?$", str(conf.get("mode", "")))
        if not cur and want:      # switched off: what it would come back with
            cur = {"width": int(want[1]), "height": int(want[2]), "refresh_mhz": int(float(want[3] or 60) * 1000)}
        cur = cur or next((m for m in o["modes"] if m["preferred"]), None) or {"width": 1920, "height": 1080, "refresh_mhz": 60000}
        modes, seen = [], set()
        for m in [cur] + sorted(o["modes"], key=lambda m: (-m["width"] * m["height"], -m["width"], -m["refresh_mhz"])):
            k = (m["width"], m["height"], round(m["refresh_mhz"] / 1000))
            if k not in seen:     # 59.94 / 60 count as one, whichever is in use wins
                seen.add(k)
                modes.append({"w": m["width"], "h": m["height"], "mhz": m["refresh_mhz"]})
        modes.sort(key=lambda m: (-m["w"] * m["h"], -m["w"], -m["mhz"]))
        pos = o.get("position") or {}
        saved = conf.get("position") or [0, 0]
        out.append({"name": o["name"], "id": o.get("config_name") or "", "label": " ".join(f"{o.get('make', '')} {o.get('model', '')}".split()),
                    "enabled": o["enabled"], "modes": modes, "w": cur["width"], "h": cur["height"], "mhz": cur["refresh_mhz"],
                    "scale": o.get("scale") or 1, "transform": o.get("transform") or "normal", "vrr": conf.get("vrr") or "disabled",
                    "x": pos.get("x", 0) if o["enabled"] else saved[0], "y": pos.get("y", 0) if o["enabled"] else saved[1]})
    return out


def table(m):
    """one monitor from the page / monitors() as Umbriel's [output.X] keys"""
    mode = f"{int(m['w'])}x{int(m['h'])}" + (f"@{hz(m['mhz'])}" if m["mhz"] else "")
    return {"enabled": bool(m["enabled"]), "mode": mode, "position": [int(m["x"]), int(m["y"])],
            "scale": round(float(m["scale"]), 3), "transform": m["transform"], "vrr": m["vrr"]}


def toml(v):
    return str(v).lower() if isinstance(v, bool) else json.dumps(v)


def live(setup):
    """monitors on first, off last: there's always one on"""
    if compositor() != "umbriel":
        return wmconf.live(compositor(), setup)
    err = ""
    for name, t in sorted(setup.items(), key=lambda kv: not kv[1]["enabled"]):
        r = run("umbriel", "config", "set", f"output.{name}", "{" + ", ".join(f"{k} = {toml(v)}" for k, v in t.items()) + "}")
        if r.returncode:
            err = err or (r.stderr or r.stdout).strip() or "Umbriel didn't answer"
    return err


def forget(names):
    if compositor() != "umbriel":
        return
    for n in names:
        run("umbriel", "config", "unset", f"output.{n}")


def trial():
    try:
        return json.loads(read(TRIAL))
    except ValueError:
        return None


def try_monitors(new):
    known = {m["name"]: m for m in monitors()}
    new = [m for m in new if m["name"] in known]
    if not any(m["enabled"] for m in new):
        return "one monitor has to stay on"
    old = trial()        # trying again before answering: still go back to the real old setup
    t = {"token": f"{os.getpid()}-{time.time()}", "old": old["old"] if old else {n: table(m) for n, m in known.items()},
         "new": {m["name"]: table(m) for m in new}, "ids": {n: m["id"] for n, m in known.items()}}
    fd = os.open(TRIAL + ".tmp", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as f:
        json.dump(t, f)
    os.replace(TRIAL + ".tmp", TRIAL)
    # its own process: goes back even if the shell dies meanwhile
    subprocess.Popen([sys.executable, "-I", os.path.abspath(__file__), "guard", t["token"]], start_new_session=True,
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    err = live(t["new"])
    if err:
        revert()
    return err


def revert():
    t = trial()
    if t:
        os.unlink(TRIAL)
        # said out loud first: keys the config doesn't have would stay as they are after an unset
        live(t["old"])
        forget(t["old"])


def save_output(path, names, values, create):
    lines = read(path).split("\n")
    heads = [h for n in names if n for h in (f"[output.{n}]", f"[output.{json.dumps(n)}]")]
    at = next((i for i, ln in enumerate(lines) if ln.split("#")[0].strip() in heads), None)
    if at is None:
        if not create:
            return False
        last = [i for i, ln in enumerate(lines) if ln.startswith("[output.")]
        if last:     # after the last monitor
            i = last[-1] + 1
            while i < len(lines) and lines[i].strip() and not lines[i].startswith(("[", "#")):
                i += 1
        else:        # before the input settings, or at the end
            i = next((i for i, ln in enumerate(lines) if ln.startswith("[input")), len(lines))
            while i > 0 and i < len(lines) and lines[i - 1].startswith("#"):
                i -= 1
        lines[i:i] = ([""] if last else []) + [f"[output.{names[0]}]"] + [f"{k} = {toml(v)}" for k, v in values.items()] + ([] if last else [""])
    else:
        for k, v in values.items():
            end = next((i for i in range(at + 1, len(lines)) if lines[i].startswith("[")), len(lines))
            hit = next((i for i in range(at + 1, end) if re.match(rf"\s*{k}\s*=", lines[i])), None)
            if hit is not None:
                lines[hit] = f"{k} = {toml(v)}"
            else:
                i = at + 1
                while i < end and lines[i].strip() and not lines[i].startswith("#"):
                    i += 1
                lines.insert(i, f"{k} = {toml(v)}")
    write(path, "\n".join(lines))
    return True


def save_outputs(setup, ids):
    for name, t in setup.items():
        names = [name, ids.get(name, "")]
        local = f"{UMB}/saltator-local.toml"      # hand-made monitors live there
        mine = os.path.exists(local) and save_output(local, names, t, False)
        for f in ("config.toml", "config.saltator.toml"):
            if os.path.exists(f"{UMB}/{f}"):
                save_output(f"{UMB}/{f}", names, t, not mine)


def journal(change=None):
    try:
        j = json.loads(read(JOURNAL))
    except ValueError:
        j = {}
    if change:
        change(j)
        write(JOURNAL, json.dumps(j, indent=2))
    return j


def keep():
    t = trial()
    if not t:
        return "too late: it already went back"
    os.unlink(TRIAL)
    c = compositor()
    if c != "umbriel":
        j = journal().get("wm", {}).get(c, {})
        j["output"] = {**j.get("output", {}), **t["new"]}
        err = wmconf.save_settings(c, j)
        if not err:
            journal(lambda whole: whole.setdefault("wm", {}).update({c: j}))
        return err
    save_outputs(t["new"], t["ids"])
    journal(lambda j: j.update(output={"setup": {**j.get("output", {}).get("setup", {}), **t["new"]},
                                       "ids": {**j.get("output", {}).get("ids", {}), **t["ids"]}}))
    time.sleep(0.8)      # Umbriel re-reads the file, then the live values can go
    forget(t["new"])
    return ""


def save_corners(px):
    for f in ("config.toml", "config.saltator.toml"):
        path = f"{UMB}/{f}"
        old = read(path)
        if not old:
            continue
        new, n = re.subn(r"(?m)^(\s*corner_radius\s*=\s*)\d+", rf"\g<1>{px}", old, count=1)
        if not n and px:
            new, n = re.subn(r"(?m)^\[appearance\][^\n]*\n", lambda m: m[0] + f"corner_radius = {px}\n", old, count=1)
            if not n:
                new = old.rstrip("\n") + f"\n\n[appearance]\ncorner_radius = {px}\n"
        if new != old:
            write(path, new)


def set_corners(px):
    px = max(0, min(24, int(px)))
    save_corners(px)
    journal(lambda j: j.update(corners=px))
    return ""


# ---- .desktop files
def desktop(path):
    d, on = {}, False
    for ln in read(path).split("\n"):
        if ln.startswith("["):
            on = ln.strip() == "[Desktop Entry]"
        elif on and "=" in ln and not ln.startswith("#"):
            k, v = ln.split("=", 1)
            d.setdefault(k.strip(), v.strip())
    return d


def apps():
    """id -> entry, the first data dir wins"""
    out = {}
    for base in DATA_DIRS:
        root = f"{base}/applications"
        for dp, _, files in os.walk(root, followlinks=True):
            for f in files:
                if f.endswith(".desktop"):
                    i = os.path.relpath(f"{dp}/{f}", root).replace("/", "-")
                    if i not in out:
                        out[i] = {**desktop(f"{dp}/{f}"), "path": f"{dp}/{f}"}
    return {i: d for i, d in out.items() if d.get("Hidden") != "true" and d.get("Type", "Application") == "Application"}


def here(d):
    """is it for this desktop, and installed"""
    split = lambda k: [x for x in d.get(k, "").split(";") if x]
    if split("OnlyShowIn") and not set(split("OnlyShowIn")) & set(DESKTOPS):
        return False
    if set(split("NotShowIn")) & set(DESKTOPS) or d.get("X-systemd-skip") == "true":
        return False
    return not d.get("TryExec") or bool(shutil.which(d["TryExec"]))


# ---- autostart
def system_auto(i):
    return next((f"{d}/autostart/{i}" for d in CONF_DIRS if os.path.exists(f"{d}/autostart/{i}")), None)


def autostart():
    ids = set()
    for d in [CONF] + CONF_DIRS:
        if os.path.isdir(f"{d}/autostart"):
            ids |= {f for f in os.listdir(f"{d}/autostart") if f.endswith(".desktop")}
    out = []
    for i in ids:
        mine, sys_ = desktop(f"{AUTO}/{i}"), system_auto(i)
        base = desktop(sys_) if sys_ else {}
        d = mine if mine.get("Exec") else base
        if not d.get("Exec") or not here(d) or (sys_ and base.get("NoDisplay") == "true"):
            continue      # not for this desktop, or plumbing (keyring, accessibility bus)
        on = (mine or base).get("Hidden") != "true" and mine.get("X-GNOME-Autostart-enabled") != "false"
        out.append({"id": i, "name": d.get("Name") or i[:-8], "cmd": d.get("X-Saltator-Command") or d["Exec"], "exec": d["Exec"], "on": on, "system": bool(sys_)})
    return sorted(out, key=lambda a: (a["system"], a["name"].lower()))


def auto_file(i):
    if "/" in i or not i.endswith(".desktop"):
        sys.exit("bad id")
    return f"{AUTO}/{i}"


def set_auto(on, i):
    f, sys_ = auto_file(i), system_auto(i)
    mine = desktop(f)
    if on:
        if sys_ and not mine.get("Exec"):
            if os.path.lexists(f):      # only said "hidden"
                os.unlink(f)
        else:
            ini_set(f, "Desktop Entry", {"Hidden": None, "X-GNOME-Autostart-enabled": None})
    elif mine:
        ini_set(f, "Desktop Entry", {"Hidden": "true"})
    elif sys_:
        write(f, f"[Desktop Entry]\nType=Application\nName={desktop(sys_).get('Name', i[:-8])}\nHidden=true\n")
    return ""


def add_auto(appid):
    d = apps().get(appid if appid.endswith(".desktop") else appid + ".desktop")
    if not d:
        return "that app is gone"
    f = auto_file(os.path.basename(appid if appid.endswith(".desktop") else appid + ".desktop"))
    text = read(d["path"])
    write(f, text)
    ini_set(f, "Desktop Entry", {"Hidden": None, "X-GNOME-Autostart-enabled": None, "NoDisplay": None})
    return ""


def add_cmd(name, cmd):
    name, cmd = " ".join(name.split()), " ".join(cmd.split())
    if not cmd:
        return "empty command"
    name = name or cmd.split()[0].split("/")[-1]
    slug = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-") or "command"
    n, f = 1, f"{AUTO}/saltator-{slug}.desktop"
    while os.path.exists(f):
        n += 1
        f = f"{AUTO}/saltator-{slug}-{n}.desktop"
    # plain ones as they are. with quotes, pipes, ~ or $: this script hands them to sh, since systemd and the
    # desktop file rules disagree on how to escape those
    plain = re.fullmatch(r"[\w@/.,:=+ -]+", cmd)
    line = cmd if plain else f'python3 -I "{os.path.abspath(__file__)}" run-cmd saltator-{os.path.basename(f)[9:]}'
    write(f, f"[Desktop Entry]\nType=Application\nName={name}\nExec={line}\nX-Saltator-Command={cmd}\n")
    return ""


def argv(d, name=""):
    """Exec as a command line, field codes dropped"""
    s = d.get("Exec", "").replace("\\\\", "\\")
    try:
        return [a.replace("%%", "%") for a in shlex.split(s) if not re.fullmatch(r"%[a-zA-Z]", a)]
    except ValueError:
        return []


def run_autostart():
    for a in autostart():
        cmd = argv({"Exec": a["exec"]})
        if a["on"] and cmd:
            try:
                subprocess.Popen(cmd, start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            except OSError:
                pass


# ---- default apps: kind -> (the type that decides, types it also gets when the app opens them)
KINDS = {
    "browser": ("x-scheme-handler/https", ["x-scheme-handler/http", "text/html", "application/xhtml+xml", "x-scheme-handler/about", "x-scheme-handler/unknown"]),
    "files": ("inode/directory", []),
    "text": ("text/plain", ["text/markdown", "text/x-log", "text/x-python", "text/x-csrc", "text/css", "text/csv", "application/json", "application/xml",
                            "application/toml", "application/x-yaml", "application/x-shellscript", "text/x-shellscript", "text/javascript"]),
    "images": ("image/png", ["image/jpeg", "image/gif", "image/webp", "image/bmp", "image/tiff", "image/avif", "image/heif", "image/jxl", "image/svg+xml"]),
    "video": ("video/mp4", ["video/x-matroska", "video/webm", "video/quicktime", "video/x-msvideo", "video/mpeg", "video/ogg", "video/x-flv"]),
    "music": ("audio/mpeg", ["audio/flac", "audio/ogg", "audio/x-vorbis+ogg", "audio/x-opus+ogg", "audio/wav", "audio/x-wav", "audio/mp4", "audio/aac"]),
    "pdf": ("application/pdf", ["application/epub+zip"]),
    "mail": ("x-scheme-handler/mailto", ["message/rfc822"]),
    "archives": ("application/zip", ["application/x-tar", "application/x-compressed-tar", "application/gzip", "application/x-xz-compressed-tar", "application/zstd",
                                     "application/x-7z-compressed", "application/vnd.rar", "application/x-rar", "application/x-zstd-compressed-tar"]),
}
MIMEAPPS = f"{CONF}/mimeapps.list"
BROWSERS = {"firefox", "zen", "zen-browser", "librewolf", "chromium", "google-chrome", "google-chrome-stable", "brave", "vivaldi", "vivaldi-stable", "floorp", "waterfox", "qutebrowser"}
FILERS = {"ski", "thunar", "nautilus", "dolphin", "nemo", "pcmanfm", "pcmanfm-qt", "caja"}


def types(d):
    return set(d.get("MimeType", "").split(";"))


def default_apps(all_):
    out = {}
    text = read(MIMEAPPS)
    sect = re.search(r"^\[Default Applications\]\n(.*?)(?=^\[|\Z)", text, re.M | re.S)
    own = dict(ln.split("=", 1) for ln in (sect[1] if sect else "").split("\n") if "=" in ln)
    for kind, (main, _) in KINDS.items():
        cur = next((a for a in own.get(main, "").split(";") if a in all_), "") or run("xdg-mime", "query", "default", main).stdout.strip()
        have = [{"id": i, "name": d.get("Name", i)} for i, d in all_.items()
                if main in types(d) and here(d) and (d.get("NoDisplay") != "true" or i == cur)
                and (kind != "browser" or "WebBrowser" in d.get("Categories", "") or i == cur)]
        if cur in all_ and not any(h["id"] == cur for h in have):
            have.append({"id": cur, "name": all_[cur].get("Name", cur)})
        seen, uniq = set(), []
        for h in sorted(have, key=lambda h: (h["id"] != cur, h["name"].lower())):
            if h["name"] not in seen:
                seen.add(h["name"])
                uniq.append(h)
        out[kind] = {"cur": cur if cur in all_ else "", "apps": sorted(uniq, key=lambda h: h["name"].lower())}
    # terminals: only what `saltator term` can start
    terms = [{"id": i, "name": d.get("Name", i), "cmd": os.path.basename(argv(d)[0])} for i, d in all_.items()
             if "TerminalEmulator" in d.get("Categories", "") and argv(d) and here(d) and d.get("NoDisplay") != "true"
             and i not in ("footclient.desktop", "foot-server.desktop")]
    want = settings().get("terminal") or "foot"
    out["terminal"] = {"cur": next((t["id"] for t in terms if t["cmd"] == want), ""), "apps": sorted(terms, key=lambda h: h["name"].lower())}
    return out


def follow_bind(cmds, action):
    """a keybind that starts one certain browser / terminal / file manager starts the default one from now on"""
    pat = re.compile(r'"spawn (' + "|".join(map(re.escape, sorted(cmds))) + r')"')
    for f in ("config.toml", "config.saltator.toml"):
        path = f"{UMB}/{f}"
        old = read(path)
        lines = [pat.sub(json.dumps(action), ln) if re.match(r'\s*(#\s*)?"[^"]+"\s*=', ln) else ln for ln in old.split("\n")]
        if "\n".join(lines) != old:
            write(path, "\n".join(lines))
    # moved shortcuts are remembered by what they do
    def change(j):
        rb = j.get("rebind", {})
        for k in list(rb):
            orig, act = k.split("\t", 1)
            if act.startswith("spawn ") and act[6:] in cmds:
                rb[f"{orig}\t{action}"] = rb.pop(k)
    if os.path.exists(JOURNAL):
        journal(change)


def set_default(kind, appid):
    all_ = apps()
    d = all_.get(appid)
    if not d:
        return "that app is gone"
    if kind == "terminal":
        write(f"{CONF}/xdg-terminals.list", appid + "\n")      # xdg-terminal-exec, newer GTK
        follow_bind({"foot", "kitty", "alacritty", "ghostty", "wezterm", "konsole", "gnome-terminal", "xfce4-terminal", "xterm"}, "spawn saltator term")
        return ""
    main, more = KINDS[kind]
    ini_set(MIMEAPPS, "Default Applications", {t: appid for t in [main] + [t for t in more if t in types(d) or kind == "browser"]})
    if kind == "browser":
        follow_bind(BROWSERS, "spawn xdg-open https://")
    elif kind == "files":
        follow_bind(FILERS, "spawn saltator files")
    return ""


# ---- fonts, icons, cursor
FONTCONF = f"{CONF}/fontconfig/conf.d/61-saltator-fonts.conf"
QT = [f"{CONF}/qt6ct/qt6ct.conf", f"{CONF}/qt5ct/qt5ct.conf"]
GTK = [f"{CONF}/gtk-3.0/settings.ini", f"{CONF}/gtk-4.0/settings.ini"]


def split_font(s):
    m = re.match(r"(.*?)\s+([\d.]+)$", s.strip())
    return [" ".join(m[1].split()), float(m[2])] if m else [s, 11]


def fonts():
    mono = set()
    fams = {}
    for ln in run("fc-list", ":lang=en", "family", "spacing").stdout.split("\n"):
        fam, _, sp = ln.partition(":spacing=")
        fam = fam.split(",")[0].replace("\\-", "-").replace("\\", "").strip()
        if fam and not re.match(r"\.|D050000L$|Standard Symbols|.*(Dingbats|Emoji)", fam):   # symbols only: names unreadable in them
            fams[fam] = 1
            if sp.strip() in ("90", "100", "110"):
                mono.add(fam)
    return [{"name": f, "mono": f in mono or bool(re.search(r"\bmono\b|NFM|code\b|cozette", f, re.I))} for f in sorted(fams, key=str.lower)]


def look():
    icons, cursors = {}, set()
    for base in [f"{HOME}/.icons"] + [f"{d}/icons" for d in DATA_DIRS]:
        if not os.path.isdir(base):
            continue
        for n in sorted(os.listdir(base)):
            if n in ("default", "hicolor", "locolor"):
                continue
            if os.path.isdir(f"{base}/{n}/cursors"):
                cursors.add(n)
            t = f"{base}/{n}/index.theme"
            if n not in icons and os.path.exists(t) and re.search(r"^Directories=.*\S", read(t), re.M) and not re.search(r"^Hidden=true", read(t), re.M):
                icons[n] = 1
    m = re.search(r"^Inherits=(.+)$", read(f"{HOME}/.icons/default/index.theme"), re.M)
    s = settings()
    follow = bool(m and re.match(r"catppuccin-frappe-\w+-cursors", m[1])) and s.get("cursor_theme", "auto") == "auto"
    return {"fonts": fonts(), "app": split_font(gget("font-name")), "mono": split_font(gget("monospace-font-name")),
            "textscale": float(gget("text-scaling-factor") or 1), "icons": sorted(icons, key=str.lower), "icon": gget("icon-theme"),
            "cursors": sorted(cursors, key=str.lower), "cursor": "auto" if follow else (m[1].strip() if m else gget("cursor-theme")),
            "canFollow": any(c.startswith("catppuccin-frappe-") for c in cursors), "cursorSize": int(gget("cursor-size") or 24)}


def esc(s):
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")


def fontconfig(role, family):
    """app -> sans-serif / system-ui, mono -> monospace: browsers and everything else that asks for those"""
    try:
        cur = dict(re.findall(r"<!-- (app|mono)=(.*?) -->", read(FONTCONF)))
    except ValueError:
        cur = {}
    cur[role] = esc(family).replace("--", "")
    out = ['<?xml version="1.0"?>', '<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">',
           "<!-- written by saltator's settings (Fonts & cursor); delete it to go back to the system's choice -->"]
    out += [f"<!-- {k}={v} -->" for k, v in cur.items()] + ["<fontconfig>"]
    for k, generic in (("app", "sans-serif"), ("app", "system-ui"), ("mono", "monospace")):
        if k in cur:
            out.append(f'  <alias binding="same"><family>{generic}</family><prefer><family>{cur[k]}</family></prefer></alias>')
    write(FONTCONF, "\n".join(out + ["</fontconfig>", ""]))


def set_font(role, family, size):
    family, size = " ".join(family.split()), float(size)
    pt = f"{size:g}"
    if role == "term":
        # what gen.py writes on the next theme change, now
        f = f"{CONF}/foot/saltator.ini"
        if os.path.exists(f):
            write(f, re.sub(r"^font=.*$", lambda _: f"font={family}:size={pt}", read(f), count=1, flags=re.M))
        k = f"{CONF}/kitty/saltator.conf"
        if os.path.exists(k):
            t = re.sub(r"^font_family .*$", lambda _: f"font_family {family}", read(k), count=1, flags=re.M)
            write(k, re.sub(r"^font_size .*$", f"font_size {size * 0.75:g}", t, count=1, flags=re.M))
            run("pkill", "-USR1", "-x", "kitty")
        return ""
    gset("font-name" if role == "app" else "monospace-font-name", f"{family} {pt}")
    if role == "app":
        for f in GTK:
            ini_set(f, "Settings", {"gtk-font-name": f"{family} {pt}"})
    for f, tail in zip(QT, ("-1,5,400,0,0,0,0,0,0,0,0,0,0,1", "-1,5,50,0,0,0,0,0")):
        if os.path.exists(f):
            ini_set(f, "Fonts", {"general" if role == "app" else "fixed": f'"{family},{pt},{tail}"'})
    fontconfig(role, family)
    return ""


def set_icons(name):
    gset("icon-theme", name)
    for f in GTK:
        ini_set(f, "Settings", {"gtk-icon-theme-name": name})
    for f in QT:
        if os.path.exists(f):
            ini_set(f, "Appearance", {"icon_theme": name})
    return ""


def set_cursor(name, size):
    size = str(int(float(size)))
    if name == "auto":
        # gen.py picks the color nearest the wallpaper's
        r = run(sys.executable, "-I", f"{SALTATOR}/gen.py", "--cursor")
        if r.returncode:
            return "couldn't pick a cursor"
        name = re.search(r"^Inherits=(.+)$", read(f"{HOME}/.icons/default/index.theme"), re.M)[1].strip()
    else:
        write(f"{HOME}/.icons/default/index.theme", f"[Icon Theme]\nName=Default\nComment=Default Cursor Theme\nInherits={name}\n")
    gset("cursor-theme", name)
    gset("cursor-size", size)
    for f in GTK:
        ini_set(f, "Settings", {"gtk-cursor-theme-name": name, "gtk-cursor-theme-size": size})
    for f in ("config.toml", "config.saltator.toml"):
        path = f"{UMB}/{f}"
        t = read(path)
        if t:
            t2 = re.sub(r'(^\[input\.cursor\][^\[]*?^theme\s*=\s*)"[^"]*"', lambda m: m[1] + json.dumps(name), t, flags=re.M | re.S)
            t2 = re.sub(r"(^\[input\.cursor\][^\[]*?^size\s*=\s*)\d+", lambda m: m[1] + size, t2, flags=re.M | re.S)
            t2 = re.sub(r'(^XCURSOR_SIZE\s*=\s*)"\d+"', lambda m: f'{m[1]}"{size}"', t2, flags=re.M)
            if t2 != t:
                write(path, t2)
    if os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        run("hyprctl", "setcursor", name, size)
    elif os.environ.get("SWAYSOCK"):
        run("swaymsg", "seat", "*", "xcursor_theme", name, size)
    return ""


def compositor():
    return wmconf.compositor()


def main():
    a = sys.argv[1:]
    err = ""
    if a == ["list"]:
        c = compositor()
        t = trial()
        print(json.dumps({"compositor": c, "monitors": monitors(), "trial": bool(t), "autostart": autostart(),
                          "defaults": default_apps(apps()), "look": look()}))
        return
    if a[:1] == ["guard"]:
        time.sleep(SECONDS)
        t = trial()
        if t and t["token"] == a[1]:
            revert()
        return
    if a == ["apply"]:
        o = journal().get("output")
        if o:
            save_outputs(o["setup"], o["ids"])
        if "corners" in journal():
            save_corners(journal()["corners"])
        for c, j in journal().get("wm", {}).items():
            if j.get("output") or j.get("input"):
                wmconf.save_settings(c, j)
        return
    if a[:1] == ["run-cmd"]:
        cmd = desktop(auto_file(a[1])).get("X-Saltator-Command")
        if cmd:
            os.execvp("sh", ["sh", "-c", cmd])
        return
    if a == ["run-autostart"]:
        run_autostart()
        return
    if a[:1] == ["try"]:
        err = try_monitors(json.loads(a[1]))
    elif a == ["keep"]:
        err = keep()
    elif a == ["revert"]:
        revert()
    elif a[:1] == ["autostart"] and a[1] in ("on", "off"):
        err = set_auto(a[1] == "on", a[2])
    elif a[:2] == ["autostart", "remove"]:
        f = auto_file(a[2])
        if os.path.lexists(f) and not system_auto(a[2]):
            keep_ = f"{BACKUPS}{f}"
            os.makedirs(os.path.dirname(keep_), exist_ok=True)
            if os.path.exists(f):
                shutil.copy2(f, keep_)
            os.unlink(f)
    elif a[:2] == ["autostart", "add"]:
        err = add_auto(a[2])
    elif a[:2] == ["autostart", "cmd"]:
        err = add_cmd(a[2], a[3])
    elif a[:1] == ["default"]:
        err = set_default(a[1], a[2])
    elif a[:1] == ["font"]:
        err = set_font(a[1], a[2], a[3])
    elif a[:1] == ["textscale"]:
        gset("text-scaling-factor", str(float(a[1])))
    elif a[:1] == ["icons"]:
        err = set_icons(a[1])
    elif a[:1] == ["corners"]:
        err = set_corners(a[1])
    elif a[:1] == ["cursor"]:
        err = set_cursor(a[1], a[2])
    else:
        sys.exit(__doc__)
    print(json.dumps({"error": err} if err else {"ok": True}))


if __name__ == "__main__":
    main()
