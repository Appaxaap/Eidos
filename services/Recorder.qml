import QtQuick
import Quickshell
import Quickshell.Io

// Screen recording with GPU Screen Recorder. The graphics chip encodes the video,
// so a recording costs a few percent of one core, not half of one as Spectacle's does.
Item {
    id: root
    readonly property bool recording: proc.running
    property bool available: false
    property int elapsed: 0
    property double began: 0
    property bool stopping: false
    property bool sound: true
    property bool mic: false
    // One track with the chosen sources mixed together.
    readonly property string audio: [sound ? "default_output" : "", mic ? "default_input" : ""].filter(a => a !== "").join("|")
    property string file: ""
    readonly property string folder: (Quickshell.env("XDG_VIDEOS_DIR") || Quickshell.env("HOME") + "/Videos") + "/Screencasts"
    readonly property string clock: Math.floor(elapsed / 60) + ":" + String(elapsed % 60).padStart(2, "0")

    Process {
        // Arch puts it in /usr/sbin, which the shell's PATH may not include.
        command: ["sh", "-c", "PATH=$PATH:/usr/sbin command -v gpu-screen-recorder"]
        running: true
        onExited: code => root.available = code === 0
    }

    // `screenName` is the monitor; `area` is a rectangle in pixels on the whole desktop, or null for all of it.
    function start(screenName, area) {
        if (recording || !available) return
        const name = "Screencast_" + Qt.formatDateTime(new Date(), "yyyyMMdd_HHmmss") + ".mp4"
        file = folder + "/" + name
        const target = area
            ? ["-w", "region", "-region", Math.round(area.width) + "x" + Math.round(area.height) + "+" + Math.round(area.x) + "+" + Math.round(area.y)]
            : ["-w", screenName]
        stopping = false
        elapsed = 0
        began = Date.now()
        proc.command = ["sh", "-c", 'PATH=$PATH:/usr/sbin; mkdir -p "$(dirname "$1")" && shift && exec gpu-screen-recorder "$@"', "sh", file]
            .concat(target, audio ? ["-a", audio] : [],
                ["-f", "60", "-q", "high", "-c", "mp4", "-o", file])
        proc.running = true
    }
    function stop() {
        if (!recording || stopping) return
        stopping = true
        Quickshell.execDetached(["kill", "-INT", String(proc.processId)])
    }

    Process {
        id: proc
        stderr: StdioCollector { id: err }
        onExited: code => {
            const last = err.text.trim().split("\n").filter(l => l !== "").pop() || ""
            if (root.stopping && root.elapsed >= 1) {
                Quickshell.execDetached(["notify-send", "-a", "Eidos", "-i", "video-x-generic", "Recording saved", root.file.split("/").pop() + "\nin " + root.folder])
            } else {
                Quickshell.execDetached(["notify-send", "-a", "Eidos", "-i", "dialog-error", "Recording failed", last || "The recorder stopped."])
                Quickshell.execDetached(["rm", "-f", root.file])
            }
            root.stopping = false
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.recording
        onTriggered: root.elapsed = Math.floor((Date.now() - root.began) / 1000)
    }
    Component.onDestruction: stop()
}
