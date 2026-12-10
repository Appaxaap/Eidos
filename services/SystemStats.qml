import QtQuick
import Quickshell
import Quickshell.Io

// Processor, memory and disk use. Only reads while something is showing it.
// Processor, memory and temperature come straight from the files Linux keeps
// them in, so the regular reading starts no programs. Free disk space has no
// such file and changes slowly, so `df` runs only every half minute.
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
    property string sensor: ""    // the processor's temperature file, found once

    onActiveChanged: {
        previous = null
        if (active) disk.running = true
    }

    function readCpu(text) {
        const times = text.slice(0, text.indexOf("\n")).split(/\s+/).slice(1, 9).map(Number)
        const total = times.reduce((a, b) => a + b, 0)
        const idle = times[3] + times[4]
        if (previous && total > previous.total) cpu = 1 - (idle - previous.idle) / (total - previous.total)
        previous = { total: total, idle: idle }
    }
    function readMemory(text) {
        const value = name => Number((text.match(new RegExp("^" + name + ":\\s+(\\d+)", "m")) || [])[1] || 0) * 1024
        memoryTotal = value("MemTotal")
        memoryUsed = memoryTotal - value("MemAvailable")
    }

    FileView { id: stat; path: "/proc/stat"; printErrors: false; onLoaded: root.readCpu(text()) }
    FileView { id: meminfo; path: "/proc/meminfo"; printErrors: false; onLoaded: root.readMemory(text()) }
    FileView {
        id: heat
        path: root.sensor
        printErrors: false
        onLoaded: root.temperature = Math.round(Number(text()) / 1000) || 0
    }

    // Intel and AMD processors name their sensor coretemp and k10temp.
    Process {
        running: true
        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do case $(cat $h/name) in coretemp|k10temp) echo $h/temp1_input; exit;; esac; done"]
        stdout: StdioCollector { onStreamFinished: root.sensor = text.trim() }
    }
    Process {
        id: disk
        command: ["df", "-B1", "--output=size,avail", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const numbers = text.trim().split("\n").pop().trim().split(/\s+/)
                root.diskTotal = Number(numbers[0] || 0)
                root.diskFree = Number(numbers[1] || 0)
            }
        }
    }

    Timer {
        // The processor figure needs two readings, so the second comes quickly.
        interval: root.cpu > 0 ? 2000 : 500
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            stat.reload()
            meminfo.reload()
            if (root.sensor) heat.reload()
        }
    }
    Timer {
        interval: 30000
        running: root.active
        repeat: true
        onTriggered: disk.running = true
    }
}
