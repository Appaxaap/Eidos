import QtQuick
import Quickshell
import Quickshell.Io

// Work going on in the background: a long terminal command (told by the shell
// hook in terminal/), a browser download, or packages being installed.
Item {
    id: root
    property bool wanted: true
    // { key, name, detail, state: "running" | "done" | "failed", since }
    property var jobs: []
    property var closed: []     // commands that ended before their start arrived
    property double now: Date.now()

    // A command shows only once it has run this long.
    readonly property int patience: 8000
    // These wait for the user, so they are not work to report.
    readonly property var interactive: /^(vim?|nvim|nano|hx|emacs|ssh|mosh|tmux|herdr|screen|less|more|man|top|htop|btop|watch|tail|journalctl|claude|codex|fish|zsh|bash|sh|su|python3?|node|lazygit|yazi|ranger|nnn|fzf)$/
    readonly property var shown: jobs.filter(j => j.state !== "running" || now - j.since >= (j.key.startsWith("cmd:") ? patience : 0))
    readonly property var current: shown.length ? shown[shown.length - 1] : null

    function put(key, name, detail, state) {
        const old = jobs.find(j => j.key === key)
        const job = { key: key, name: name, detail: detail, state: state, since: old && old.state === state ? old.since : Date.now() }
        jobs = old ? jobs.map(j => j.key === key ? job : j) : jobs.concat([job])
        now = Date.now()
    }
    function drop(key) { jobs = jobs.filter(j => j.key !== key) }

    // Only the program and its action are kept: the rest can hold passwords.
    function label(command) {
        const words = command.trim().split(/\s+/).filter(w => !/^(sudo|doas|env|time|nice|nohup)$|=|^-/.test(w))
        const program = (words[0] || "").split("/").pop()
        if (interactive.test(program)) return ""
        return /^[A-Za-z][\w:-]{0,15}$/.test(words[1] || "") ? program + " " + words[1] : program
    }
    function start(id, command) {
        const name = label(command)
        if (wanted && name !== "" && !closed.includes(id)) put("cmd:" + id, name, "", "running")
    }
    function end(id, status) {
        closed = closed.concat([id]).slice(-20)
        const job = jobs.find(j => j.key === "cmd:" + id)
        if (!job) return
        // Stopped with Ctrl+C, or over before it was ever shown: nothing to say.
        if (status === 130 || Date.now() - job.since < patience) drop(job.key)
        else put(job.key, job.name, "", status === 0 ? "done" : "failed")
    }

    // Downloads and package installs leave a file behind while they run.
    function read(text) {
        const lines = text.split("\n").filter(l => l !== "").map(l => l.split("\t"))
        const found = {}
        for (const [kind, size, name] of lines) {
            if (kind === "part") found["get:" + name] = { name: name.replace(/\.(part|crdownload)$/, "").replace(/^Unconfirmed \d+$/, "Download"), detail: (size / 1e6).toFixed(size < 1e7 ? 1 : 0) + " MB", size: +size }
            if (kind === "lock") found["packages"] = { name: "Packages", detail: "installing", size: 0 }
        }
        const finished = lines.filter(l => l[0] === "new")
        for (const job of jobs.filter(j => !j.key.startsWith("cmd:") && j.state === "running" && !found[j.key])) {
            // A finished download leaves a whole file at least as big as what we last saw.
            const whole = finished.find(l => +l[1] >= job.size)
            if (job.key === "packages") put(job.key, job.name, "", "done")
            else if (whole) put(job.key, whole[2], "", "done")
            else drop(job.key)
        }
        for (const key in found) {
            put(key, found[key].name, found[key].detail, "running")
            jobs.find(j => j.key === key).size = found[key].size
        }
    }
    Process {
        id: look
        command: ["sh", "-c", 'd=$(xdg-user-dir DOWNLOAD 2>/dev/null); d=${d:-$HOME/Downloads}
            find "$d" -maxdepth 2 -type f -mmin -1 \\( -name "*.part" -o -name "*.crdownload" \\) -printf "part\\t%s\\t%f\\n" 2>/dev/null
            find "$d" -maxdepth 2 -type f -cmin -0.2 ! -name "*.part" ! -name "*.crdownload" -printf "new\\t%s\\t%f\\n" 2>/dev/null
            [ -e /var/lib/pacman/db.lck ] && printf "lock\\t0\\tpacman\\n"; true']
        stdout: StdioCollector { onStreamFinished: root.read(text) }
    }
    Timer {
        interval: 2000
        repeat: true
        running: root.wanted
        onTriggered: look.running = true
    }
    // Lets a command appear once it is old enough, and clears finished ones.
    Timer {
        interval: 1000
        repeat: true
        running: root.jobs.length > 0
        onTriggered: {
            root.now = Date.now()
            if (root.jobs.some(j => j.state !== "running" && root.now - j.since > 6000))
                root.jobs = root.jobs.filter(j => j.state === "running" || root.now - j.since <= 6000)
        }
    }
    onWantedChanged: if (!wanted) jobs = []
}
