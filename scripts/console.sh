#!/bin/sh
# Starts the notch console's terminal (console/shell.qml) as a user unit of its
# own, so restarting Eidos never ends what is running in it.
# Usage: console.sh <light|dark> <background r,g,b>
unit=eidos-console
widget=/usr/lib/qt6/qml/QMLTermWidget
root=$(dirname "$(dirname "$(realpath "$0")")")
[ -e "$widget/qmldir" ] || exit 3

# One that is still closing has to go first.
n=0
while :; do
    state=$(systemctl --user show "$unit" -p ActiveState --value 2>/dev/null)
    [ "$state" = active ] && exit 0
    [ "$state" = deactivating ] || break
    n=$((n + 1)); [ $n -gt 40 ] && exit 1
    sleep 0.1
done
systemctl --user reset-failed "$unit" 2>/dev/null

# The widget only reads colour schemes from its own folder: a folder of links
# to it, with Eidos's colours in place of the packaged ones.
dir=${XDG_RUNTIME_DIR:?}/eidos-console
mod=$dir/QMLTermWidget
rm -rf "$mod"; mkdir -p "$mod/color-schemes"
for file in "$widget"/*; do
    [ "$(basename "$file")" = color-schemes ] || ln -s "$file" "$mod/"
done
entry() { printf '[%s]\nColor=%s\n' "$1" "$2"; }
{
    # See-through: the notch behind it is the background.
    printf '[General]\nDescription=Eidos\nOpacity=0\n'
    entry Background "${2:-0,0,0}"; entry BackgroundIntense "${2:-0,0,0}"
    if [ "$1" = light ]; then
        entry Foreground 23,23,27; entry ForegroundIntense 0,0,0; echo Bold=true
        set -- 59,66,82 176,44,56 62,120,40 150,100,0 40,84,170 130,60,150 0,115,135 90,94,104 \
               90,98,118 200,50,62 72,140,46 170,115,0 48,98,200 150,70,172 0,132,155 40,42,48
    else
        entry Foreground 236,236,239; entry ForegroundIntense 255,255,255; echo Bold=true
        set -- 59,66,82 224,108,117 163,190,140 235,203,139 129,161,220 190,150,200 136,192,208 220,222,228 \
               118,128,150 240,130,138 184,214,158 250,220,160 150,184,245 212,170,222 160,215,230 255,255,255
    fi
    i=0
    for colour; do
        if [ $i -lt 8 ]; then entry "Color$i" "$colour"; else entry "Color$((i - 8))Intense" "$colour"; fi
        i=$((i + 1))
    done
} > "$mod/color-schemes/Eidos.colorscheme"

exec systemd-run --user --collect --quiet --unit="$unit" --description="Eidos console" \
    -p OOMPolicy=continue -p TimeoutStopSec=3 -p SendSIGHUP=yes --working-directory="$HOME" \
    -E QML_IMPORT_PATH="$dir" -E TERM=xterm-256color -E COLORTERM=truecolor \
    -E SHELL="$(getent passwd "$(id -un)" | cut -d: -f7)" \
    qs -n -p "$root/console"
