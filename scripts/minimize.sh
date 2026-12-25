#!/usr/bin/env bash
# Chooses where minimized windows shrink to:  minimize.sh bottom|top|off
# bottom/top install Eidos's own minimize effect (scripts/minimize/main.js)
# aimed at that screen edge's centre, and switch KDE's Squash and Magic Lamp
# off while it is in use. off removes it and gives KDE back exactly what it had.
# Only writes and tells KWin when something is really different.
set -euo pipefail
here="$(dirname "$(realpath "$0")")"
effects="${XDG_DATA_HOME:-$HOME/.local/share}/kwin/effects"
want="${1:-off}"
case "$want" in bottom|top|off) ;; *) echo "usage: minimize.sh bottom|top|off" >&2; exit 2 ;; esac
changed=''

get() { kreadconfig6 --file kwinrc --group "$1" --key "$2"; }
set_() { kwriteconfig6 --file kwinrc --group "$1" --key "$2" "$3"; }
unset_() { kwriteconfig6 --file kwinrc --group "$1" --key "$2" --delete; }
fx() { qdbus6 org.kde.KWin /Effects "org.kde.kwin.Effects.$1" "$2" > /dev/null || true; }

# KWin keeps a loaded effect's code until logout, so each version gets its own name.
id=
if [ "$want" != off ]; then
    new="$(sed -e "s|\"bottom\" /\*EDGE\*/|\"$want\"|" "$here/minimize/main.js")"
    id="eidos-minimize-$(printf '%s' "$new" | sha1sum | cut -c1-6)"
    if [ ! -f "$effects/$id/contents/code/main.js" ]; then
        mkdir -p "$effects/$id/contents/code"
        printf '%s\n' "$new" > "$effects/$id/contents/code/main.js"
        printf '{ "KPackageStructure": "KWin/Effect", "X-Plasma-API": "javascript", "X-KWin-Exclusive-Category": "minimize", "KPlugin": { "Id": "%s", "Name": "Eidos minimize", "Description": "Shrink minimized windows to the %s centre of the screen", "Category": "Appearance", "License": "GPL", "EnabledByDefault": false } }\n' "$id" "$want" > "$effects/$id/metadata.json"
        changed=1
    fi
    if [ "$(get Plugins "${id}Enabled")" != true ]; then
        set_ Plugins "${id}Enabled" true
        changed=1
    fi
fi

# Switch off and clear away every other version. Only this script makes them.
shopt -s nullglob
for dir in "$effects"/eidos-minimize-??????; do
    old="$(basename "$dir")"
    [ "$old" = "$id" ] && continue
    unset_ Plugins "${old}Enabled"
    fx unloadEffect "$old"
    rm -f "$dir/contents/code/main.js" "$dir/metadata.json"
    rmdir "$dir/contents/code" "$dir/contents" "$dir"
    changed=1
done

# Only one minimize animation can run, so KDE's give way while ours is in use
# and get back exactly what they had afterwards ("unset" = KDE's default).
saved="$(get Eidos MinimizeSaved)"
if [ "$want" != off ] && [ -z "$saved" ]; then
    set_ Eidos MinimizeSaved "$(get Plugins squashEnabled || true):$(get Plugins magiclampEnabled || true)"
    set_ Plugins squashEnabled false
    set_ Plugins magiclampEnabled false
    changed=1
elif [ "$want" = off ] && [ -n "$saved" ]; then
    squash="${saved%%:*}" magic="${saved#*:}"
    if [ -n "$squash" ]; then set_ Plugins squashEnabled "$squash"; else unset_ Plugins squashEnabled; fi
    if [ -n "$magic" ]; then set_ Plugins magiclampEnabled "$magic"; else unset_ Plugins magiclampEnabled; fi
    unset_ Eidos MinimizeSaved
    changed=1
fi

[ -n "$changed" ] || exit 0
qdbus6 org.kde.KWin /KWin reconfigure > /dev/null || true
# Apply at once rather than waiting for KWin to notice.
if [ -n "$id" ]; then
    fx unloadEffect squash
    fx unloadEffect magiclamp
    fx loadEffect "$id"
else
    [ "$(get Plugins squashEnabled)" = false ] || fx loadEffect squash
    [ "$(get Plugins magiclampEnabled)" = true ] && fx loadEffect magiclamp
fi
exit 0
