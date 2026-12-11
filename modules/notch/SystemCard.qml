pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../ui"
import "../../ui/components"
import "../../services"

// Three small meters, side by side or stacked. Clicking opens KDE's System Monitor.
Rectangle {
    id: root
    required property var stats
    property bool vertical: false
    property bool compact: false   // short rows, for a half-width block
    signal opened()
    Theme { id: theme }
    implicitHeight: 58
    radius: compact ? theme.radius.lg : theme.radius.sm
    color: compact ? (mouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised)
        : mouse.containsMouse ? theme.colors.notchRaised : theme.colors.card

    function size(bytes) {
        const gb = bytes / 1073741824
        return gb >= 10 ? Math.round(gb) + " GB" : gb >= 1 ? gb.toFixed(1) + " GB" : Math.round(gb * 1024) + " MB"
    }
    readonly property var meters: [
        { label: "CPU", level: stats.cpu, warn: stats.temperature >= 90,
          detail: stats.temperature ? stats.temperature + "°" : "",
          text: Math.round(stats.cpu * 100) + "%" + (stats.temperature ? "  " + stats.temperature + "°" : "") },
        { label: "RAM", level: stats.memoryTotal ? stats.memoryUsed / stats.memoryTotal : 0, warn: stats.memoryTotal > 0 && stats.memoryUsed / stats.memoryTotal >= 0.9,
          detail: size(stats.memoryUsed),
          text: (stats.memoryUsed / 1073741824).toFixed(1) + " / " + size(stats.memoryTotal) },
        { label: "Disk", level: stats.diskTotal ? 1 - stats.diskFree / stats.diskTotal : 0, warn: stats.diskTotal > 0 && stats.diskFree / stats.diskTotal <= 0.1,
          detail: size(stats.diskFree),
          text: size(stats.diskFree) + " free" }
    ]

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { Launch.run(["plasma-systemmonitor"]); root.opened() }
    }
    Row {
        id: row
        anchors.fill: parent
        visible: !root.vertical && !root.compact
        anchors.margins: theme.spacing.md
        spacing: theme.spacing.lg
        Repeater {
            model: 3
            Column {
                id: meter
                required property int index
                readonly property var entry: root.meters[index]
                width: (row.width - row.spacing * 2) / 3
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
        spacing: 8
        Repeater {
            model: root.compact ? 3 : 0
            Item {
                id: line
                required property int index
                readonly property var entry: root.meters[index]
                width: parent.width
                height: 15
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: line.entry.label; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                Rectangle {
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
                    text: line.index === 2 ? line.entry.detail : Math.round(line.entry.level * 100) + "%"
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
            model: root.vertical ? 3 : 0
            Item {
                id: block
                required property int index
                readonly property var entry: root.meters[index]
                width: stack.width
                height: stack.height / 3
                Column {
                    anchors.centerIn: parent
                    spacing: 4
                    // An upright bar that fills from the bottom.
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 6
                        height: 48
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
                        text: block.index === 2 ? block.entry.detail : Math.round(block.entry.level * 100) + "%"
                        color: block.entry.warn ? "#ff6b6b" : theme.colors.primaryText
                        font.pixelSize: theme.typography.caption
                        font.weight: Font.DemiBold
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: block.index === 2 ? "free" : block.entry.detail
                        color: theme.colors.secondaryText
                        font.pixelSize: 9
                    }
                }
            }
        }
    }
}
