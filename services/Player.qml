import QtQuick
import Quickshell
import Quickshell.Io

// Eidos's own music player, seen from Eidos: starts it (scripts/player.py, a
// service of its own, so music goes on while Eidos reloads) and knows its
// playlist and what is playing.
Scope {
    id: root
    required property var equalizer          // services/Equalizer.qml: the presets are shared, the sound is not
    property bool looking: false             // the panel is open
    readonly property bool running: socket.connected
    property bool installed: true            // mpv is there

    property var tracks: []
    property var saved: []                   // names of the saved playlists
    property string folder: ""               // where music is kept
    property string status: "stopped"        // "playing", "paused" or "stopped"
    property int current: 0                  // a track's id
    property real position: 0
    property real length: 0
    property int kbps: 0
    property var now: ({})                   // title, artist, album, rate, channels
    property string art: ""
    property string error: ""
    property bool undoable: false
    property int volume: 80
    property real balance: 0
    property bool shuffle: false
    property string repeat: "off"
    property var eq: ({ on: false, auto: true, preamp: 0, gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] })
    readonly property bool playing: status === "playing"
    signal raised()
    signal gone()                            // it ended
    signal noted(string text, bool undo)
    signal listSaved(var answer)

    // Sent once it is up, if it is not yet.
    property var waiting: []
    function ask(what, more = {}) {
        const message = Object.assign({ do: what }, more)
        if (socket.connected) { write(message); return }
        waiting = waiting.concat([message])
        start()
    }
    function write(message) { socket.write(JSON.stringify(message) + "\n"); socket.flush() }

    // Ends it. The playlist and the place in the song are kept for next time.
    function quit() { waiting = []; connector.stop(); if (socket.connected) write({ do: "quit" }) }

    function setVolume(to) { volume = Math.round(Math.max(0, Math.min(100, to))); mine.restart(); ask("volume", { to: volume }) }
    function setBalance(to) { balance = Math.max(-1, Math.min(1, to)); mine.restart(); ask("balance", { to: balance }) }
    function setEq(change) {
        const next = Object.assign({}, eq, change)
        // Auto turns everything down by as much as the highest point goes up,
        // so that boosting never crackles.
        next.level = next.preamp + (next.auto ? 20 * Math.log10(equalizer.volumeFor(next.gains)) : 0)
        eq = next
        mine.restart()
        ask("eq", next)
    }
    readonly property string preset: equalizer.presets.find(p => p.gains.every((g, i) => Math.abs(g - eq.gains[i]) < 0.05))?.name ?? ""
    // Just moved here: what comes back a moment later is older than that.
    Timer { id: mine; interval: 400 }

    onLookingChanged: {
        if (looking && !socket.connected) start()
        else if (socket.connected) write({ do: "looking", on: looking })
    }

    // ---- starting and finding it ----
    function start() {
        checker.running = true
        starter.running = true
        connector.tries = 0
        connector.restart()
    }
    Process {
        id: starter
        command: ["systemd-run", "--user", "--collect", "--quiet", "--unit=eidos-player", "--description=Eidos music player",
            "-p", "TimeoutStopSec=5", "python3", Quickshell.shellPath("scripts/player.py")]
    }
    Process {
        id: checker
        running: true
        command: ["sh", "-c", "command -v mpv"]
        onExited: code => root.installed = code === 0
    }
    // One left playing from before Eidos restarted.
    Process {
        running: true
        command: ["systemctl", "--user", "is-active", "--quiet", "eidos-player"]
        onExited: code => { if (code === 0 && !socket.connected) { connector.tries = 0; connector.restart() } }
    }
    Timer {
        id: connector
        property int tries: 0
        interval: 100
        repeat: true
        onTriggered: {
            if (socket.connected) { stop(); return }
            if (++tries > 60) { stop(); root.waiting = []; root.error = "The player could not start"; return }
            // The last one may still have been on its way out.
            if (tries % 20 === 0 && (root.looking || root.waiting.length)) starter.running = true
            if (tries > 1) { socket.connected = false; socket.connected = true }
        }
    }
    Socket {
        id: socket
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/eidos-player.sock"
        onConnectedChanged: {
            if (connected) {
                connector.stop()
                root.write({ do: "looking", on: root.looking })
                for (const m of root.waiting) root.write(m)
                root.waiting = []
            } else {
                root.status = "stopped"
                if (!connector.running) root.gone()
            }
        }
        parser: SplitParser { onRead: line => root.heard(JSON.parse(line)) }
    }
    function heard(m) {
        switch (m.type) {
        case "at": position = m.position; if (m.kbps) kbps = m.kbps; return
        case "state":
            status = m.status; current = m.current; position = m.position; length = m.length; kbps = m.kbps
            now = { title: m.title, artist: m.artist, album: m.album, rate: m.rate, channels: m.channels }
            art = m.art; error = m.error; undoable = m.undo; shuffle = m.shuffle; repeat = m.repeat
            if (!mine.running) { volume = m.volume; balance = m.balance; eq = m.eq }
            return
        case "list": tracks = m.tracks; return
        case "facts": {
            const news = {}
            for (const t of m.tracks) news[t.id] = t
            tracks = tracks.map(t => news[t.id] ?? t)
            return
        }
        case "lists": saved = m.names; folder = m.folder; return
        case "note": noted(m.text, !!m.undo); return
        case "saved": listSaved(m); return
        case "raise": raised(); return
        }
    }

    function clock(seconds) {
        const s = Math.max(0, Math.floor(seconds)), two = n => String(n).padStart(2, "0")
        return s >= 3600 ? Math.floor(s / 3600) + ":" + two(Math.floor(s / 60) % 60) + ":" + two(s % 60) : Math.floor(s / 60) + ":" + two(s % 60)
    }
}
