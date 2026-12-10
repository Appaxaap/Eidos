import QtQuick
import Quickshell
import Quickshell.Io

// The app in front. KWin does not tell shells this, so a small KWin script
// (scripts/active-app.js) calls out over DBus and dbus-monitor listens.
Scope {
    id: root
    property bool wanted: false
    property string app: ""
    property string window: ""
    // Its open windows, as { id, title }.
    property var windows: []
    // Titles change all the time, so they are asked for only when about to be shown.
    function refresh() { if (wanted) start() }
    readonly property var entry: app && DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(app) : null
    // The app and window a menu was opened for, kept while it is open. Only copies:
    // KDE refreshing its app list destroys the originals, and using one then crashes.
    property var target: ({ app: "", name: "", window: "", directory: "", command: [], actions: [] })
    function hold() {
        const found = entry
        target = {
            app: app,
            name: found ? found.name : app,
            window: window,
            directory: found ? found.workingDirectory : "",
            command: found ? Array.from(found.command) : [],
            actions: found ? Array.from(found.actions).map(a => ({ name: a.name, command: Array.from(a.command) })) : []
        }
    }
    function close(id) { act(id, "w.closeWindow();") }
    function activate(id) {
        act(id, "{ if (!w.onAllDesktops && w.desktops.length) workspace.currentDesktop = w.desktops[0]; w.minimized = false; workspace.activeWindow = w; }")
    }
    function act(id, action) {
        // It goes into a script, and any program can send us an id: only KWin's own form.
        if (!/^\{[0-9a-f-]+\}$/.test(id)) return
        Quickshell.execDetached(["sh", "-c",
            'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@" >/dev/null; }; f="$XDG_RUNTIME_DIR/eidos-window.js"; ' +
            'printf \'const w = workspace.windowList().find(w => String(w.internalId) === "%s"); if (w) %s\\n\' "$1" "$2" > "$f"; ' +
            'k unloadScript eidos-window; k loadScript "$f" eidos-window && k start',
            "sh", id, action])
    }
    // Its icon, or "" when there is none to show.
    readonly property string icon: {
        if (!app || !DesktopEntries.applications.values.length) return ""
        const name = entry && entry.icon ? entry.icon : app
        return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, true)
    }
    onWantedChanged: if (!wanted) { app = ""; window = ""; windows = [] }

    Process {
        id: listener
        property int expected: 0        // strings still to read: app, window, list
        // Started again if it stops while wanted, waiting longer each time it stops
        // straight away, up to 5 minutes.
        property bool resting: false
        property double startedAt: 0
        running: root.wanted && !resting
        onExited: {
            if (!root.wanted) return
            relisten.interval = Date.now() - startedAt > 60000 ? 2000 : Math.min(relisten.interval * 2, 300000)
            resting = true
            relisten.start()
        }
        // setpriv ends it together with Eidos, even if it is killed.
        command: ["setpriv", "--pdeathsig", "TERM", "dbus-monitor", "--session", "type='method_call',interface='io.github.eidos.ActiveApp'"]
        onStarted: { startedAt = Date.now(); load.restart() }
        stdout: SplitParser {
            onRead: line => {
                if (line.endsWith("member=Active")) { listener.expected = 3; return }
                const text = listener.expected ? line.match(/^\s+string "(.*)"$/) : null
                if (!text) return
                const part = listener.expected--
                if (part === 3) root.app = text[1]
                else if (part === 2) root.window = text[1]
                else try { root.windows = JSON.parse(text[1]) } catch (e) { root.windows = [] }
            }
        }
    }
    Timer { id: relisten; interval: 2000; onTriggered: listener.resting = false }
    // Loaded afresh once the listener is ready, so it reports the app already in front.
    Timer {
        id: load
        interval: 400
        onTriggered: root.start()
    }
    function start() {
        Quickshell.execDetached(["sh", "-c",
            'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@" >/dev/null; }; k unloadScript eidos-active-app; k loadScript "$1" eidos-active-app && k start',
            "sh", Quickshell.shellPath("scripts/active-app.js")])
    }
}
