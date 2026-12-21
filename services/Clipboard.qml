import QtQuick
import Quickshell
import Quickshell.Io

// Keeps what gets copied (see scripts/clipboard.py).
Item {
    id: root
    readonly property string script: Quickshell.shellPath("scripts/clipboard.py")
    // On: unpinned history lives in the runtime folder (memory, emptied at logout)
    // and is never written to disk. Pinned items are always kept on disk.
    property bool memoryOnly: false
    // On: unpinned entries are cleared when the screen locks (pinned ones stay).
    property bool clearOnLock: true
    readonly property var helper: ["python3", script].concat(memoryOnly ? ["--memory"] : [])
    readonly property string folder: memoryOnly
        ? Quickshell.env("XDG_RUNTIME_DIR") + "/eidos/clipboard"
        : (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/eidos/clipboard"
    // Pinned items are always on disk, in their own folder.
    readonly property string pinnedFolder: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/eidos/clipboard/pinned"
    property var unpinned: []
    property var pinnedEntries: []
    property var entries: []
    function publish() {
        const pinnedIds = new Set(pinnedEntries.map(e => e.id))
        entries = unpinned.filter(e => !pinnedIds.has(e.id)).concat(pinnedEntries)
    }
    // Pinned first, then newest first.
    readonly property var sorted: entries.slice().sort((a, b) => (b.pinned - a.pinned) || (b.time - a.time))

    function run(command, id) { Quickshell.execDetached(helper.concat([command], id ? [id] : [])) }
    function refresh() { run("prune") }
    // Moves the history to the chosen place, and restarts the watcher so new
    // copies go there too. Also run at start, in case the setting changed while
    // Eidos was not running.
    property bool moving: true
    property bool again: false   // flipped while a move runs: move once more after it
    function relocate() {
        moving = true
        if (mover.running) again = true
        else move()
    }
    // The command is set here, not bound: a binding may not have caught up yet.
    function move() {
        mover.command = ["python3", script].concat(memoryOnly ? ["--memory"] : [], ["adopt"])
        mover.running = true
    }
    onMemoryOnlyChanged: relocate()
    Component.onCompleted: relocate()
    Process {
        id: mover
        onExited: {
            if (root.again) { root.again = false; root.move(); return }
            root.moving = false
            history.reload()
        }
    }

    // setpriv ends the watcher together with Eidos, even if it is killed.
    Process {
        id: watcher
        command: ["setpriv", "--pdeathsig", "TERM", "wl-paste", "--watch"].concat(root.helper, ["store"])
        running: !root.moving
        // Each copy says "stored". Until the history file exists there is nothing
        // to watch, so this is what loads it the first time.
        stdout: SplitParser { onRead: if (!history.loaded) history.reload() }
        // Started again after it stops. If it keeps stopping straight away (no
        // wl-paste, no Wayland), wait longer each time, up to 5 minutes.
        property double startedAt: 0
        onStarted: startedAt = Date.now()
        onExited: {
            if (root.moving) return      // stopped on purpose, to move
            retry.interval = Date.now() - startedAt > 60000 ? 5000 : Math.min(retry.interval * 2, 300000)
            retry.start()
        }
    }
    Timer { id: retry; interval: 5000; onTriggered: if (!root.moving) watcher.running = true }
    // KDE announces the lock on the session bus; each time, the unpinned history is cleared.
    // setpriv ends the monitor together with Eidos.
    Process {
        id: lockWatch
        command: ["setpriv", "--pdeathsig", "TERM", "dbus-monitor", "--session", "type='signal',interface='org.freedesktop.ScreenSaver',member='ActiveChanged'"]
        running: root.clearOnLock
        stdout: SplitParser { onRead: line => { if (line.includes("boolean true")) root.run("clear") } }
    }
    Timer { interval: 5 * 60 * 1000; repeat: true; running: true; triggeredOnStart: true; onTriggered: root.refresh() }

    FileView {
        id: history
        path: root.folder + "/index.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.unpinned = JSON.parse(text()) } catch (e) { root.unpinned = [] }
            root.publish()
        }
    }

    FileView {
        id: pinnedHistory
        path: root.pinnedFolder + "/index.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.pinnedEntries = JSON.parse(text()) } catch (e) { root.pinnedEntries = [] }
            root.publish()
        }
    }
}
