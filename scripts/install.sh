#!/usr/bin/env bash
# Installs Eidos into ~/.config/quickshell/eidos, starts it at login (and again
# if it is ever killed) and registers its shortcuts. Run again after changing the project.
set -euo pipefail
source="$(dirname "$(dirname "$(realpath "$0")")")"
target="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/eidos"
autostart="${XDG_CONFIG_HOME:-$HOME/.config}/autostart"
units="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

mkdir -p "$target" "$units"
cp -r "$source"/{shell.qml,modules,services,ui,scripts,sounds} "$target"/
# Left over from the old name, Aither, and from the old way of starting at login.
rm -f "$autostart/eidos-shell.desktop" "$autostart/aither-shell.desktop" "${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/conf.d/99-aither-emoji.conf"

# KillMode=process: apps opened from Eidos stay open when the shell restarts.
# The clipboard watcher stays too, so stop it before starting a new one.
cat > "$units/eidos.service" <<UNIT
[Unit]
Description=Eidos shell
PartOf=graphical-session.target
After=plasma-core.target plasma-plasmashell.service

[Service]
ExecStartPre=-/usr/bin/pkill -f "^wl-paste --watch python3 $target/"
ExecStart=/usr/bin/qs -n -p "$target"
Restart=on-failure
RestartSec=1
KillMode=process
OOMPolicy=continue

[Install]
WantedBy=plasma-workspace.target
UNIT
systemctl --user daemon-reload
systemctl --user enable --quiet eidos.service

python3 "$target/scripts/install-shortcuts.py"

# Sandboxed apps (Flatpak browsers) notify through a "portal", which KDE sends
# to Plasma's own notification widget. Send them to Eidos instead.
# Undo: delete this file and run `systemctl --user restart xdg-desktop-portal`.
portals="${XDG_CONFIG_HOME:-$HOME/.config}/xdg-desktop-portal/kde-portals.conf"
if [ ! -e "$portals" ]; then
    mkdir -p "$(dirname "$portals")"
    sed 's/^\(org\.freedesktop\.impl\.portal\.Notification\)=.*/\1=gtk/' /usr/share/xdg-desktop-portal/kde-portals.conf > "$portals"
    systemctl --user restart xdg-desktop-portal
fi
# If Apple's emoji font is installed (it is not shipped with Eidos), make
# apps on this computer use it. Undo: delete this file.
emoji="${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/conf.d/99-eidos-emoji.conf"
if fc-list ':family=Apple Color Emoji' | grep -q .; then
    mkdir -p "$(dirname "$emoji")"
    {
        echo '<?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "fonts.dtd"><fontconfig>'
        for family in emoji "Noto Color Emoji" Twemoji; do
            echo "<match target=\"pattern\"><test qual=\"any\" name=\"family\"><string>$family</string></test><edit name=\"family\" mode=\"prepend\" binding=\"strong\"><string>Apple Color Emoji</string></edit></match>"
        done
        echo '</fontconfig>'
    } > "$emoji"
    fc-cache -f >/dev/null
else
    rm -f "$emoji"
fi
echo "Installed to $target"
