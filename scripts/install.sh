#!/usr/bin/env bash
# Installs Eidos into ~/.config/quickshell/eidos, starts it at login (and again
# if it is ever killed) and registers its shortcuts. Run again after changing the project.
set -euo pipefail
source="$(dirname "$(dirname "$(realpath "$0")")")"
target="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/eidos"
autostart="${XDG_CONFIG_HOME:-$HOME/.config}/autostart"
units="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"

# Stops here, before changing anything, if something needed is missing.
bash "$source/scripts/check-requirements.sh"

mkdir -p "$target" "$units"
# --remove-destination replaces each file with a new one instead of writing into
# it, so a running Eidos keeps reading its old files (fonts, images) safely.
cp -R --remove-destination "$source"/{shell.qml,modules,services,ui,scripts,sounds,lockscreen,terminal} "$target"/
# Files taken out of the project are taken out of the installed copy too, so an
# old file cannot be loaded by mistake.
for dir in modules services ui scripts sounds lockscreen terminal; do
    (cd "$target/$dir" && find . -type f) | while IFS= read -r file; do
        [ -e "$source/$dir/$file" ] || rm -f "$target/$dir/$file"
    done
    find "$target/$dir" -mindepth 1 -type d -empty -delete
done
# The release it came from, for Settings (for example 1.0.2, or 1.0.2-4-g956bf46
# between releases). Outside a git clone there is none, and Settings says "development".
if version="$(git -C "$source" describe --tags 2>/dev/null)"; then
    printf '%s\n' "$version" > "$target/version"
else
    rm -f "$target/version"
fi
# Left over from the old name, Aither, and from the old way of starting at login.
rm -f "$autostart/eidos-shell.desktop" "$autostart/aither-shell.desktop" "${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/conf.d/99-aither-emoji.conf"

# Long commands show in the notch. fish reads this folder by itself; for zsh see
# terminal/eidos-activity.zsh. Undo: delete the file.
if command -v fish >/dev/null; then
    hooks="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d"
    mkdir -p "$hooks"
    cp "$source/terminal/eidos-activity.fish" "$hooks/eidos-activity.fish"
fi

# Memory: hand unused memory back to the system sooner. On laptops where the
# screen runs on Intel or AMD, also don't load NVIDIA's driver, which a bar
# does not need.
settings='Environment=MALLOC_CONF=narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0,background_thread:true'
vendors=/usr/share/glvnd/egl_vendor.d
if [ -e "$vendors/10_nvidia.json" ] && [ -e "$vendors/50_mesa.json" ]; then
    for card in /sys/class/drm/card?; do
        if [ "$(cat "$card/device/boot_vga" 2>/dev/null)" = 1 ] && [ "$(basename "$(readlink "$card/device/driver")")" != nvidia ]; then
            settings+=$'\n'"Environment=__EGL_VENDOR_LIBRARY_FILENAMES=$vendors/50_mesa.json"
        fi
    done
fi

# KillMode=process: anything Eidos started stays open when the shell restarts.
# Quickshell is found wherever it is installed (/usr/bin, /usr/local/bin, ...).
qs="$(command -v qs)"
cat > "$units/eidos.service" <<UNIT
[Unit]
Description=Eidos shell
PartOf=graphical-session.target
After=plasma-core.target plasma-plasmashell.service

[Service]
$settings
ExecStart=$qs -n -p "$target"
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

# If the Eidos lock screen is in use, update it too, keeping the chosen design.
if [ -e "${XDG_DATA_HOME:-$HOME/.local/share}/plasma/shells/org.kde.plasma.desktop/made-by-eidos" ]; then
    bash "$source/scripts/install-lockscreen.sh" >/dev/null
fi

# The box that asks to unlock your keyring gets Eidos's look. Only that program
# uses this theme. Undo: delete the service file and the theme folder.
data="${XDG_DATA_HOME:-$HOME/.local/share}"
service="$data/dbus-1/services/org.gnome.keyring.SystemPrompter.service"
if [ -x /usr/lib/gcr-prompter ] && { [ ! -e "$service" ] || grep -q 'GTK_THEME=Eidos-prompt' "$service"; }; then
    mkdir -p "$data/themes/Eidos-prompt/gtk-3.0" "$(dirname "$service")"
    cp "$source/scripts/password-box.css" "$data/themes/Eidos-prompt/gtk-3.0/gtk.css"
    printf '[D-BUS Service]\nName=org.gnome.keyring.SystemPrompter\nExec=/usr/bin/env GTK_THEME=Eidos-prompt /usr/lib/gcr-prompter\n' > "$service"
    busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig >/dev/null || true
fi

# Sandboxed apps (Flatpak browsers) notify through a "portal", which KDE sends
# to Plasma's own notification widget. Send them to Eidos instead.
# Undo: delete this file and run `systemctl --user restart xdg-desktop-portal`.
# Skipped when KDE's portal is not installed: there is nothing to redirect.
portals="${XDG_CONFIG_HOME:-$HOME/.config}/xdg-desktop-portal/kde-portals.conf"
kde_portals=/usr/share/xdg-desktop-portal/kde-portals.conf
if [ ! -e "$portals" ] && [ -r "$kde_portals" ]; then
    mkdir -p "$(dirname "$portals")"
    sed 's/^\(org\.freedesktop\.impl\.portal\.Notification\)=.*/\1=gtk/' "$kde_portals" > "$portals"
    systemctl --user restart xdg-desktop-portal || true
fi
# If Apple's emoji font is installed (it is not shipped with Eidos), make
# apps on this computer use it. Undo: delete this file.
emoji="${XDG_CONFIG_HOME:-$HOME/.config}/fontconfig/conf.d/99-eidos-emoji.conf"
if [ -n "$(fc-list ':family=Apple Color Emoji')" ]; then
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
# Eidos shows its own volume and brightness popups, so KDE's are turned off.
# What was there before is kept, and uninstall.sh puts it back.
if [ -z "$(kreadconfig6 --file plasmarc --group OSD --key EidosSaved)" ]; then
    was="$(kreadconfig6 --file plasmarc --group OSD --key Enabled)"
    kwriteconfig6 --file plasmarc --group OSD --key EidosSaved "${was:-unset}"
    [ "$was" = false ] || osd_note=1
fi
kwriteconfig6 --file plasmarc --group OSD --key Enabled --type bool false
# A running Eidos reloads by itself while files are copied, and a reload that
# catches a half-written file fails and keeps the old version. Restart it once
# everything is in place (only if it is running; a first install starts it later).
systemctl --user try-restart eidos.service
echo "Installed to $target"
# KDE's desktop reads that setting only when it starts.
[ -z "${osd_note:-}" ] || echo "KDE's own volume and brightness popups go away after you log out and back in."
