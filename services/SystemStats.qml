import QtQuick
import Quickshell
import Quickshell.Io

// Processor, memory, disk use and network speed. Only reads while something is showing it.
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
    property real download: 0     // bytes per second, all real network cards together
    property real upload: 0
    property real peak: 1048576   // fastest speed seen so far (at least 1 MB/s), so the meters have a scale
    property var previous: null
    property var previousNet: null
    property string sensor: ""    // the processor's temperature file, found once

    onActiveChanged: {
        previous = null
        previousNet = null
        download = 0
        upload = 0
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

    // Adds up every card except the loopback and the virtual ones that
    // containers and virtual machines make, so traffic is not counted twice.
    function readNetwork(text) {
        let received = 0, sent = 0
        for (const line of text.split("\n").slice(2)) {
            const colon = line.indexOf(":")
            if (colon < 0) continue
            const name = line.slice(0, colon).trim()
            if (name === "lo" || /^(veth|docker|br-|virbr|podman|cni|flannel)/.test(name)) continue
            const fields = line.slice(colon + 1).trim().split(/\s+/).map(Number)
            received += fields[0] || 0
            sent += fields[8] || 0
        }
        const now = Date.now()
        const before = previousNet
        previousNet = { received: received, sent: sent, time: now }
        // A card that went away makes the totals drop. Skip that reading.
        if (!before || now <= before.time || received < before.received || sent < before.sent) return
        const seconds = (now - before.time) / 1000
        download = (received - before.received) / seconds
        upload = (sent - before.sent) / seconds
        peak = Math.max(peak, download, upload)
    }

    FileView { id: stat; path: "/proc/stat"; printErrors: false; onLoaded: root.readCpu(text()) }
    FileView { id: netdev; path: "/proc/net/dev"; printErrors: false; onLoaded: root.readNetwork(text()) }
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
            netdev.reload()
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
