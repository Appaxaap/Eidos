import QtQuick
import Quickshell
import Quickshell.Io

// Where the tiling script says the gap between two tiled windows is, so the
// resize pill can sit in it. Reported over DBus, like ActiveApp.
Scope {
    id: root
    property bool wanted: true
    property var splits: []     // [{ screen, dir, x, y, w, h, x0, span, ratio }]

    // Moves the split on `screen` to `ratio` (0.2 to 0.8 of the width).
    function apply(screen, ratio) {
        if (!/^[A-Za-z0-9_.-]+$/.test(screen) || !(ratio > 0 && ratio < 1)) return
        Quickshell.execDetached(["sh", "-c",
            'kwriteconfig6 --file kwinrc --group Script-eidos-tiling --key resize "$1|$2" && qdbus6 org.kde.KWin /KWin reconfigure >/dev/null && qdbus6 org.kde.kglobalaccel /component/kwin org.kde.kglobalaccel.Component.invokeShortcut EidosTilingResize >/dev/null',
            "sh", screen, ratio.toFixed(4)])
    }

    Process {
        id: listener
        running: root.wanted && !resting
        property bool resting: false
        property bool expecting: false
        onExited: {
            if (!root.wanted) return
            resting = true
            relisten.start()
        }
        // setpriv ends it together with Eidos, even if it is killed.
        command: ["setpriv", "--pdeathsig", "TERM", "dbus-monitor", "--session", "type='method_call',interface='io.github.eidos.Tiling'"]
        stdout: SplitParser {
            onRead: line => {
                if (line.endsWith("member=Splits")) { listener.expecting = true; return }
                const text = listener.expecting ? line.match(/^\s+string "(.*)"$/) : null
                if (!text) return
                listener.expecting = false
                // Silence means the script is gone or the windows moved away.
                stale.restart()
                if (text[1] === root.last) return
                root.last = text[1]
                try { root.splits = JSON.parse(text[1]) } catch (e) { root.splits = [] }
            }
        }
    }
    property string last: ""
    Timer { id: stale; interval: 3000; onTriggered: { root.last = ""; root.splits = [] } }
    Timer { id: relisten; interval: 2000; onTriggered: listener.resting = false }
    onWantedChanged: if (!wanted) splits = []
}
