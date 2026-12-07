#!/usr/bin/env python3
"""Prints KDE's settings pages as JSON for the launcher.

They are NoDisplay desktop entries, so Quickshell's application list omits them,
and they carry no keywords, so common search words are added here.
"""
import configparser
import glob
import json
import os
import shlex

KEYWORDS = {
    "kcm_networkmanagement": "wifi internet ethernet vpn hotspot connection",
    "kcm_bluetooth": "headphones wireless devices pair",
    "kcm_pulseaudio": "audio volume speaker microphone",
    "kcm_kscreen": "monitor screen resolution refresh scale",
    "kcm_nightlight": "blue light warm",
    "kcm_wallpaper": "background desktop picture",
    "kcm_keys": "shortcuts hotkeys keybindings",
    "kcm_powerdevilprofilesconfig": "battery sleep suspend brightness",
    "kcm_lookandfeel": "theme dark light",
    "kcm_colors": "theme dark light accent",
    "kcm_screenlocker": "lock screen",
    "kcm_users": "account password photo",
    "kcm_touchpad": "trackpad",
}

data_dirs = [os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")]
data_dirs += (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")

pages = {}
for directory in data_dirs:
    for path in glob.glob(os.path.join(directory, "applications", "kcm_*.desktop")):
        page = os.path.basename(path)[: -len(".desktop")]
        if page in pages:
            continue
        parser = configparser.ConfigParser(interpolation=None, strict=False)
        try:
            parser.read(path, encoding="utf-8")
            entry = parser["Desktop Entry"]
            command = [part for part in shlex.split(entry["Exec"]) if not part.startswith("%")]
            pages[page] = {
                "name": entry["Name"],
                "icon": entry.get("Icon", "preferences-system"),
                "keywords": KEYWORDS.get(page, "").split(),
                "command": command,
            }
        except (OSError, KeyError, ValueError, configparser.Error):
            continue

print(json.dumps(list(pages.values())))
