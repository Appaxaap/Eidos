import QtQuick
import Quickshell
import Quickshell.Io

// The app in front. KWin does not tell shells this, so a small KWin script
// (scripts/active-app.js) calls out over DBus and dbus-monitor listens.
Scope {
    id: root
    property bool wanted: false
    property string app: ""
    // Its icon, or "" when there is none to show.
    readonly property string icon: {
        if (!app || !DesktopEntries.applications.values.length) return ""
        const entry = DesktopEntries.heuristicLookup(app)
        const name = entry && entry.icon ? entry.icon : app
        return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, true)
    }
    onWantedChanged: if (!wanted) app = ""

    Process {
        id: listener
        property bool named: false      // the next line is the app's name
        running: root.wanted
        // setpriv ends it together with Eidos, even if it is killed.
        command: ["setpriv", "--pdeathsig", "TERM", "dbus-monitor", "--session", "type='method_call',interface='io.github.eidos.ActiveApp'"]
        onStarted: load.restart()
        stdout: SplitParser {
            onRead: line => {
                const text = listener.named ? line.match(/^\s+string "(.*)"$/) : null
                if (text) root.app = text[1]
                listener.named = line.endsWith("member=Active")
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
