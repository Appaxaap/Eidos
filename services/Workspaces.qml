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
            onStreamFinished: {
                try { root.desktops = JSON.parse(text).data.map(d => ({ id: d[1], name: d[2] })) } catch (e) {}
            }
        }
    }
    Process {
        id: currentDesktop
        command: ["busctl", "--user", "--json=short", "get-property"].concat(root.target, ["current"])
        running: true
        stdout: StdioCollector {
            onStreamFinished: { try { root.current = JSON.parse(text).data } catch (e) {} }
        }
    }
    Process {
        id: monitor
        // setpriv ends it together with Eidos, even if it is killed.
        command: ["setpriv", "--pdeathsig", "TERM", "stdbuf", "-oL", "gdbus", "monitor", "--session", "--dest", root.target[0], "--object-path", root.target[1]]
        // Started again if it stops (KWin restarted, say), waiting longer each
        // time it stops straight away, up to 5 minutes. Read afresh once back.
        property bool resting: false
        property double startedAt: 0
        running: !resting
        onStarted: {
            if (startedAt) { list.running = true; currentDesktop.running = true }
            startedAt = Date.now()
        }
        onExited: {
            restart.interval = Date.now() - startedAt > 60000 ? 2000 : Math.min(restart.interval * 2, 300000)
            resting = true
            restart.start()
        }
        stdout: SplitParser {
            onRead: line => {
                const switched = line.match(/\.currentChanged \('([^']+)',\)/)
                if (switched) root.current = switched[1]
                else if (/\.(desktopCreated|desktopRemoved|desktopDataChanged) /.test(line)) list.running = true
            }
        }
    }
    Timer { id: restart; interval: 2000; onTriggered: monitor.resting = false }
}
