#!/bin/bash
# Makes KDE show the Eidos lock screen. Undo with:  install-lockscreen.sh --remove
#   install-lockscreen.sh [classic|island]   pick a design (Settings does this)
#
# KDE takes the lock screen from its desktop package. A copy of that package in
# the home folder wins over the system one, so this builds one where only the
# lock screen is ours and everything else points back to the system files.
set -e
system=/usr/share/plasma/shells/org.kde.plasma.desktop
pkg="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/shells/org.kde.plasma.desktop"
mark="$pkg/made-by-eidos"

panel="$pkg/contents/lockscreen/Panel.qml"
case "$1" in
    classic) design=LockPanel ;;
    island)  design=IslandPanel ;;
    # No design named: keep the one in use.
    *) design=$(grep -ow 'IslandPanel\|LockPanel' "$panel" 2>/dev/null | tail -1) ;;
esac
write_design() {   # in one step, so a lock can never read half a file
    printf '%s {}\n' "${design:-LockPanel}" > "$panel.new"
    mv "$panel.new" "$panel"
}

if [ -e "$pkg" ] && [ ! -e "$mark" ]; then
    echo "Not touching $pkg: it is not ours." >&2
    exit 1
fi
# Already installed and only the design changes: touch nothing else.
if { [ "$1" = classic ] || [ "$1" = island ]; } && [ -e "$mark" ] && [ -e "$panel" ]; then
    write_design
    exit 0
fi
rm -rf "$pkg"   # only links and our own copies, checked above
if [ "$1" = "--remove" ]; then
    echo "KDE's own lock screen is back."
    exit 0
fi

mkdir -p "$pkg/contents"
touch "$mark"
cp "$system/metadata.json" "$pkg/"
for item in "$system"/contents/*; do
    [ "$(basename "$item")" = lockscreen ] || ln -s "$item" "$pkg/contents/"
done
cp -r "$(cd "$(dirname "$0")/.." && pwd)/lockscreen" "$pkg/contents/lockscreen"
write_design
echo "Eidos lock screen installed."
