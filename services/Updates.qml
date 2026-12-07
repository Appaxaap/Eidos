import QtQuick
import Quickshell
import Quickshell.Io

// Counts pending updates. Looking never changes the system; updating happens in
// a terminal, where arch-update lists everything and asks before installing.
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
        Quickshell.execDetached(["ghostty", "-e", "arch-update"])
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
list=$(checkupdates 2>/dev/null); [ $? -eq 1 ] && echo failed
echo repo $(printf '%s' "$list" | grep -c .)
echo aur $(paru -Qua 2>/dev/null | grep -c .)
echo flatpak $(flatpak remote-ls --updates --columns=application 2>/dev/null | grep -c .)
[ -n "$list" ] && pacman -Sup --dbpath "\${TMPDIR:-/tmp}/checkup-db-$(id -u)" --logfile /dev/null --print-format '%s' 2>/dev/null |
    awk '/^[0-9]+$/ { total += $1 } END { printf "download %.0f\\n", total }'
echo free $(df -B1 --output=avail /var/cache/pacman/pkg | tail -n1)
`]
        stdout: StdioCollector { onStreamFinished: root.read(text) }
    }
}
