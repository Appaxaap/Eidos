import QtQuick
import Quickshell
import Quickshell.Io

// KDE virtual desktops, read and switched over DBus.
Scope {
    id: root
    property var desktops: []
    property string current: ""
    readonly property var target: ["org.kde.KWin", "/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager"]

    function activate(id) {
        Quickshell.execDetached(["busctl", "--user", "set-property"].concat(target, ["current", "s", id]))
    }
    // Moves by `delta` desktops, stopping at the first and last.
    function step(delta) {
        const index = desktops.findIndex(d => d.id === current) + delta
        if (index >= 0 && index < desktops.length) activate(desktops[index].id)
    }

    Process {
        id: list
        command: ["busctl", "--user", "--json=short", "get-property"].concat(root.target, ["desktops"])
        running: true
        stdout: StdioCollector {
            onStreamFinished: if (text) root.desktops = JSON.parse(text).data.map(d => ({ id: d[1], name: d[2] }))
        }
    }
    Process {
        command: ["busctl", "--user", "--json=short", "get-property"].concat(root.target, ["current"])
        running: true
        stdout: StdioCollector { onStreamFinished: if (text) root.current = JSON.parse(text).data }
    }
    Process {
        // setpriv ends it together with Eidos, even if it is killed.
        command: ["setpriv", "--pdeathsig", "TERM", "stdbuf", "-oL", "gdbus", "monitor", "--session", "--dest", root.target[0], "--object-path", root.target[1]]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const switched = line.match(/\.currentChanged \('([^']+)',\)/)
                if (switched) root.current = switched[1]
                else if (/\.(desktopCreated|desktopRemoved|desktopDataChanged) /.test(line)) list.running = true
            }
        }
    }
}
