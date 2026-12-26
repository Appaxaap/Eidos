pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../ui"
import "../../ui/components"
import "../../services"

// Three small meters (four with the network speed), side by side or stacked. Clicking opens KDE's System Monitor.
Rectangle {
    id: root
    required property var stats
    property var shown: ({ cpu: true, ram: true, disk: true, net: true })
    readonly property int count: meters.length
    property bool vertical: false
    property bool compact: false   // short rows, for a half-width block
    signal opened()
    Theme { id: theme; host: root }
    implicitHeight: 58
    radius: compact ? theme.radius.lg : theme.radius.sm
    color: compact ? (mouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised)
        : mouse.containsMouse ? theme.colors.notchRaised : theme.colors.card

    function size(bytes) {
        const gb = bytes / 1073741824
        return gb >= 10 ? Math.round(gb) + " GB" : gb >= 1 ? gb.toFixed(1) + " GB" : Math.round(gb * 1024) + " MB"
    }
    // Short, so it fits the narrow meters: 1.2M, 80K.
    function speed(bytes) {
        return bytes >= 1048576 ? (bytes / 1048576).toFixed(1) + "M" : bytes >= 1024 ? Math.round(bytes / 1024) + "K" : "0"
    }
    readonly property var meters: [
        { key: "cpu", label: "CPU", level: stats.cpu, warn: stats.temperature >= 90,
          detail: stats.temperature ? stats.degrees(stats.temperature) : "",
          text: Math.round(stats.cpu * 100) + "%" + (stats.temperature ? "  " + stats.degrees(stats.temperature) : "") },
        { key: "gpu", label: "GPU", level: Math.max(0, stats.gpu), warn: stats.gpuTemperature >= 85, missing: stats.gpu < 0,
          detail: stats.gpuTemperature >= 0 ? stats.degrees(stats.gpuTemperature) : "",
          text: Math.round(stats.gpu * 100) + "%" + (stats.gpuTemperature >= 0 ? "  " + stats.degrees(stats.gpuTemperature) : "") },
        { key: "ram", label: "RAM", level: stats.memoryTotal ? stats.memoryUsed / stats.memoryTotal : 0, warn: stats.memoryTotal > 0 && stats.memoryUsed / stats.memoryTotal >= 0.9,
          detail: size(stats.memoryUsed),
          text: (stats.memoryUsed / 1073741824).toFixed(1) + " / " + size(stats.memoryTotal) },
        { key: "disk", label: "Disk", level: stats.diskTotal ? 1 - stats.diskFree / stats.diskTotal : 0, warn: stats.diskTotal > 0 && stats.diskFree / stats.diskTotal <= 0.1,
          detail: size(stats.diskFree),
          text: size(stats.diskFree) + " free" },
        { key: "net", label: "Net", level: Math.min(1, Math.max(stats.download, stats.upload) / stats.peak), warn: false,
          detail: "↑" + speed(stats.upload), down: "↓" + speed(stats.download),
          text: "↓" + speed(stats.download) + " ↑" + speed(stats.upload) }
    ].filter(entry => shown[entry.key] !== false && !entry.missing)

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { root.opened(); MenuBus.panelAsked("usage") }
    }
    Row {
        id: row
        anchors.fill: parent
        visible: !root.vertical && !root.compact
        anchors.margins: theme.spacing.md
        spacing: theme.spacing.lg
        Repeater {
            model: root.count
            Column {
                id: meter
                required property int index
                readonly property var entry: root.meters[index]
                width: (row.width - row.spacing * (root.count - 1)) / root.count
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Item {
                    width: parent.width
                    height: name.height
                    StyledText { id: name; text: meter.entry.label; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
                    StyledText {
                        anchors.right: parent.right
                        text: meter.entry.text
                        color: meter.entry.warn ? "#ff6b6b" : theme.colors.primaryText
                        font.pixelSize: theme.typography.caption
                        font.weight: Font.DemiBold
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 4
                    radius: 2
                    color: theme.colors.notchHover
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, meter.entry.level))
                        height: parent.height
                        radius: 2
                        color: meter.entry.warn ? "#ff6b6b" : theme.colors.accent
                        Behavior on width { NumberAnimation { duration: theme.animation.normal } }
                    }
                }
            }
        }
    }

    Column {
        visible: root.compact
        anchors.left: parent.left; anchors.right: parent.right
        anchors.margins: theme.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        spacing: root.count > 3 ? 6 : 8
        Repeater {
            model: root.compact ? root.count : 0
            Item {
                id: line
                required property int index
                readonly property var entry: root.meters[index]
                width: parent.width
                height: 15
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: line.entry.label; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                Rectangle {
                    visible: line.entry.key !== "net"
                    x: 34
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - x - 46
                    height: 6
                    radius: 3
                    color: theme.colors.notchHover
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, line.entry.level))
                        height: parent.height
                        radius: 3
                        color: line.entry.warn ? "#ff6b6b" : theme.colors.accent
                        Behavior on width { NumberAnimation { duration: theme.animation.normal } }
                    }
                }
                StyledText {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    // Disk reads as space left; the others as how busy they are.
                    text: line.entry.key === "net" ? line.entry.text : line.entry.key === "disk" ? line.entry.detail : Math.round(line.entry.level * 100) + "%"
                    color: line.entry.warn ? "#ff6b6b" : theme.colors.primaryText
                    font.pixelSize: theme.typography.label
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    Column {
        id: stack
        visible: root.vertical
        anchors.fill: parent
        anchors.margins: theme.spacing.sm
        Repeater {
            model: root.vertical ? root.count : 0
            Item {
                id: block
                required property int index
                readonly property var entry: root.meters[index]
                width: stack.width
                height: stack.height / root.count
                Column {
                    anchors.centerIn: parent
                    spacing: 4
                    // An upright bar that fills from the bottom.
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 6
                        height: root.count > 3 ? 30 : 48
                        radius: 3
                        color: theme.colors.notchHover
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: parent.height * Math.max(0, Math.min(1, block.entry.level))
                            radius: 3
                            color: block.entry.warn ? "#ff6b6b" : theme.colors.accent
                            Behavior on height { NumberAnimation { duration: theme.animation.normal } }
                        }
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: block.entry.label
                        color: theme.colors.secondaryText
                        font.pixelSize: theme.typography.caption
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        // Disk reads as space left; the others as how busy they are.
                        text: block.entry.key === "net" ? block.entry.down : block.entry.key === "disk" ? block.entry.detail : Math.round(block.entry.level * 100) + "%"
                        color: block.entry.warn ? "#ff6b6b" : theme.colors.primaryText
                        font.pixelSize: theme.typography.caption
                        font.weight: Font.DemiBold
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: block.entry.key === "disk" ? "free" : block.entry.detail
                        color: theme.colors.secondaryText
                        font.pixelSize: 9
                    }
                }
            }
        }
    }
}
