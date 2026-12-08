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
    readonly property var entry: app && DesktopEntries.applications.values.length ? DesktopEntries.heuristicLookup(app) : null
    // The app and window a menu was opened for, kept while it is open. Only copies:
    // KDE refreshing its app list destroys the originals, and using one then crashes.
    property var target: ({ name: "", window: "", directory: "", command: [], actions: [] })
    function hold() {
        const found = entry
        target = {
            name: found ? found.name : app,
            window: window,
            directory: found ? found.workingDirectory : "",
            command: found ? Array.from(found.command) : [],
            actions: found ? Array.from(found.actions).map(a => ({ name: a.name, command: Array.from(a.command) })) : []
        }
    }
    function close(id) {
        // It goes into a script, and any program can send us an id: only KWin's own form.
        if (!/^\{[0-9a-f-]+\}$/.test(id)) return
        Quickshell.execDetached(["sh", "-c",
            'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@" >/dev/null; }; f="$XDG_RUNTIME_DIR/eidos-close-window.js"; ' +
            'printf \'const w = workspace.windowList().find(w => String(w.internalId) === "%s"); if (w) w.closeWindow();\\n\' "$1" > "$f"; ' +
            'k unloadScript eidos-close-window; k loadScript "$f" eidos-close-window && k start',
            "sh", id])
    }
    // Its icon, or "" when there is none to show.
    readonly property string icon: {
        if (!app || !DesktopEntries.applications.values.length) return ""
        const name = entry && entry.icon ? entry.icon : app
        return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, true)
    }
    onWantedChanged: if (!wanted) { app = ""; window = "" }

    Process {
        id: listener
        property int expected: 0        // strings still to read: the app, then its window
        running: root.wanted
        // setpriv ends it together with Eidos, even if it is killed.
        command: ["setpriv", "--pdeathsig", "TERM", "dbus-monitor", "--session", "type='method_call',interface='io.github.eidos.ActiveApp'"]
        onStarted: load.restart()
        stdout: SplitParser {
            onRead: line => {
                if (line.endsWith("member=Active")) { listener.expected = 2; return }
                const text = listener.expected ? line.match(/^\s+string "(.*)"$/) : null
                if (!text) return
                if (listener.expected-- === 2) root.app = text[1]
                else root.window = text[1]
            }
        }
    }
    // Loaded afresh once the listener is ready, so it reports the app already in front.
    Timer {
        id: load
        interval: 400
        onTriggered: Quickshell.execDetached(["sh", "-c",
            'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@" >/dev/null; }; k unloadScript eidos-active-app; k loadScript "$1" eidos-active-app && k start',
            "sh", Quickshell.shellPath("scripts/active-app.js")])
    }
}
