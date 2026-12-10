#!/usr/bin/env bash
# Usage: polkit.sh on|off
# on:  Eidos answers password requests, so KDE's own box is kept out of the way.
# off: KDE's box comes back and everything this script added is removed.
#
# Only one program can answer these requests. While Eidos runs it takes over,
# and when it stops for any reason KDE's box starts again, so a request is
# never left with nobody to ask for the password.
config="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
kde="$config/plasma-polkit-agent.service.d/eidos.conf"
own="$config/eidos.service.d/polkit.conf"
flag="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/eidos-polkit"

case "$1" in
on)
    # Only Eidos's service clears the flag when it stops. Run any other way, the
    # flag would stay and KDE's box would never come back, so KDE keeps the job.
    if ! grep -q '/eidos\.service/\|/eidos\.service$' /proc/self/cgroup; then
        echo "polkit.sh: Eidos is not running as eidos.service; KDE's box stays in use." >&2
        exit 1
    fi
    changed=0
    if [ ! -e "$kde" ]; then
        mkdir -p "$(dirname "$kde")"
        printf '[Unit]\nConditionPathExists=!%%t/eidos-polkit\n' > "$kde"
        changed=1
    fi
    if [ ! -e "$own" ]; then
        mkdir -p "$(dirname "$own")"
        cat > "$own" <<'UNIT'
[Service]
ExecStartPre=-/usr/bin/touch %t/eidos-polkit
ExecStartPre=-/usr/bin/systemctl --user stop plasma-polkit-agent.service
ExecStopPost=-/usr/bin/rm -f %t/eidos-polkit
ExecStopPost=-/usr/bin/systemctl --user start plasma-polkit-agent.service
UNIT
        changed=1
    fi
    [ "$changed" = 1 ] && systemctl --user daemon-reload
    touch "$flag"
    systemctl --user stop plasma-polkit-agent.service
    ;;
off)
    [ -e "$kde" ] || [ -e "$own" ] || [ -e "$flag" ] || exit 0
    rm -f "$kde" "$own" "$flag"
    rmdir "$(dirname "$kde")" "$(dirname "$own")" 2>/dev/null
    systemctl --user daemon-reload
    sleep 0.5   # Eidos lets go of the requests first
    systemctl --user start plasma-polkit-agent.service
    ;;
*)
    echo "usage: polkit.sh on|off" >&2
    exit 2
    ;;
esac
