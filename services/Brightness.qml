import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    property string device: ""
    property real maximum: 0
    property real value: 0
    property bool initialized: false
    property int kdeMaximum: 0
    property real pending: -1
    readonly property bool available: device.length > 0 && maximum > 0
    signal feedback()

    Process {
        command: ["brightnessctl", "-m", "-c", "backlight"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const fields = text.trim().split("\n")[0].split(",")
                if (fields.length < 5) return
                root.maximum = Number(fields[4])
                root.device = fields[0]
            }
        }
    }

    // On Plasma, set brightness through PowerDevil so KDE stays in sync.
    Process {
        command: ["qdbus6", "org.kde.Solid.PowerManagement",
            "/org/kde/Solid/PowerManagement/Actions/BrightnessControl", "brightnessMax"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.kdeMaximum = Number(text.trim()) || 0 }
    }

    FileView {
        id: file
        path: root.device ? "/sys/class/backlight/" + root.device + "/brightness" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const next = Math.max(0, Math.min(1, Number(text()) / root.maximum))
            if (!isFinite(next)) return
            const changed = root.initialized && Math.abs(next - root.value) > 0.001
            root.value = next
            root.initialized = true
            if (changed) root.feedback()
        }
    }

    Process { id: setter; onExited: root.flush() }

    function setBrightness(next) {
        pending = Math.max(0.01, Math.min(1, next))
        flush()
    }
    function flush() {
        if (setter.running || pending < 0) return
        setter.command = kdeMaximum > 0
            ? ["qdbus6", "org.kde.Solid.PowerManagement",
               "/org/kde/Solid/PowerManagement/Actions/BrightnessControl",
               "setBrightnessSilent", String(Math.round(pending * kdeMaximum))]
            : ["brightnessctl", "-c", "backlight", "set", Math.round(pending * 100) + "%"]
        pending = -1
        setter.running = true
    }
}
