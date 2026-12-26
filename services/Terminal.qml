import QtQuick
import Quickshell
import Quickshell.Io

// The notch console, seen from Eidos: starts the terminal's own process
// (scripts/console.sh, console/shell.qml), and knows its tabs.
Scope {
    id: root
    required property var prefs
    property bool light: false             // the notch is a light colour
    property color background: "black"
    property bool showing: false           // the console panel is open
    readonly property bool running: socket.connected
    property bool installed: true
    property var tabs: []
    property int current: 0
    // The pointer is over the text. A console from before it could tell never does.
    property bool over: false
    property bool tellsOver: false
    readonly property int busy: tabs.filter(t => t.busy).length
    // What was asked to close while busy: a tab's id, -1 for all. Asked twice, it goes.
    property int armed: 0
    property var opening: null             // to be shown once the terminal is up
    signal blurred()
    signal gone()
    signal menuAsked(real x, real y, bool selected)   // a right click on the text, where on the screen

    function send(message) { if (socket.connected) { socket.write(JSON.stringify(message) + "\n"); socket.flush() } }
    function open(place) {
        if (socket.connected) { send(Object.assign({ type: "open", wait: 230 }, place)); return }
        opening = place
        start()
    }
    function hide(now) { opening = null; send({ type: "hide", now: now }) }
    function closeTab(id) {
        const tab = tabs.find(t => t.id === id)
        if (tab && tab.busy && armed !== id) { arm(id); return }
        armed = 0
        send({ type: "closeTab", id: id })
    }
    // The ones that are busy stay, and ask first like any other.
    function closeOthers(id) {
        const others = tabs.filter(t => t.id !== id)
        for (const t of others) if (!t.busy) send({ type: "closeTab", id: t.id })
        send({ type: "pick", id: id })
        const busy = others.find(t => t.busy)
        if (busy) arm(busy.id)
    }
    function quit() {
        if (busy > 0 && armed !== -1) { arm(-1); return }
        armed = 0
        send({ type: "quit" })
    }
    function arm(id) { armed = id; disarm.restart() }
    Timer { id: disarm; interval: 2500; onTriggered: root.armed = 0 }

    // --- starting and finding it ---
    function start() {
        const c = root.background
        launcher.command = [Quickshell.shellPath("scripts/console.sh"), root.light ? "light" : "dark",
            [c.r, c.g, c.b].map(v => Math.round(v * 255)).join(",")]
        launcher.running = true
        connector.tries = 0
        connector.restart()
    }
    Process {
        id: launcher
        onExited: code => {
            if (code !== 3) return
            root.installed = false
            connector.stop()
            root.opening = null
            root.gone()
            Quickshell.execDetached(["notify-send", "-a", "Eidos", "-i", "utilities-terminal", "The console needs one more package", "Install qmltermwidget, then try again"])
        }
    }
    Timer {
        id: connector
        property int tries: 0
        interval: 100
        repeat: true
        onTriggered: {
            if (socket.connected) { stop(); return }
            if (++tries > 80) {
                stop()
                if (root.opening) { root.opening = null; root.gone() }
                return
            }
            if (tries % 15 === 0 && root.opening) launcher.running = true
            if (tries > 2) { socket.connected = false; socket.connected = true }
        }
    }
    Socket {
        id: socket
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/eidos-console.sock"
        onConnectedChanged: {
            if (connected) {
                root.installed = true
                root.sendPrefs()
                if (root.opening) { const place = root.opening; root.opening = null; root.send(Object.assign({ type: "open", wait: 120 }, place)) }
            } else {
                root.tabs = []
                root.over = root.tellsOver = false
                root.armed = 0
                root.since = ({})
                if (!root.opening) root.gone()
            }
        }
        parser: SplitParser {
            onRead: line => {
                const m = JSON.parse(line)
                if (m.over !== undefined) { root.tellsOver = true; root.over = m.over }
                if (m.type === "blur") root.blurred()
                else if (m.type === "menu") root.menuAsked(m.x, m.y, m.selected)
                else if (m.type === "tabs") { root.watch(m.tabs); root.tabs = m.tabs; root.current = m.current }
            }
        }
    }
    // One left running from before Eidos restarted.
    Process {
        running: true
        command: ["systemctl", "--user", "is-active", "--quiet", "eidos-console"]
        onExited: code => { if (code === 0) { connector.tries = 0; connector.restart() } }
    }
    Process {
        id: look
        running: true
        command: ["test", "-e", "/usr/lib/qt6/qml/QMLTermWidget/qmldir"]
        onExited: code => root.installed = code === 0
    }
    function lookAgain() { look.running = true }

    // --- a long command finished while the console was away ---
    property var since: ({})
    function watch(list) {
        const now = Date.now(), next = {}
        for (const t of list) {
            const was = since[t.id]
            if (t.busy) next[t.id] = was ?? { at: now, title: t.title }
            if (t.busy) next[t.id].title = t.title
            else if (was && now - was.at > 30000 && !showing && prefs.values.consoleNotify)
                Quickshell.execDetached(["notify-send", "-a", "Console", "-i", "utilities-terminal", "Finished in the console", was.title])
        }
        since = next
    }

    readonly property var style: ({ type: "prefs", font: prefs.values.consoleFont, size: prefs.values.consoleTextSize, blink: prefs.values.consoleBlink,
        copySelect: prefs.values.consoleCopySelect, pasteMiddle: prefs.values.consolePasteMiddle, warnPaste: prefs.values.consoleWarnPaste, welcome: prefs.values.consoleWelcome })
    onStyleChanged: sendPrefs()
    function sendPrefs() { send(style) }
}
