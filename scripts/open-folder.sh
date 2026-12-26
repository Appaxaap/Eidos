#!/usr/bin/env bash
# Opens a folder, or shows a file in its folder, in a file manager.
#
#   open-folder.sh MANAGER open PATH     open the folder PATH
#   open-folder.sh MANAGER select FILE   open FILE's folder, with FILE selected if the manager can
#
# MANAGER is the command from Settings (prefs fileManager), or "" for the
# system's default file manager (xdg-mime's choice for folders). Prints the
# command it used, so Eidos can bring that window to the front.
set -u
manager="${1:-}"; mode="${2:-open}"; path="${3:?path}"

# No choice made: the system default, by its desktop file.
if [ -z "$manager" ]; then
    case "$(xdg-mime query default inode/directory 2>/dev/null)" in
        *dolphin*) manager=dolphin ;;
        *nautilus*) manager=nautilus ;;
        *nemo*) manager=nemo ;;
        *thunar*|*Thunar*) manager=thunar ;;
        *pcmanfm-qt*) manager=pcmanfm-qt ;;
        *caja*) manager=caja ;;
    esac
fi
[ -n "$manager" ] && ! command -v "$manager" >/dev/null && manager=""

# Started as its own app, so it outlives an Eidos reload.
run() {
    if command -v systemd-run >/dev/null; then
        exec systemd-run --user --collect --quiet --slice=app.slice -- "$@"
    fi
    "$@" >/dev/null 2>&1 &
    exit 0
}

if [ "$mode" = select ]; then
    # Only some managers can select a file; the rest get its folder.
    case "$manager" in
        dolphin|nautilus) echo "$manager"; run "$manager" --select "$path" ;;
    esac
    path="$(dirname "$path")"
fi
if [ -n "$manager" ]; then echo "$manager"; run "$manager" "$path"; fi
echo ""
run xdg-open "$path"
