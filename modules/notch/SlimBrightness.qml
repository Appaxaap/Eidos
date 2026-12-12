import QtQuick
import Quickshell.Io

// The hardware brightness of one external monitor, set over DDC with ddcutil.
// DDC is slow, so a value is sent when asked for, one at a time.
Item {
    id: root
    // The monitor's I2C bus, or -1 when it cannot be set this way.
    property int bus: -1
    property real value: 0
    property int maximum: 0
    readonly property bool available: bus >= 0 && maximum > 0
    property real pending: -1

    onBusChanged: { maximum = 0; if (bus >= 0) getter.running = true }

    function refresh() { if (bus >= 0 && !getter.running) getter.running = true }
    Component.onCompleted: refresh()

    function send(next) {
        value = next
        pending = next
        flush()
    }
    function flush() {
        if (setter.running || pending < 0 || maximum <= 0) return
        setter.command = ["ddcutil", "--bus", String(bus), "setvcp", "10", String(Math.round(pending * maximum))]
        pending = -1
        setter.running = true
    }

    Process {
        id: getter
        command: ["ddcutil", "--bus", String(root.bus), "getvcp", "10", "-t"]
        stdout: StdioCollector {
            onStreamFinished: {
                // "VCP 10 C 70 100": the current value, then the highest.
                const f = text.trim().split(/\s+/)
                if (f.length < 5 || f[0] !== "VCP" || !(Number(f[4]) > 0)) return
                root.value = Number(f[3]) / Number(f[4])
                root.maximum = Number(f[4])
            }
        }
    }
    Process { id: setter; onExited: root.flush() }
}
