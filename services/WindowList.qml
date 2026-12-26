import QtQuick
import Quickshell
import Quickshell.Io

// Every window that is open, as { id, appId, title, active, minimized }.
// KWin does not speak wlr-foreign-toplevel-management, so Quickshell's own
// ToplevelManager is always empty here. A small KWin script
// (scripts/window-list.js) calls out over DBus and dbus-monitor listens.
Scope {
    id: root
    property var windows: []
    property bool ready: false
    property bool watching: true    // off: only for doing things to windows

    function start() {
        Quickshell.execDetached(["sh", "-c",
            'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@" >/dev/null; }; k unloadScript eidos-window-list; k loadScript "$1" eidos-window-list && k start',
            "sh", Quickshell.shellPath("scripts/window-list.js")])
    }

    // Ask KWin to do something to one window. The id goes into a script and any
    // program can send us one, so only KWin's own form is accepted.
    function act(id, action) {
        if (!/^\{[0-9a-f-]+\}$/.test(String(id))) return
        Quickshell.execDetached(["sh", "-c",
            'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@" >/dev/null; }; f="$XDG_RUNTIME_DIR/eidos-window.js"; ' +
            'printf \'const w = workspace.windowList().find(w => String(w.internalId) === "%s"); if (w) %s\\n\' "$1" "$2" > "$f"; ' +
            'k unloadScript eidos-window; k loadScript "$f" eidos-window && k start',
            "sh", id, action])
    }
    function activateWindow(id) {
        act(id, "{ if (!w.onAllDesktops && w.desktops.length) workspace.currentDesktop = w.desktops[0]; w.minimized = false; workspace.activeWindow = w; }")
    }
    // The one of them that was in front last.
    function activateLast(ids) {
        const list = (ids || []).filter(id => /^\{[0-9a-f-]+\}$/.test(String(id)))
        if (list.length === 0) return
        Quickshell.execDetached(["sh", "-c",
            'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@" >/dev/null; }; f="$XDG_RUNTIME_DIR/eidos-window.js"; ' +
            'printf \'const ids = [%s]; const w = workspace.stackingOrder.filter(w => ids.indexOf(String(w.internalId)) >= 0).pop(); ' +
            'if (w) { if (!w.onAllDesktops && w.desktops.length) workspace.currentDesktop = w.desktops[0]; w.minimized = false; workspace.activeWindow = w; }\\n\' "$1" > "$f"; ' +
            'k unloadScript eidos-window; k loadScript "$f" eidos-window && k start',
            "sh", list.map(id => '"' + id + '"').join(",")])
    }
    function closeWindow(id) { act(id, "w.closeWindow();") }
    function minimizeWindow(id) { act(id, "w.minimized = true;") }

    // Do the same thing to a whole set of windows in one script run. Peek at
    // Desktop needs this: one act() per window would unload and reload the
    // KWin script once for every window on screen.
    function actMany(ids, action) {
        const list = (ids || []).filter(id => /^\{[0-9a-f-]+\}$/.test(String(id)))
        if (list.length === 0) return
        Quickshell.execDetached(["sh", "-c",
            'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@" >/dev/null; }; f="$XDG_RUNTIME_DIR/eidos-window.js"; ' +
            'printf \'const ids = [%s]; for (const w of workspace.windowList()) { if (ids.indexOf(String(w.internalId)) >= 0) %s }\\n\' "$1" "$2" > "$f"; ' +
            'k unloadScript eidos-window; k loadScript "$f" eidos-window && k start',
            "sh", list.map(id => '"' + id + '"').join(","), action])
    }
    function closeWindows(ids) { actMany(ids, "w.closeWindow();") }
    function minimizeWindows(ids) { actMany(ids, "w.minimized = true;") }
    function restoreWindows(ids) { actMany(ids, "w.minimized = false;") }

    Process {
        id: listener
        property int expected: 0
        property bool resting: false
        property double startedAt: 0
        running: root.watching && !resting
        onExited: {
            relisten.interval = Date.now() - startedAt > 60000 ? 2000 : Math.min(relisten.interval * 2, 300000)
            resting = true
            relisten.start()
        }
        // setpriv ends it together with Eidos, even if it is killed.
        command: ["setpriv", "--pdeathsig", "TERM", "dbus-monitor", "--session",
                  "type='method_call',interface='io.github.eidos.WindowList'"]
        onStarted: { startedAt = Date.now(); load.restart() }
        stdout: SplitParser {
            onRead: line => {
                if (line.endsWith("member=Windows")) { listener.expected = 1; return }
                const text = listener.expected ? line.match(/^\s+string "(.*)"$/) : null
                if (!text) return
                listener.expected = 0
                try {
                    root.windows = JSON.parse(text[1])
                    root.ready = true
                } catch (e) { root.windows = [] }
            }
        }
    }
    Timer { id: relisten; interval: 2000; onTriggered: listener.resting = false }
    Timer { id: load; interval: 400; onTriggered: root.start() }
}
