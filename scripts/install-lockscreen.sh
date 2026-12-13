#!/bin/bash
# Makes KDE show the Eidos lock screen. Undo with:  install-lockscreen.sh --remove
#   install-lockscreen.sh [classic|island] [true|false]
#       pick a design, and a 24-hour clock or not (Settings does this)
#
# KDE takes the lock screen from its desktop package. A copy of that package in
# the home folder wins over the system one, so this builds one where only the
# lock screen is ours and everything else is copied from the system. Real
# copies, not links: KDE refuses links out of the package, which broke its shut
# down window. They are copied again at each login, so KDE updates reach them.
#
# Ours uses KDE's private lock screen parts, which a new Plasma release can
# change. So the Plasma version is noted at install, and if a login finds a
# different one, KDE's own lock screen takes over until a design is picked in
# Settings again (or this script runs again). That way an update can never leave
# a lock screen that does not unlock.
set -e
system=/usr/share/plasma/shells/org.kde.plasma.desktop
pkg="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/shells/org.kde.plasma.desktop"
mark="$pkg/made-by-eidos"
unit="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/eidos-kde-files.service"
paused="$pkg/paused"

plasma_version() {   # "6.8": bug fix releases keep the parts we use
    QT_QPA_PLATFORM=offscreen timeout 10 plasmashell --version 2>/dev/null \
        | grep -o '[0-9]\+\.[0-9]\+' | head -1
}

copy_system() {
    cp "$system/metadata.json" "$pkg/"
    for item in "$system"/contents/*; do
        name=$(basename "$item")
        [ "$name" = lockscreen ] && [ ! -e "$paused" ] && continue
        rm -rf "$pkg/contents/${name:?}"   # removes a link itself, not what it points to
        cp -RL "$item" "$pkg/contents/$name"
    done
}
if [ "$1" = "--refresh" ]; then
    [ -e "$mark" ] || exit 0
    before=$(cat "$pkg/plasma-version" 2>/dev/null || true)
    now=$(plasma_version)
    # Installed before versions were noted: the one running now is the one it works on.
    [ -n "$before" ] || { [ -z "$now" ] || echo "$now" > "$pkg/plasma-version"; }
    if [ ! -e "$paused" ] && [ -n "$before" ] && [ -n "$now" ] && [ "$before" != "$now" ]; then
        rm -rf "$pkg/eidos-lockscreen"
        mv "$pkg/contents/lockscreen" "$pkg/eidos-lockscreen"   # kept, not used
        printf '%s %s\n' "$before" "$now" > "$paused"
    fi
    copy_system
    exit 0
fi

panel="$pkg/contents/lockscreen/Panel.qml"
case "$1" in
    classic) design=LockPanel ;;
    island)  design=IslandPanel ;;
    # No design named: keep the one in use (or set aside by a Plasma update).
    *) design=$(cat "$panel" "$pkg/eidos-lockscreen/Panel.qml" 2>/dev/null \
                | grep -ow 'IslandPanel\|LockPanel' | tail -1) ;;
esac
design=${design:-LockPanel}
case "$2" in
    true|false) clock24=$2 ;;
    *) clock24=$(cat "$panel" "$pkg/eidos-lockscreen/Panel.qml" 2>/dev/null | grep -o 'clock24: true' | head -1) ;;
esac
write_design() {   # in one step, so a lock can never read half a file
    case "$clock24" in
        *true) echo "$design { clock24: true }" ;;
        *) echo "$design {}" ;;
    esac > "$panel.new"
    mv "$panel.new" "$panel"
}

if [ -e "$pkg" ] && [ ! -e "$mark" ]; then
    echo "Not touching $pkg: it is not ours." >&2
    exit 1
fi
# Already installed and only the design or clock changes: touch nothing else.
# A copy from before the 24-hour clock would not load with it, so that one is replaced.
if { [ "$1" = classic ] || [ "$1" = island ]; } && grep -qs clock24 "$pkg/contents/lockscreen/$design.qml" && [ ! -e "$paused" ] && [ ! -L "$pkg/contents/logout" ]; then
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
plasma_version > "$pkg/plasma-version"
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
