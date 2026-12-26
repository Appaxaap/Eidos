import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

// Brings up whatever is playing: its window, wherever that is. Many players,
// every Chromium browser among them, can not do that when asked themselves, so
// the window is found by the program behind the player and KWin raises it.
Scope {
    id: root
    signal own()                    // Eidos's own music player is what plays
    property var player: null
    property var programs: []       // that program and what started it, nearest first

    function open(p) {
        if (!p) return
        if (p.dbusName.endsWith(".eidos_player")) { own(); return }
        player = p
        programs = []
        lookup.running = false
        lookup.running = true
    }
    // The window list is the dock's when there is one, else one for the moment.
    readonly property bool listed: OpenWindows.ready || (!!borrowed.item && borrowed.item.ready)
    LazyLoader { id: borrowed; active: root.player !== null && !OpenWindows.ready; WindowList {} }
    WindowList { id: hands; watching: false }
    property bool known: false
    onListedChanged: settle()
    Timer { id: giveUp; interval: 2500; onTriggered: root.finish([]) }
    Process {
        id: lookup
        // The name on the bus comes from another program: passed as a word, never as code.
        command: ["sh", "-c", 'p=$(busctl --user call org.freedesktop.DBus / org.freedesktop.DBus GetConnectionUnixProcessID s "$1" | cut -d" " -f2); while [ "${p:-0}" -gt 1 ]; do echo "$p"; p=$(sed "s/.*) . //; s/ .*//" "/proc/$p/stat" 2>/dev/null); done',
            "sh", root.player ? root.player.dbusName : ""]
        onStarted: { root.known = false; giveUp.restart() }
        stdout: StdioCollector { onStreamFinished: { root.programs = text.trim().split("\n").map(Number).filter(n => n > 1); root.known = true; root.settle() } }
    }
    function settle() {
        if (!player || !known || !listed) return
        const all = OpenWindows.ready ? OpenWindows.list : borrowed.item.windows
        let found = []
        for (const pid of programs) { found = all.filter(w => w.pid === pid); if (found.length) break }
        // A sandboxed app speaks through a helper: go by its name then.
        if (!found.length) {
            const plain = s => String(s || "").toLowerCase().replace(/\.desktop$/, "")
            const names = [plain(player.desktopEntry), plain(player.identity)].filter(n => n !== "")
            found = all.filter(w => names.includes(plain(w.appId)) || names.includes(plain(w.appId).split(".").pop()))
        }
        // Of several, the one that shows this song.
        const title = player.trackTitle
        const showing = title ? found.filter(w => String(w.title).includes(title)) : []
        finish(showing.length ? showing : found)
    }
    function finish(found) {
        giveUp.stop()
        const p = player
        player = null
        if (!p) return
        if (found.length) { hands.activateLast(found.map(w => w.id)); return }
        if (p.canRaise) { p.raise(); return }
        const entry = p.desktopEntry ? DesktopEntries.heuristicLookup(p.desktopEntry) : null
        if (entry) Launch.app(entry)
    }
}
