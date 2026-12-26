#!/usr/bin/env bash
# Says what is missing before anything is installed. Exits 1 if Eidos cannot run.
# Package names are for Arch-based systems.
missing=() optional=()

need() { command -v "$1" >/dev/null || missing+=("$2"); }
want() { command -v "$1" >/dev/null || optional+=("$2|$3"); }

need qs quickshell
need plasmashell plasma-workspace
need python3 python
python3 -c 'from gi.repository import Gio' 2>/dev/null || missing+=(python-gobject)
need wl-copy wl-clipboard
need qdbus6 qt6-tools
need kreadconfig6 kconfig
need kbuildsycoca6 kservice
need pw-play pipewire-audio
need notify-send libnotify
need busctl systemd
need gdbus glib2
need dbus-monitor dbus
need setpriv util-linux
[ -r /usr/share/plasma/emoji/en.dict ] || missing+=(plasma-desktop)

want brightnessctl brightnessctl "brightness, if KDE's own control is unavailable"
want qalc libqalculate "calculator in the app menu"
want tesseract "tesseract tesseract-data-eng" "copying text out of a screenshot"
want magick imagemagick "better text reading from screenshots"
command -v pacman >/dev/null && want checkupdates pacman-contrib "counting updates"
want kdialog kdialog "choosing a wallpaper folder or your own background colour"
want wireplumber wireplumber "the equalizer (0.5 or newer)"
want mpv mpv "the music player"
want cava cava "the spectrum analyzer in the music player"
want ffprobe ffmpeg "song names and covers in the music player"
want gpu-screen-recorder gpu-screen-recorder "recording the screen"
[ -e /usr/lib/qt6/qml/QMLTermWidget/qmldir ] || optional+=("qmltermwidget|the console that opens out of the notch")
want fastfetch fastfetch "your distribution's logo on the console's welcome screen"
want xdg-open xdg-utils "opening folders in your file manager"
want nmcli networkmanager "the airplane mode tile in Pixel quick settings"
want kmenuedit kmenuedit "Edit Application in the app menu"
want kdeconnect-app kdeconnect "the phone tile in Pixel quick settings"

if [ "${#missing[@]}" -gt 0 ]; then
    echo "Eidos needs these first: ${missing[*]}" >&2
    echo "On Arch-based systems:  sudo pacman -S ${missing[*]}" >&2
    exit 1
fi
if [ "${#optional[@]}" -gt 0 ]; then
    echo "Optional, not installed (everything else works without them):"
    for item in "${optional[@]}"; do printf '  %-32s %s\n' "${item%%|*}" "${item#*|}"; done
fi
if [[ "${XDG_CURRENT_DESKTOP:-}" != *KDE* ]] || [ "${XDG_SESSION_TYPE:-}" != wayland ]; then
    echo "Warning: Eidos is made for KDE Plasma on Wayland, and this does not look like it." >&2
fi
