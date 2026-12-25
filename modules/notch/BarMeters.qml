pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../ui"
import "../../ui/components"
import "../../services"

// The PC's readings as one line on the bar, each group with a name and the
// details chosen in Settings > PC usage. Clicking opens them in full, right
// clicking the running apps.
Rectangle {
    id: root
    required property var stats
    required property var prefs
    signal opened(string page)
    property bool network: false    // the network speed, which sits apart; otherwise all the rest
    property real room: Infinity    // groups past this width are left out
    property real zoom: 1
    readonly property bool empty: meters.length === 0
    Theme { id: theme; host: root; zoom: root.zoom }
    readonly property int pad: theme.spacing.md   // around the text, for the highlight
    implicitWidth: row.implicitWidth + pad * 2
    implicitHeight: theme.z(24)
    radius: height / 2
    color: mouse.containsMouse ? theme.colors.notchHover : "transparent"

    function speed(bytes) {
        return bytes >= 1048576 ? (bytes / 1048576).toFixed(1) + " MB/s"
            : bytes >= 1024 ? Math.round(bytes / 1024) + " KB/s" : "0 KB/s"
    }
    function size(bytes) {
        const gb = bytes / 1073741824
        return gb >= 1024 ? (gb / 1024).toFixed(1) + " TB" : gb.toFixed(gb < 10 ? 1 : 0) + " GB"
    }
    function percent(part) { return Math.round(part * 100) + "%" }
    function since(seconds) {
        const d = Math.floor(seconds / 86400), h = Math.floor(seconds / 3600) % 24, m = Math.floor(seconds / 60) % 60
        return d ? d + "d " + h + "h" : h ? h + "h " + m + "m" : m + "m"
    }
    // Each detail: its text, maybe an arrow ("up", "down") or a small word before it.
    readonly property var meters: {
        const v = prefs.values, s = stats, list = []
        function group(on, label, icon, parts) {
            const said = parts.filter(p => p[0])
            if (on && said.length) list.push({ label: label, icon: icon, parts: said.map(p => ({ text: p[1], warn: v.monitorWarn && !!p[2], arrow: p[3] || "", tag: p[4] || "" })) })
        }
        if (network) {
            group(v.monitorNetwork, "Net", "swap_vert", [[v.monitorNetDown, speed(s.download), false, "down"], [v.monitorNetUp, speed(s.upload), false, "up"]])
            return list
        }
        const memory = s.memoryTotal ? s.memoryUsed / s.memoryTotal : 0
        const full = s.diskTotal ? 1 - s.diskFree / s.diskTotal : 0
        group(v.monitorCpu, "CPU", "memory", [
            [v.monitorCpuUse, percent(s.cpu)],
            [v.monitorCpuTemp && s.temperature > 0, s.degrees(s.temperature), s.temperature >= 90],
            [v.monitorCpuSpeed && s.cpuSpeed > 0, s.cpuSpeed.toFixed(1) + " GHz"]])
        group(v.monitorGpu, "GPU", "graphics", [
            [v.monitorGpuUse && s.gpu >= 0, percent(s.gpu)],
            [v.monitorGpuTemp && s.gpuTemperature >= 0, s.degrees(s.gpuTemperature), s.gpuTemperature >= 85],
            [v.monitorGpuMemory && s.gpuMemoryUsed >= 0, size(s.gpuMemoryUsed), s.gpuMemoryTotal > 0 && s.gpuMemoryUsed / s.gpuMemoryTotal >= 0.95],
            [v.monitorGpuPower && s.gpuPower >= 0, Math.round(s.gpuPower) + " W"],
            [v.monitorGpuFan && s.gpuFan >= 0, s.gpuFan + "%", false, "", "Fan"],
            [v.monitorGpuSpeed && s.gpuSpeed >= 0, s.gpuSpeed.toFixed(1) + " GHz"]])
        group(v.monitorRam, "RAM", "ram", [
            [v.monitorRamUse, percent(memory), memory >= 0.9],
            [v.monitorRamSize, size(s.memoryUsed), memory >= 0.9],
            [v.monitorRamTemp && s.memoryTemperature > 0, s.degrees(s.memoryTemperature), s.memoryTemperature >= 80],
            [v.monitorRamSwap && s.swapTotal > 0, percent(s.swapUsed / s.swapTotal), s.swapUsed / s.swapTotal >= 0.9, "", "Swap"]])
        group(v.monitorDisk, "Disk", "hard_drive", [
            [v.monitorDiskFree, size(s.diskFree) + " free", full >= 0.9],
            [v.monitorDiskUse, percent(full), full >= 0.9],
            [v.monitorDiskTemp && s.diskTemperature > 0, s.degrees(s.diskTemperature), s.diskTemperature >= 80],
            [v.monitorDiskSpeed && s.drive !== "", speed(s.diskRead), false, "", "R"],
            [v.monitorDiskSpeed && s.drive !== "", speed(s.diskWrite), false, "", "W"]])
        group(v.monitorUptime, "Up", "schedule", [[s.uptime > 0, since(s.uptime)]])
        return list
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => root.opened(event.button === Qt.RightButton ? "tasks" : "usage")
    }
    Row {
        id: row
        x: root.pad
        anchors.verticalCenter: parent.verticalCenter
        spacing: theme.spacing.lg
        Repeater {
            // Counted, not listed: the pieces stay and only their text changes.
            model: root.meters.length
            Row {
                id: meter
                required property int index
                readonly property var entry: root.meters[index] ?? ({ label: "", icon: "", parts: [] })
                opacity: x + width <= root.room - root.pad ? 1 : 0
                spacing: theme.z(5)
                // The same size as the clock, so the Font card changes them all alike.
                StyledText {
                    visible: root.prefs.values.monitorLabels === "words"
                    width: Math.ceil(implicitWidth)
                    text: meter.entry.label
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.body
                    font.weight: Font.DemiBold
                }
                Glyph { visible: root.prefs.values.monitorLabels === "icons"; anchors.verticalCenter: parent.verticalCenter; code: meter.entry.icon || "monitoring"; size: theme.z(15); color: theme.colors.secondaryText }
                Row {
                    spacing: theme.z(8)
                    Repeater {
                        model: meter.entry.parts.length
                        Row {
                            id: part
                            required property int index
                            readonly property var entry: meter.entry.parts[index] ?? ({ text: "", warn: false, arrow: "", tag: "" })
                            spacing: theme.z(4)
                            // Drawn, not typed: many fonts have no arrows.
                            Item {
                                visible: part.entry.arrow !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                width: theme.z(10); height: theme.z(14)
                                Glyph { anchors.centerIn: parent; code: "arrow_upward"; size: theme.z(11); rotation: part.entry.arrow === "down" ? 180 : 0 }
                            }
                            StyledText { visible: text !== ""; width: Math.ceil(implicitWidth); text: part.entry.tag; color: theme.colors.secondaryText; font.pixelSize: theme.typography.body; font.weight: Font.DemiBold }
                            StyledText { width: Math.ceil(implicitWidth); text: part.entry.text; color: part.entry.warn ? "#ff6b6b" : theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.DemiBold }
                        }
                    }
                }
            }
        }
    }
}
