#!/usr/bin/env bash
# Removes Eidos and gives KDE its shortcuts, Alt+Tab, overview and lock screen
# back. Only what Eidos made is removed.   uninstall.sh [--yes]
set -uo pipefail
here="$(dirname "$(realpath "$0")")"
config="${XDG_CONFIG_HOME:-$HOME/.config}"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
state="${XDG_STATE_HOME:-$HOME/.local/state}"
target="$config/quickshell/eidos"
failed=

if [ "${1:-}" != --yes ]; then
    read -rp "Remove Eidos, including its clipboard history? [y/N] " answer
    [[ "$answer" == [yY]* ]] || { echo "Nothing changed."; exit 0; }
fi
step() { "$@" || { echo "  could not run: $*" >&2; failed=1; }; }

# Stop it first, so it cannot put anything back.
if [ -e "$config/systemd/user/eidos.service" ]; then
    step systemctl --user disable --now --quiet eidos.service
    rm -f "$config/systemd/user/eidos.service"
fi
command -v qs >/dev/null && qs kill -p "$target" >/dev/null 2>&1

# KDE's own password box, if Eidos had taken over.
step bash "$here/polkit.sh" off

# Shortcuts: only if ours are there, so KDE's keys are not reset for nothing.
if [ -e "$data/applications/eidos-key-launcher.desktop" ]; then
    step python3 "$here/install-shortcuts.py" --remove
fi

step bash "$here/overview.sh" kde

# The tiling script and its two keys.
step qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript eidos-tiling
for key in EidosTilingToggle EidosTilingFloat; do
    step kwriteconfig6 --file kglobalshortcutsrc --group kwin --key "$key" --delete
done
step kwriteconfig6 --file kwinrc --group Script-eidos-tiling --key reduceMotion --delete

# Alt+Tab back to KDE's default, only if one of ours is selected.
if [[ "$(kreadconfig6 --file kwinrc --group TabBox --key LayoutName)" == eidos-* ]]; then
    step kwriteconfig6 --file kwinrc --group TabBox --key LayoutName --delete
    step kwriteconfig6 --file kwinrc --group TabBox --key DelayTime --delete
    step qdbus6 org.kde.KWin /KWin reconfigure
fi
for dir in "$data"/kwin/tabbox/eidos-{cards,drop,droptop}{,-??????} "$data"/kwin/tabbox/eidos-drop-top; do
    [ -f "$dir/contents/ui/main.qml" ] && rm -r "$dir"
done

if [ -e "$data/plasma/shells/org.kde.plasma.desktop/made-by-eidos" ]; then
    step bash "$here/install-lockscreen.sh" --remove
fi

# The password box look.
prompter="$data/dbus-1/services/org.gnome.keyring.SystemPrompter.service"
if grep -qs 'GTK_THEME=Eidos-prompt' "$prompter"; then
    rm -f "$prompter"
    busctl --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus ReloadConfig >/dev/null 2>&1
fi
rm -rf "$data/themes/Eidos-prompt"

# Notifications from sandboxed apps: delete the file only if it is still exactly
# what the installer wrote.
portals="$config/xdg-desktop-portal/kde-portals.conf"
system=/usr/share/xdg-desktop-portal/kde-portals.conf
if [ -f "$portals" ] && [ -f "$system" ]; then
    if sed 's/^\(org\.freedesktop\.impl\.portal\.Notification\)=.*/\1=gtk/' "$system" | cmp -s - "$portals"; then
        rm -f "$portals"
        step systemctl --user restart xdg-desktop-portal
    else
        echo "Left $portals alone: it differs from what Eidos writes."
    fi
fi

# The accent colours Eidos gave Ghostty. A line in Ghostty's own config still
# points at this file, but it is marked optional, so Ghostty ignores a missing one.
rm -f "$config/ghostty/eidos-colors" "$config/fish/conf.d/eidos-activity.fish"

if [ -e "$config/fontconfig/conf.d/99-eidos-emoji.conf" ]; then
    rm -f "$config/fontconfig/conf.d/99-eidos-emoji.conf"
    fc-cache -f >/dev/null 2>&1
fi

# KDE's volume and brightness popups: back to what they were before Eidos.
saved="$(kreadconfig6 --file plasmarc --group OSD --key EidosSaved)"
if [ -n "$saved" ]; then
    if [ "$saved" = unset ]; then
        kwriteconfig6 --file plasmarc --group OSD --key Enabled --delete
    else
        kwriteconfig6 --file plasmarc --group OSD --key Enabled "$saved"
    fi
    kwriteconfig6 --file plasmarc --group OSD --key EidosSaved --delete
fi

settings="$state/quickshell/by-shell/$(printf '%s' "$target/shell.qml" | md5sum | cut -d' ' -f1)"
rm -rf "$data/eidos"   # clipboard history
step systemctl --user daemon-reload
# The program itself goes last (this script may be running from inside it).
# A git folder there is someone's source code, so it is left alone.
if [ -f "$target/shell.qml" ] && [ ! -e "$target/.git" ]; then
    rm -rf "$target"
fi

echo
[ -z "$failed" ] && echo "Eidos is removed." || echo "Eidos is removed, but some steps failed (see above)."
[ -d "$settings" ] && echo "Your Eidos settings are kept in $settings (delete the folder if you don't want them)."
echo "If you had removed Plasma's panel: right-click the desktop and add a panel again."
