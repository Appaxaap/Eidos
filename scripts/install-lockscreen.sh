#!/bin/bash
# Makes KDE show the Eidos lock screen. Undo with:  install-lockscreen.sh --remove
#
# KDE takes the lock screen from its desktop package. A copy of that package in
# the home folder wins over the system one, so this builds one where only the
# lock screen is ours and everything else points back to the system files.
set -e
system=/usr/share/plasma/shells/org.kde.plasma.desktop
pkg="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/shells/org.kde.plasma.desktop"
mark="$pkg/made-by-eidos"

if [ -e "$pkg" ] && [ ! -e "$mark" ]; then
    echo "Not touching $pkg: it is not ours." >&2
    exit 1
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
echo "Eidos lock screen installed."
