#!/usr/bin/env bash
# Opens Eidos's colour picker: kdialog --getcolor's dialog, but its custom
# colours are kept between runs. Same arguments and output as
#   kdialog --title TEXT --getcolor --default #rrggbb
# Builds the small helper the first time (or after main.cpp changes); if it
# cannot be built, falls back to kdialog so picking still works.
set -uo pipefail
here="$(dirname "$(realpath "$0")")"
src="$here/colour-picker/main.cpp"
bin="${XDG_CACHE_HOME:-$HOME/.cache}/eidos/eidos-colour-picker"

title="Choose a colour" default="#ffffff"
while [ $# -gt 0 ]; do
    case "$1" in
        --title) title="${2:-}"; shift 2 ;;
        --default) default="${2:-}"; shift 2 ;;
        --getcolor) shift ;;
        *) shift ;;
    esac
done

if [ ! -x "$bin" ] || [ "$src" -nt "$bin" ]; then
    mkdir -p "$(dirname "$bin")"
    flags="$(pkg-config --cflags --libs Qt6Widgets 2>/dev/null)"
    if [ -n "$flags" ]; then
        # shellcheck disable=SC2086
        g++ -std=c++17 -O2 -fPIC -o "$bin.tmp" "$src" $flags 2>/dev/null && mv -f "$bin.tmp" "$bin"
    fi
fi

if [ -x "$bin" ]; then
    exec "$bin" --title "$title" --default "$default"
fi
exec kdialog --title "$title" --getcolor --default "$default"
