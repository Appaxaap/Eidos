#!/usr/bin/env python3
"""Prints the desktop entries that do not belong on this desktop, as JSON.

Quickshell reads every .desktop file and ignores OnlyShowIn/NotShowIn, so
settings panels for other desktops (Cinnamon, GNOME, ...) show up in the
launcher. This lists the ids to leave out.
"""
import configparser
import glob
import json
import os

# Desktops this shell runs on. KDE is what Plasma's entries name.
CURRENT = {"KDE", "Plasma"}

data_dirs = [os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")]
data_dirs += (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")

hidden = set()
for directory in data_dirs:
    root = os.path.join(directory, "applications")
    for path in glob.glob(os.path.join(root, "**", "*.desktop"), recursive=True):
        # The id is the path below applications/, with / turned into -.
        entry_id = os.path.relpath(path, root)[: -len(".desktop")].replace(os.sep, "-")
        parser = configparser.ConfigParser(interpolation=None, strict=False)
        try:
            parser.read(path, encoding="utf-8")
            entry = parser["Desktop Entry"]
        except (OSError, KeyError, ValueError, configparser.Error):
            continue
        only = [v.strip() for v in entry.get("OnlyShowIn", "").split(";") if v.strip()]
        never = [v.strip() for v in entry.get("NotShowIn", "").split(";") if v.strip()]
        if (only and not CURRENT.intersection(only)) or CURRENT.intersection(never):
            hidden.add(entry_id)

print(json.dumps(sorted(hidden)))
