import QtQuick
import Quickshell
import Quickshell.Io

// Processor, memory and disk use. Only reads while something is showing it.
Scope {
    id: root
    property bool active: false
    property real cpu: 0          // 0..1
    property int temperature: 0   // °C, 0 if the machine has no sensor we know
    property real memoryUsed: 0   // bytes
    property real memoryTotal: 0
    property real diskFree: 0
    property real diskTotal: 0
    property var previous: null

    onActiveChanged: previous = null

    function read(text) {
        const lines = text.split("\n")
        const value = name => Number((lines.find(l => l.startsWith(name + " ")) || "").split(/\s+/)[1] || 0)

        const times = lines[0].split(/\s+/).slice(1, 9).map(Number)
        const total = times.reduce((a, b) => a + b, 0)
        const idle = times[3] + times[4]
        if (previous && total > previous.total) cpu = 1 - (idle - previous.idle) / (total - previous.total)
        previous = { total: total, idle: idle }

        memoryTotal = value("MemTotal:") * 1024
        memoryUsed = memoryTotal - value("MemAvailable:") * 1024
        temperature = Math.round(value("temperature") / 1000)
        const disk = (lines.find(l => l.startsWith("disk ")) || "").split(/\s+/)
        diskTotal = Number(disk[1] || 0)
        diskFree = Number(disk[2] || 0)
    }

    Process {
        id: sample
        command: ["sh", "-c", "head -n1 /proc/stat; cat /proc/meminfo; " +
            "for h in /sys/class/hwmon/hwmon*; do case $(cat $h/name) in coretemp|k10temp) echo temperature $(cat $h/temp1_input);; esac; done; " +
            "echo disk $(df -B1 --output=size,avail / | tail -n1)"]
        stdout: StdioCollector { onStreamFinished: root.read(text) }
    }
    Timer {
        // The processor figure needs two readings, so the second comes quickly.
        interval: root.cpu > 0 ? 2000 : 500
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: sample.running = true
    }
}
