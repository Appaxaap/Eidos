import QtQuick
import Quickshell
import Quickshell.Io

// Counts pending updates on Arch, Fedora, openSUSE and Debian or Ubuntu, plus
// Flatpak apps. Looking never changes the system; updating happens in a terminal,
// where the package manager asks before installing.
Scope {
    id: root
    property bool known: false
    property bool failed: false
    property int repo: 0
    property int aur: 0
    property int flatpak: 0
    property real download: 0   // bytes, system packages only
    property real free: 0
    property double checkedAt: 0
    readonly property int total: repo + aur + flatpak
    readonly property bool checking: check.running
    readonly property bool tooBig: download > free

    // The answer is kept for half an hour.
    function refresh() {
        if (!check.running && Date.now() - checkedAt > 1800000) check.running = true
    }
    function run() {
        checkedAt = 0
        known = false
        Launch.run(["sh", "-c", `
if command -v arch-update >/dev/null; then set -- arch-update
else
    if command -v pacman >/dev/null; then
        for helper in paru yay; do command -v $helper >/dev/null && { set -- $helper -Syu; break; }; done
        [ $# -eq 0 ] && set -- sudo pacman -Syu
    elif command -v dnf >/dev/null; then set -- sudo dnf upgrade
    elif command -v zypper >/dev/null; then set -- sudo zypper update
    elif command -v apt >/dev/null; then set -- sh -c 'sudo apt update && sudo apt upgrade'
    fi
    # arch-update covers Flatpak apps; the others leave them out.
    if command -v flatpak >/dev/null; then
        if [ $# -eq 0 ]; then set -- flatpak update
        else set -- sh -c '"$@"; flatpak update' sh "$@"; fi
    fi
    # These close with the terminal; keep it open to read what happened.
    set -- sh -c '"$@"; printf "\\nPress Enter to close. "; read _' sh "$@"
fi
# Ghostty first: Eidos colours it. Then the terminal the system names as default.
for term in ghostty xdg-terminal-exec konsole kitty alacritty foot; do
    command -v $term >/dev/null || continue
    case $term in ghostty|konsole|alacritty) exec $term -e "$@" ;; *) exec $term "$@" ;; esac
done
notify-send -a Eidos "No terminal found" "Install a terminal such as Konsole to install updates."
`])
    }

    function read(text) {
        const value = name => Number((text.match(new RegExp("^" + name + " (\\d+)$", "m")) || [])[1] || 0)
        failed = /^failed$/m.test(text)
        repo = value("repo")
        aur = value("aur")
        flatpak = value("flatpak")
        download = value("download")
        free = value("free")
        known = true
        checkedAt = failed ? 0 : Date.now()
    }

    Process {
        id: check
        command: ["sh", "-c", `
if command -v pacman >/dev/null; then
    list=$(checkupdates 2>/dev/null); [ $? -eq 1 ] && echo failed
    echo repo $(printf '%s' "$list" | grep -c .)
    helper=$(command -v paru || command -v yay)
    echo aur $([ -n "$helper" ] && "$helper" -Qua 2>/dev/null | grep -c .)
    [ -n "$list" ] && pacman -Sup --dbpath "\${TMPDIR:-/tmp}/checkup-db-$(id -u)" --logfile /dev/null --print-format '%s' 2>/dev/null |
        awk '/^[0-9]+$/ { total += $1 } END { printf "download %.0f\\n", total }'
    cache=/var/cache/pacman/pkg
elif command -v dnf >/dev/null; then
    # Exit 100 means updates are waiting, 1 means the check failed.
    list=$(dnf -q check-update 2>/dev/null); [ $? -eq 1 ] && echo failed
    echo repo $(printf '%s\\n' "$list" | awk 'NF == 3 && $1 ~ /\\./' | grep -c .)
elif command -v zypper >/dev/null; then
    list=$(zypper -nq list-updates 2>/dev/null) || echo failed
    echo repo $(printf '%s\\n' "$list" | grep -c '^v ')
elif command -v apt >/dev/null; then
    # Uses the package lists the system last fetched; refreshing them needs root.
    echo repo $(apt list --upgradable 2>/dev/null | grep -c 'upgradable from')
fi
echo flatpak $(flatpak remote-ls --updates --columns=application 2>/dev/null | grep -c .)
echo free $(df -B1 --output=avail "\${cache:-/var}" | tail -n1)
`]
        stdout: StdioCollector { onStreamFinished: root.read(text) }
    }
}
