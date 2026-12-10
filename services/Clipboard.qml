import QtQuick
import Quickshell
import Quickshell.Io

// Keeps what gets copied (see scripts/clipboard.py).
Item {
    id: root
    readonly property string script: Quickshell.shellPath("scripts/clipboard.py")
    property var entries: []
    // Pinned first, then newest first.
    readonly property var sorted: entries.slice().sort((a, b) => (b.pinned - a.pinned) || (b.time - a.time))

    function run(command, id) { Quickshell.execDetached(["python3", script, command].concat(id ? [id] : [])) }
    function refresh() { run("prune") }

    // setpriv ends the watcher together with Eidos, even if it is killed.
    Process {
        id: watcher
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "wl-paste", "--watch", "python3", root.script, "store"]
        // Each copy says "stored". Until the history file exists there is nothing
        // to watch, so this is what loads it the first time.
        stdout: SplitParser { onRead: if (!history.loaded) history.reload() }
        // Started again after it stops. If it keeps stopping straight away (no
        // wl-paste, no Wayland), wait longer each time, up to 5 minutes.
        property double startedAt: 0
        onStarted: startedAt = Date.now()
        onExited: {
            retry.interval = Date.now() - startedAt > 60000 ? 5000 : Math.min(retry.interval * 2, 300000)
            retry.start()
        }
    }
    Timer { id: retry; interval: 5000; onTriggered: watcher.running = true }
    Timer { interval: 5 * 60 * 1000; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.refresh() }

    FileView {
        id: history
        path: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/eidos/clipboard/index.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.entries = JSON.parse(text()) } catch (e) { root.entries = [] }
        }
    }
}
