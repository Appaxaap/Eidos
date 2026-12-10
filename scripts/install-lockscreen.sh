#!/bin/bash
# Makes KDE show the Eidos lock screen. Undo with:  install-lockscreen.sh --remove
#   install-lockscreen.sh [classic|island]   pick a design (Settings does this)
#
# KDE takes the lock screen from its desktop package. A copy of that package in
# the home folder wins over the system one, so this builds one where only the
# lock screen is ours and everything else is copied from the system. Real
# copies, not links: KDE refuses links out of the package, which broke its shut
# down window. They are copied again at each login, so KDE updates reach them.
set -e
system=/usr/share/plasma/shells/org.kde.plasma.desktop
pkg="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/shells/org.kde.plasma.desktop"
mark="$pkg/made-by-eidos"
unit="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/eidos-kde-files.service"

copy_system() {
    cp "$system/metadata.json" "$pkg/"
    for item in "$system"/contents/*; do
        name=$(basename "$item")
        [ "$name" = lockscreen ] && continue
        rm -rf "$pkg/contents/${name:?}"   # removes a link itself, not what it points to
        cp -RL "$item" "$pkg/contents/$name"
    done
}
if [ "$1" = "--refresh" ]; then
    [ ! -e "$mark" ] || copy_system
    exit 0
fi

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
if { [ "$1" = classic ] || [ "$1" = island ]; } && [ -e "$panel" ] && [ ! -L "$pkg/contents/logout" ]; then
    write_design
    exit 0
fi
rm -rf "$pkg"   # only links and our own copies, checked above
if [ "$1" = "--remove" ]; then
    systemctl --user disable --quiet eidos-kde-files.service 2>/dev/null || true
    rm -f "$unit"
    echo "KDE's own lock screen is back."
    exit 0
fi

mkdir -p "$pkg/contents" "$(dirname "$unit")"
touch "$mark"
copy_system
cp -R "$(cd "$(dirname "$0")/.." && pwd)/lockscreen" "$pkg/contents/lockscreen"
write_design

cp "$0" "$pkg/refresh.sh"
cat > "$unit" <<UNIT
[Unit]
Description=Copy KDE's files into the Eidos lock screen package
Before=plasma-plasmashell.service

[Service]
Type=oneshot
ExecStart=/bin/bash "$pkg/refresh.sh" --refresh

[Install]
WantedBy=plasma-workspace.target
UNIT
systemctl --user daemon-reload
systemctl --user enable --quiet eidos-kde-files.service
echo "Eidos lock screen installed."
