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
    ("screenshot", "Eidos screenshot", "Print\tMeta+Shift+S", [PRINT, META | SHIFT | 0x53]),
] + [(f"app{n}", f"Eidos pinned app {n}", f"Meta+Alt+{n}", [META | ALT | (0x30 + n)]) for n in range(1, 9)]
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
    for function, *_ in SHORTCUTS:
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
for function, name, shortcut, keys in SHORTCUTS:
    component = f"eidos-key-{function}.desktop"
    action = [component, "_launch", name, name]
    if function in changed or not listening(component, action, keys):
        accel("unregister", "(ss)", component, "_launch")  # drop any launch command KDE has cached
        accel("doRegister", "(as)", action)
        set_keys(action, keys)
    ok = listening(component, action, keys)
    print(f"{shortcut.replace(chr(9), ', '):18} {name}: {'ok' if ok else 'FAILED'}")
