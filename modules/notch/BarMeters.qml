pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../ui"
import "../../ui/components"
import "../../services"

// CPU, memory, free disk space and network speed as one line on the bar. Clicking opens KDE's
// System Monitor.
Rectangle {
    id: root
    required property var stats
    property var shown: ({ cpu: true, ram: true, disk: true, net: true })
    Theme { id: theme; host: root }
    implicitWidth: row.implicitWidth + theme.spacing.md * 2
    implicitHeight: 24
    radius: height / 2
    color: mouse.containsMouse ? theme.colors.notchHover : "transparent"

    readonly property real memory: stats.memoryTotal ? stats.memoryUsed / stats.memoryTotal : 0
    function speed(bytes) {
        return bytes >= 1048576 ? (bytes / 1048576).toFixed(1) + " MB/s"
            : bytes >= 1024 ? Math.round(bytes / 1024) + " KB/s" : "0 KB/s"
    }
    readonly property var meters: [
        { key: "cpu", label: "CPU", warn: stats.temperature >= 90,
          text: Math.round(stats.cpu * 100) + "%" + (stats.temperature ? "  " + stats.temperature + "°" : "") },
        { key: "ram", label: "RAM", warn: memory >= 0.9, text: Math.round(memory * 100) + "%" },
        { key: "disk", label: "Disk", warn: stats.diskTotal > 0 && stats.diskFree / stats.diskTotal <= 0.1,
          text: (stats.diskFree / 1073741824).toFixed(stats.diskFree < 10737418240 ? 1 : 0) + " GB free" },
        { key: "net", label: "Net", warn: false, text: "↓ " + speed(stats.download) + "  ↑ " + speed(stats.upload) }
    ].filter(entry => shown[entry.key] !== false)

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Launch.run(["plasma-systemmonitor"])
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: theme.spacing.lg
        Repeater {
            model: root.meters.length
            Row {
                id: meter
                required property int index
                readonly property var entry: root.meters[index]
                spacing: 5
                StyledText { text: meter.entry.label; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
                StyledText {
                    text: meter.entry.text
                    color: meter.entry.warn ? "#ff6b6b" : theme.colors.primaryText
                    font.pixelSize: theme.typography.caption
                    font.weight: Font.DemiBold
                }
            }
        }
    }
}
