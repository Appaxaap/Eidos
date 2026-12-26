import QtQuick
import Quickshell
import Quickshell.Io

// Processor, graphics card, memory, disk and network. Only reads while something
// is showing it, and the extras only when they are switched on (Settings > PC usage).
// Processor, memory and temperature come straight from the files Linux keeps
// them in, so the regular reading starts no programs. Free disk space has no
// such file and changes slowly, so `df` runs only every half minute.
Scope {
    id: root
    property bool active: false
    property var prefs: null
    property bool detail: false   // the usage panel is open: read everything there is
    onDetailChanged: if (detail) { disk.running = true; read() }
    // The last 60 readings, oldest first.
    property var history: ({ cpu: [], gpu: [], ram: [], down: [], up: [] })
    function remember() {
        const add = (list, value) => value < 0 ? list : list.concat(value).slice(-60)
        const h = history
        history = { cpu: add(h.cpu, cpu), gpu: add(h.gpu, gpu), ram: add(h.ram, memoryTotal ? memoryUsed / memoryTotal : -1), down: add(h.down, download), up: add(h.up, upload) }
    }
    readonly property var wants: prefs ? prefs.values : ({})
    readonly property int every: Math.max(1, Number(wants.monitorEvery) || 2)   // seconds
    // Below: -1 is not known.
    property real cpuSpeed: -1    // GHz, the fastest core
    property real gpu: -1         // 0..1
    property int gpuTemperature: -1
    property real gpuMemoryUsed: -1   // bytes
    property real gpuMemoryTotal: -1
    property real gpuPower: -1    // watts
    property int gpuFan: -1       // percent
    property real gpuSpeed: -1    // GHz
    property real swapUsed: 0
    property real swapTotal: 0
    property int memoryTemperature: -1
    property int diskTemperature: -1
    property real diskRead: 0     // bytes per second, the drive Linux is on
    property real diskWrite: 0
    property int uptime: 0        // seconds
    property string drive: ""     // e.g. nvme0n1
    property var previousDisk: null
    // Every temperature is kept in °C; this is how it is written.
    function degrees(celsius) { return Math.round(wants.monitorFahrenheit ? celsius * 1.8 + 32 : celsius) + "°" }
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
        previousDisk = null
        diskRead = 0
        diskWrite = 0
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
        swapTotal = value("SwapTotal")
        swapUsed = swapTotal - value("SwapFree")
    }
    function readSpeed(text) {
        let most = 0
        for (const line of text.match(/^cpu MHz.*$/mg) || []) most = Math.max(most, Number(line.split(":")[1]))
        cpuSpeed = most > 0 ? most / 1000 : -1
    }
    function readDisk(text) {
        const line = text.split("\n").map(l => l.trim().split(/\s+/)).find(f => f[2] === drive)
        if (!line) return
        const now = Date.now(), before = previousDisk
        previousDisk = { read: Number(line[5]) * 512, written: Number(line[9]) * 512, time: now }
        if (!before || now <= before.time || previousDisk.read < before.read || previousDisk.written < before.written) return
        diskRead = (previousDisk.read - before.read) / (now - before.time) * 1000
        diskWrite = (previousDisk.written - before.written) / (now - before.time) * 1000
    }
    // One line of scripts/gpu-stats.sh.
    function readGpu(line) {
        const n = line.split(",").map(v => v.trim() === "" || isNaN(Number(v)) ? -1 : Number(v))
        if (n.length < 7) return
        gpu = n[0] < 0 ? -1 : n[0] / 100
        gpuTemperature = Math.round(n[1])
        gpuMemoryUsed = n[2] < 0 ? -1 : n[2] * 1048576
        gpuMemoryTotal = n[3] < 0 ? -1 : n[3] * 1048576
        gpuPower = n[4]
        gpuFan = Math.round(n[5])
        gpuSpeed = n[6] < 0 ? -1 : n[6] / 1000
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

    FileView { id: speeds; path: "/proc/cpuinfo"; printErrors: false; onLoaded: root.readSpeed(text()) }
    FileView { id: disks; path: "/proc/diskstats"; printErrors: false; onLoaded: root.readDisk(text()) }
    FileView { id: up; path: "/proc/uptime"; printErrors: false; onLoaded: root.uptime = parseInt(text()) || 0 }
    FileView { id: memoryHeat; path: root.sensors.memory ?? ""; printErrors: false; onLoaded: root.memoryTemperature = Math.round(Number(text()) / 1000) || -1 }
    FileView { id: diskHeat; path: root.sensors.disk ?? ""; printErrors: false; onLoaded: root.diskTemperature = Math.round(Number(text()) / 1000) || -1 }
    // The graphics card has no plain files on NVIDIA; one small program keeps
    // printing its readings for as long as they are shown.
    property bool gpuResting: false
    onEveryChanged: { gpuResting = true; gpuAgain.restart() }
    Timer { id: gpuAgain; interval: 200; onTriggered: root.gpuResting = false }
    Process {
        running: root.active && (root.detail || !!root.wants.monitorGpu) && !root.gpuResting
        command: ["setpriv", "--pdeathsig", "TERM", Quickshell.shellPath("scripts/gpu-stats.sh"), String(root.every)]
        stdout: SplitParser { onRead: line => root.readGpu(line) }
    }
    // Where the memory's and the drive's temperatures are, and which drive that is.
    property var sensors: ({})
    Process {
        running: true
        command: ["sh", "-c", `d=$(lsblk -nslo NAME,TYPE "$(findmnt -no SOURCE / | sed 's/\\[.*//')" | awk '$2=="disk"{print $1; exit}'); echo "drive $d"
            for h in /sys/class/hwmon/hwmon*; do case $(cat $h/name) in spd5118|jc42) echo "memory $h/temp1_input"; break;; esac; done
            for f in /sys/block/$d/device/hwmon*/temp1_input /sys/block/$d/device/hwmon/hwmon*/temp1_input; do [ -r $f ] && { echo "disk $f"; break; }; done`]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}
                for (const line of text.trim().split("\n")) { const at = line.indexOf(" "); if (at > 0) found[line.slice(0, at)] = line.slice(at + 1).trim() }
                root.sensors = found
                root.drive = found.drive || ""
            }
        }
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
        interval: root.cpu > 0 ? root.every * 1000 : 500
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: { root.read(); root.remember() }
    }
    function read() {
        stat.reload()
        meminfo.reload()
        netdev.reload()
        if (root.sensor) heat.reload()
        const w = root.wants, all = root.detail
        if (all || w.monitorCpu && w.monitorCpuSpeed) speeds.reload()
        if ((all || w.monitorRam && w.monitorRamTemp) && root.sensors.memory) memoryHeat.reload()
        if ((all || w.monitorDisk && w.monitorDiskTemp) && root.sensors.disk) diskHeat.reload()
        if ((all || w.monitorDisk && w.monitorDiskSpeed) && root.drive) disks.reload()
        if (all || w.monitorUptime) up.reload()
    }
    Timer {
        interval: 30000
        running: root.active
        repeat: true
        onTriggered: disk.running = true
    }
}
