#!/usr/bin/env python3
"""Writes ui/Icons.js and lockscreen/icons/: the drawing of every icon Eidos uses.

The icons are "Material Symbols" (Rounded, filled) by Google, licensed Apache 2.0
(https://www.apache.org/licenses/LICENSE-2.0), fetched through Iconify.
Eidos asks for icons by their Material name, so most are used as they are.
Add a name to NAMES and run this again when a new icon is needed.
"""
import json, pathlib, re, urllib.request

NAMES = """
apps arrow_back arrow_forward arrow_upward bedtime bluetooth bluetooth_disabled brightness_6 calendar_month
check chevron_left chevron_right close content_paste_search delete delete_sweep directions_car
do_not_disturb_on download draft emoji_symbols flag headphones keep keyboard lightbulb link lock
logout lunch_dining mic mic_off monitoring mood mouse music_note network_wifi_1_bar
network_wifi_2_bar network_wifi_3_bar notes notifications notifications_off pause pets
play_arrow power_settings_new restart_alt schedule search settings signal_wifi_0_bar
signal_wifi_4_bar skip_next skip_previous smartphone speaker sports_esports sports_soccer
volume_off volume_up waving_hand wifi wifi_off lan battery_full battery_charging person lock_open
crop window monitor record copy save edit timer fingerprint switch_user snowflake visibility eco blur_on
content_paste memory balanced turbo folder wallpaper wb_sunny cloud rainy thunderstorm foggy partly_cloudy_day location_on add remove wifi_tethering
sort sort_by_alpha drag_indicator photo_size_select_large swap_horiz swap_vert format_size
drive_file_rename_outline text_fields expand_more airplanemode_active coffee calculate
accessibility_new storage bolt print account_circle palette animation star workspaces login shield wallet
history feedback language spellcheck calendar_month contrast info group play_circle dashboard keyboard_command_key
terminal thermostat speed fan graphics ram hard_drive label update warning
grid_on highlighter rectangle undo redo folder_open high_quality aspect_ratio equalizer
shuffle repeat repeat_one stop queue_music playlist_add playlist_remove select_all more_horiz album
notifications_active snooze sticky_note_2 note_add format_bold format_italic format_strikethrough format_list_bulleted checklist title draw
""".split()

# Eidos names that are drawn by a different Material icon (the horizontal battery, for one).
OTHER = dict(pair.split("=") for pair in """
battery_full=battery-android-full battery_charging=battery-android-bolt-rounded
smartphone=phone-android copy=content-copy record=videocam switch_user=switch-account
snowflake=ac-unit balanced=tune turbo=rocket-launch window=web-asset monitor=desktop-windows
directions_car=directions-bus airplanemode_active=flight fan=mode-fan graphics=developer-board ram=memory-alt
highlighter=ink-highlighter
""".split())


def full(name):
    name = OTHER.get(name, name.replace("_", "-"))
    return name if name.endswith("-rounded") or name in ("battery-android-full", "lan") else name + "-rounded"


ICONS = {name: full(name) for name in NAMES}


LOCK = """person lock_open lock battery_charging battery_full keyboard fingerprint switch_user bedtime
snowflake restart_alt power_settings_new music_note skip_previous skip_next pause play_arrow visibility
arrow_forward""".split()

url = "https://api.iconify.design/material-symbols.json?icons=" + ",".join(sorted(set(ICONS.values())))
with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "icon-fetch"}), timeout=30) as reply:
    data = json.load(reply)


def spaced(svg):
    """Qt's SVG reader trips on numbers run together (".15.15"), so write them with spaces."""
    def fix(match):
        tokens = re.findall(r"[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?", match.group(1))
        return ' d="' + " ".join(tokens) + '"'
    return re.sub(r' d="([^"]*)"', fix, svg)


def body(name):
    name = data.get("aliases", {}).get(name, {}).get("parent", name)
    return spaced(data["icons"][name]["body"])


bodies = {name: body(material) for name, material in ICONS.items()}

# dash is drawn here, not taken from Material Symbols: the same short pill the
# dock settings draw for the "Dash" running indicator, used for the Dock tab.
bodies["dash"] = '<rect fill="currentColor" x="3" y="8.5" width="18" height="7" rx="3.5"/>'
text = ('// Made by scripts/make-icons.py. "Material Symbols" icons by Google, Apache 2.0.\n.pragma library\n'
        f'var size = {data.get("width", 24)}\n'
        "var bodies = " + json.dumps(bodies, indent=1) + "\n")
root = pathlib.Path(__file__).resolve().parent.parent
(root / "ui/Icons.js").write_text(text)

# KDE's lock screen refuses data: addresses, so it gets one small file per icon.
folder = root / "lockscreen/icons"
folder.mkdir(exist_ok=True)
for name in LOCK:
    (folder / f"{name}.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{data.get("width", 24)}" height="{data.get("width", 24)}">'
        + bodies[name].replace("currentColor", "#ffffff") + "</svg>\n")
print(len(bodies), "icons,", len(LOCK), "for the lock screen")
