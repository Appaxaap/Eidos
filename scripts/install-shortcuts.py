#!/usr/bin/env python3
"""Registers Eidos's global shortcuts with KDE Plasma. Pass --remove to undo."""
import json, os, pathlib, subprocess, sys
from gi.repository import Gio, GLib

META, SHIFT, ALT = 0x10000000, 0x02000000, 0x08000000
META_TAP, ALT_F1 = 0x01000022, 0x08000000 | 0x01000030  # the Windows key on its own; KDE's other menu key
KDE_MENU = ["plasmashell", "activate application launcher", "plasmashell", "Activate Application Launcher"]
KDE_CLIPBOARD = ["plasmashell", "show-on-mouse-pos", "plasmashell", "Show Clipboard Items at Mouse Position"]
KDE_EMOJI = ["org.kde.plasma.emojier.desktop", "_launch", "Emoji Selector", "Emoji Selector"]
KDE_SCREENSHOT = ["org.kde.spectacle.desktop", "_launch", "Spectacle", "Spectacle"]
PRINT = 0x01000009
# KDE's actions that Eidos takes keys from: what Eidos sets, and KDE's own keys.
TAKEN = [(KDE_MENU, [ALT_F1], [META_TAP, ALT_F1]), (KDE_CLIPBOARD, [], [META | 0x56]),
         (KDE_EMOJI, [], [META | 0x2E]), (KDE_SCREENSHOT, [], [PRINT, META | SHIFT | 0x53])]
SET_PRESENT, NO_AUTOLOADING = 2, 4  # without "present", KDE stores a key but never listens for it
SHORTCUTS = [  # function, name, shortcuts, Qt key codes
    ("launcher", "Eidos launcher", "Meta\tMeta+Space", [META_TAP, META | 0x20]),
    ("controls", "Eidos control center", "Meta+N", [META | 0x4E]),
    ("settings", "Eidos settings", "Meta+Shift+N", [META | SHIFT | 0x4E]),
    ("power", "Eidos power menu", "Meta+X", [META | 0x58]),
    ("clipboard", "Eidos clipboard", "Meta+V", [META | 0x56]),
    ("emoji", "Eidos emoji picker", "Meta+.", [META | 0x2E]),
    ("wallpaper", "Eidos wallpaper switcher", "Meta+Shift+W", [META | SHIFT | 0x57]),
    ("stopwatch", "Eidos timer and stopwatch", "Meta+Shift+T", [META | SHIFT | 0x54]),
    ("shortcuts", "Eidos shortcut help", "Meta+/", [META | 0x2F]),
    ("terminal", "Eidos console", "Meta+Return", [META | 0x01000004]),
    ("tasks", "Eidos running apps", "Ctrl+Shift+Escape", [0x04000000 | SHIFT | 0x01000000]),
    ("usage", "Eidos PC usage", "Meta+Shift+U", [META | SHIFT | 0x55]),
    ("equalizer", "Eidos equalizer", "Meta+Shift+E", [META | SHIFT | 0x45]),
    ("music", "Eidos music player", "Meta+Shift+M", [META | SHIFT | 0x4D]),
    ("notes", "Eidos notes", "Meta+Shift+J", [META | SHIFT | 0x4A]),
    ("screenshot", "Eidos screenshot", "Print\tMeta+Shift+S", [PRINT, META | SHIFT | 0x53]),
    ("shotScreen", "Eidos screenshot: whole screen", "Meta+Shift+P", [META | SHIFT | 0x50]),
    ("shotArea", "Eidos screenshot: drag an area", "Meta+Shift+C", [META | SHIFT | 0x43]),
    ("shotWindow", "Eidos screenshot: active window", "Meta+Shift+O", [META | SHIFT | 0x4F]),
    ("shotTimer", "Eidos screenshot: in 5 seconds", "Meta+Shift+D", [META | SHIFT | 0x44]),
    ("shotRecord", "Eidos screenshot: record the screen", "Meta+Shift+V", [META | SHIFT | 0x56]),
] + [(f"app{n}", f"Eidos pinned app {n}", f"Meta+Alt+{n}", [META | ALT | (0x30 + n)]) for n in range(1, 9)]

# The settings window passes the keys the user chose, so a change there is
# what KDE ends up with.
def arg(name):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else ""

MODS = {"Meta": META, "Ctrl": 0x04000000, "Alt": ALT, "Shift": SHIFT, "Num": 0x20000000}
KEYS = {"Print": PRINT, "Space": 0x20, "Tab": 0x01000001, "Escape": 0x01000000,
        "Return": 0x01000004, "Backspace": 0x01000003, "Delete": 0x01000007,
        "Home": 0x01000010, "End": 0x01000011, "PageUp": 0x01000016, "PageDown": 0x01000017,
        "Left": 0x01000012, "Up": 0x01000013, "Right": 0x01000014, "Down": 0x01000015,
        "Insert": 0x01000006, "Pause": 0x01000008, "Menu": 0x01000035,
        "Asterisk": 0x2A, "Plus": 0x2B, "Minus": 0x2D, "Comma": 0x2C, "Period": 0x2E, "Slash": 0x2F,
        "Semicolon": 0x3B, "Quote": 0x27, "BracketLeft": 0x5B, "BracketRight": 0x5D,
        "Backslash": 0x5C, "Grave": 0x60, "Equal": 0x3D}
for _n in range(1, 13):
    KEYS[f"F{_n}"] = 0x01000030 + _n - 1

def one_key(accel):
    """One key combination, "Meta+Shift+S", as a Qt key code."""
    if accel == "Meta":
        return META_TAP  # the Windows key on its own
    code = 0
    for part in accel.split("+"):
        if part in MODS:
            code |= MODS[part]
        elif part in KEYS:
            code |= KEYS[part]
        elif len(part) == 1 and part.isalnum():
            code |= ord(part.upper())
        else:
            return 0
    return code

def key_codes(accel):
    """A shortcut as KDE writes it: keys split by commas."""
    return [c for c in (one_key(a) for a in accel.split(",")) if c]

overrides = {}
for pair in arg("--overrides").split(";"):
    if "|" in pair:
        fn, accel = pair.split("|", 1)
        if key_codes(accel):
            overrides[fn] = accel
SHORTCUTS = [(fn, name, overrides.get(fn, shortcut), key_codes(overrides.get(fn, shortcut)) or keys)
             for fn, name, shortcut, keys in SHORTCUTS]

# Shortcuts the user made: a name, keys, and the command they run.
custom = []
for entry in arg("--custom").split(";"):
    bits = entry.split("|")
    if len(bits) >= 3 and bits[0] and bits[1] and bits[2]:
        codes = key_codes(bits[1])
        if codes:
            custom.append((f"custom{len(custom) + 1}", bits[0], bits[1], codes, bits[2]))
ALL = SHORTCUTS + [(fn, name, shortcut, keys) for fn, name, shortcut, keys, _ in custom]
script = pathlib.Path(__file__).resolve().parent / "eidos.sh"
data = pathlib.Path(os.environ.get("XDG_DATA_HOME") or pathlib.Path.home() / ".local/share")
apps = data / "applications"
# The keys the user had on those actions before Eidos took them, so uninstall can give them back.
previous_file = data / "eidos" / "previous-shortcuts.json"
remove = "--remove" in sys.argv
bus = Gio.bus_get_sync(Gio.BusType.SESSION)

def accel(method, signature, *args):
    return bus.call_sync("org.kde.kglobalaccel", "/kglobalaccel", "org.kde.KGlobalAccel",
                         method, GLib.Variant(signature, args), None, 0, -1, None)

# Removing and re-adding shortcuts on a running desktop can crash KWin, so
# nothing is changed unless it differs from what is wanted.
def keys_of(action):
    return set(accel("shortcut", "(as)", action).unpack()[0]) - {0}

def set_foreign(action, keys):
    if keys_of(action) != set(keys):
        accel("setForeignShortcut", "(asai)", action, keys)

def listening(component, action, keys):
    path = "/component/" + component.replace("-", "_").replace(".", "_")
    try:
        active = bus.call_sync("org.kde.kglobalaccel", path, "org.kde.kglobalaccel.Component",
                               "isActive", None, None, 0, -1, None).unpack()[0]
    except GLib.Error:
        return False  # not registered yet
    return active and set(keys) <= keys_of(action)  # KDE may reorder them

def set_keys(action, keys):
    accel("setShortcut", "(asaiu)", action, keys, SET_PRESENT | NO_AUTOLOADING)

# The shell used to be called Aither. Only its own entries are removed: a
# separate app is also named Aither.
for function, *_ in SHORTCUTS:
    for old in (f"aither-key-{function}.desktop", f"aither-notch-{function}.desktop"):
        if (apps / old).exists():
            accel("unregister", "(ss)", old, "_launch")
            (apps / old).unlink()

if remove:
    for function, *_ in ALL:
        component = f"eidos-key-{function}.desktop"
        accel("unregister", "(ss)", component, "_launch")
        (apps / component).unlink(missing_ok=True)
    try:
        previous = json.loads(previous_file.read_text())
    except (OSError, ValueError):
        previous = {}  # none saved: KDE's own keys
    for action, _, kde_keys in TAKEN:
        accel("setForeignShortcut", "(asai)", action, previous.get("/".join(action[:2]), kde_keys))
    previous_file.unlink(missing_ok=True)
    sys.exit()

changed = set()
apps.mkdir(parents=True, exist_ok=True)  # a new account may not have it yet
for function, name, shortcut, keys in SHORTCUTS:
    entry = apps / f"eidos-key-{function}.desktop"
    text = (f'[Desktop Entry]\nType=Application\nName={name}\nExec=bash "{script}" {function}\n'
            f"NoDisplay=true\nStartupNotify=false\nX-KDE-Shortcuts={shortcut.replace(chr(9), ',')}\n")
    if not entry.exists() or entry.read_text() != text:
        entry.write_text(text)
        changed.add(function)
for function, name, shortcut, keys, command in custom:
    entry = apps / f"eidos-key-{function}.desktop"
    text = (f'[Desktop Entry]\nType=Application\nName={name}\n'
            f'Exec=bash -c "{command.replace(chr(34), chr(92) + chr(34))}"\n'
            f"NoDisplay=true\nStartupNotify=false\nX-KDE-Shortcuts={shortcut}\n")
    if not entry.exists() or entry.read_text() != text:
        entry.write_text(text)
        changed.add(function)
# A shortcut the user removed is gone from KDE too.
wanted = {fn for fn, *_ in custom}
for old in apps.glob("eidos-key-custom*.desktop"):
    if old.name[len("eidos-key-"):-len(".desktop")] not in wanted:
        accel("unregister", "(ss)", old.name, "_launch")
        old.unlink(missing_ok=True)
        changed.add("custom")
if changed:
    subprocess.run(["kbuildsycoca6"], check=True, capture_output=True)

# Remember the user's own keys before taking them. Keys that are already what
# Eidos sets, or none at all, are not saved: uninstall then uses KDE's own.
try:
    previous = json.loads(previous_file.read_text())
except (OSError, ValueError):
    previous = {}
for action, ours, _ in TAKEN:
    now = keys_of(action)
    name = "/".join(action[:2])
    if name not in previous and now and now != set(ours):
        previous[name] = sorted(now)
if previous:
    previous_file.parent.mkdir(parents=True, exist_ok=True)
    previous_file.write_text(json.dumps(previous))

# The Windows key opens Eidos's launcher, so take it from KDE's menu first.
# Win+V, Win+. and Print are Eidos's now; Spectacle keeps its other keys.
for action, ours, _ in TAKEN:
    set_foreign(action, ours)
def register(function, name, shortcut, keys, force):
    component = f"eidos-key-{function}.desktop"
    action = [component, "_launch", name, name]
    if force or not listening(component, action, keys):
        accel("unregister", "(ss)", component, "_launch")  # drop any launch command KDE has cached
        accel("doRegister", "(as)", action)
        set_keys(action, keys)
    return listening(component, action, keys)

results = [(function, name, shortcut, keys, register(function, name, shortcut, keys, function in changed))
           for function, name, shortcut, keys in ALL]
# A shortcut that is new to KDE is only known once the desktop file is indexed,
# so anything that did not take is tried once more.
if any(not ok for *_, ok in results):
    results = [(function, name, shortcut, keys, ok or register(function, name, shortcut, keys, True))
               for function, name, shortcut, keys, ok in results]
for function, name, shortcut, keys, ok in results:
    print(f"{shortcut.replace(chr(9), ', '):18} {name}: {'ok' if ok else 'FAILED'}")
