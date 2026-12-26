pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../ui"
import "../../ui/components"
import "../../services"

// The PC's readings in detail: what the bar shows, with the last two minutes
// drawn and everything else the PC tells us. Opened from the readings.
Column {
    id: root
    required property var stats
    required property var prefs
    property bool open: true
    // In quick settings: a way back to the tiles, and the height to fit in.
    property bool backable: false
    property real fill: 0
    signal back()
    // What is left for the four cards, between the header, the disks and the buttons.
    readonly property real cardHeight: fill > 0 ? Math.max(140, Math.min(178, Math.floor((fill - 32 - disksCard.height - 44 - theme.spacing.md * 4) / 2))) : 178
    readonly property int ringSize: fill > 0 ? 62 : 76
    signal dismissed()
    signal pageRequested(string page)
    // The cards look like the ones in quick settings.
    readonly property bool eidosPixel: prefs.values.quickStyle === "pixel"
    Theme { id: theme; host: root }
    spacing: theme.spacing.md
    readonly property color hot: "#ff6b6b"

    function size(bytes) {
        const gb = bytes / 1073741824
        return gb >= 1024 ? (gb / 1024).toFixed(1) + " TB" : gb >= 0.1 ? gb.toFixed(gb < 100 ? 1 : 0) + " GB" : Math.round(bytes / 1048576) + " MB"
    }
    function speed(bytes) { return bytes >= 1048576 ? (bytes / 1048576).toFixed(1) + " MB/s" : Math.round(bytes / 1024) + " KB/s" }
    function since(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s / 3600) % 24, m = Math.floor(s / 60) % 60
        return (d ? d + "d " : "") + (d || h ? h + "h " : "") + m + "m"
    }

    // Every drive in this PC that is mounted, once each. Network places are left
    // out: one that is asleep would hold this up.
    property var drives: []
    Process {
        running: root.open
        command: ["df", "-lB1", "-x", "tmpfs", "-x", "devtmpfs", "-x", "efivarfs", "-x", "overlay", "-x", "squashfs", "--output=source,size,avail,target"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = [], list = []
                for (const line of text.trim().split("\n").slice(1)) {
                    const m = line.match(/^(\/dev\/\S+)\s+(\d+)\s+(\d+)\s+(.+)$/)
                    if (!m || seen.includes(m[1]) || m[4].startsWith("/boot") || m[4].startsWith("/efi")) continue
                    seen.push(m[1])
                    list.push({ name: m[4] === "/" ? "System" : m[4].split("/").pop(), total: Number(m[2]), free: Number(m[3]) })
                }
                root.drives = list
            }
        }
    }

    component Caption: StyledText { color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
    component Bar: Rectangle {
        property real level: 0
        property bool warn: false
        height: 6; radius: 3
        color: theme.colors.notchRaised
        Rectangle { height: 6; radius: 3; width: Math.max(6, parent.width * Math.min(1, parent.level)); color: parent.warn ? root.hot : theme.colors.accent; Behavior on width { NumberAnimation { duration: 300 } } }
    }
    // The last readings as a line, newest at the right.
    component Trace: Item {
        id: trace
        property var points: []
        property real ceiling: 1
        property color colour: theme.colors.accent
        readonly property int most: 60
        function path() {
            const out = []
            for (let i = 0; i < points.length; i++)
                out.push(Qt.point(width * (most - points.length + i) / (most - 1), height - 1 - (height - 2) * Math.max(0, Math.min(1, points[i] / ceiling))))
            return out
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            visible: trace.points.length > 1
            ShapePath { strokeColor: trace.colour; strokeWidth: 1.5; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap; PathPolyline { path: trace.path() } }
        }
    }
    component Meter: Rectangle {
        id: meter
        property string title: ""
        property real level: 0
        property bool warn: false
        property var lines: []      // [name, value, warn]
        property var points: []
        width: (root.width - theme.spacing.md) / 2; height: root.cardHeight; radius: 20
        color: theme.colors.card
        Shape {
            id: ring
            x: 14; y: 14; width: root.ringSize; height: width
            readonly property real mid: width / 2
            preferredRendererType: Shape.CurveRenderer
            property real shown: Math.max(0, Math.min(1, meter.level))
            Behavior on shown { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            ShapePath { strokeColor: theme.colors.notchRaised; strokeWidth: 8; fillColor: "transparent"; PathAngleArc { centerX: ring.mid; centerY: ring.mid; radiusX: ring.mid - 4; radiusY: ring.mid - 4; startAngle: 0; sweepAngle: 360 } }
            ShapePath { strokeColor: meter.warn ? root.hot : theme.colors.accent; strokeWidth: 8; fillColor: "transparent"; capStyle: ShapePath.RoundCap; PathAngleArc { centerX: ring.mid; centerY: ring.mid; radiusX: ring.mid - 4; radiusY: ring.mid - 4; startAngle: -90; sweepAngle: Math.max(1, 360 * ring.shown) } }
        }
        StyledText { anchors.centerIn: ring; text: meter.level < 0 ? "–" : Math.round(meter.level * 100) + "%"; color: theme.colors.primaryText; font.pixelSize: theme.typography.bodyLarge; font.weight: Font.DemiBold }
        Column {
            x: root.ringSize + 28; y: 14; width: parent.width - x - 14
            spacing: 3
            StyledText { text: meter.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.DemiBold }
            Repeater {
                model: meter.lines.length
                Item {
                    id: detail
                    required property int index
                    readonly property var entry: meter.lines[index] ?? ["", ""]
                    width: parent.width; height: 17
                    Caption { text: detail.entry[0] }
                    Caption { anchors.right: parent.right; text: detail.entry[1]; color: detail.entry[2] ? root.hot : theme.colors.primaryText }
                }
            }
        }
        Trace { x: 14; y: parent.height - height - 14; width: parent.width - 28; height: Math.min(40, root.cardHeight - 128); points: meter.points; colour: meter.warn ? root.hot : theme.colors.accent }
    }
    component Wide: Rectangle {
        id: wide
        property string text: ""
        property string icon: ""
        signal clicked()
        width: (root.width - theme.spacing.md) / 2; height: 44; radius: 22
        color: wideMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
        scale: wideMouse.pressed ? theme.animation.pressScale : 1
        Row {
            anchors.centerIn: parent; spacing: 8
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: wide.icon; size: 17; color: theme.colors.accent }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: wide.text; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
        }
        MouseArea { id: wideMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: wide.clicked() }
    }

    Item {
        width: parent.width; height: 32
        IconButton { id: backButton; visible: root.backable; code: "chevron_left"; onClicked: root.back() }
        StyledText { x: root.backable ? backButton.width + theme.spacing.md : theme.spacing.sm; anchors.verticalCenter: parent.verticalCenter; text: "PC usage"; color: theme.colors.primaryText; font.pixelSize: theme.typography.bodyLarge; font.weight: Font.DemiBold }
        Caption { anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm; anchors.verticalCenter: parent.verticalCenter; visible: root.stats.uptime > 0; text: "On for " + root.since(root.stats.uptime) }
    }
    Grid {
        columns: 2; spacing: theme.spacing.md
        Meter {
            title: "Processor"
            level: root.stats.cpu; warn: root.stats.temperature >= 90
            points: root.stats.history.cpu
            lines: [["Temperature", root.stats.degrees(root.stats.temperature), root.stats.temperature >= 90, root.stats.temperature > 0],
                ["Clock speed", root.stats.cpuSpeed.toFixed(1) + " GHz", false, root.stats.cpuSpeed > 0]].filter(l => l[3])
        }
        Meter {
            visible: root.stats.gpu >= 0
            title: "Graphics card"
            level: root.stats.gpu; warn: root.stats.gpuTemperature >= 85
            points: root.stats.history.gpu
            lines: [["Temperature", root.stats.degrees(root.stats.gpuTemperature), root.stats.gpuTemperature >= 85, root.stats.gpuTemperature >= 0],
                ["Memory", root.size(root.stats.gpuMemoryUsed) + " of " + Math.round(root.stats.gpuMemoryTotal / 1073741824), false, root.stats.gpuMemoryTotal > 0],
                ["Power", Math.round(root.stats.gpuPower) + " W", false, root.stats.gpuPower >= 0],
                ["Fan", root.stats.gpuFan === 0 ? "Stopped" : root.stats.gpuFan + "%", false, root.stats.gpuFan >= 0]].filter(l => l[3])
        }
        Meter {
            readonly property real used: root.stats.memoryTotal ? root.stats.memoryUsed / root.stats.memoryTotal : 0
            title: "Memory"
            level: used; warn: used >= 0.9
            points: root.stats.history.ram
            lines: [["In use", root.size(root.stats.memoryUsed) + " of " + Math.round(root.stats.memoryTotal / 1073741824), used >= 0.9, true],
                ["Swap", root.size(root.stats.swapUsed), false, root.stats.swapTotal > 0],
                ["Temperature", root.stats.degrees(root.stats.memoryTemperature), root.stats.memoryTemperature >= 80, root.stats.memoryTemperature > 0]].filter(l => l[3])
        }
        Rectangle {
            width: (root.width - theme.spacing.md) / 2; height: root.cardHeight; radius: 20
            color: theme.colors.card
            Column {
                x: 16; y: 14; width: parent.width - 32
                spacing: 3
                StyledText { text: "Network"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.DemiBold }
                Item { width: parent.width; height: 17; Caption { text: "Download" } Caption { anchors.right: parent.right; text: root.speed(root.stats.download); color: theme.colors.primaryText } }
                Item { width: parent.width; height: 17; Caption { text: "Upload" } Caption { anchors.right: parent.right; text: root.speed(root.stats.upload); color: theme.colors.primaryText } }
            }
            readonly property real ceiling: Math.max(102400, ...root.stats.history.down, ...root.stats.history.up)
            Trace { x: 14; y: 92; width: parent.width - 28; height: root.cardHeight - 106; points: root.stats.history.up; ceiling: parent.ceiling; colour: theme.colors.secondaryText }
            Trace { x: 14; y: 92; width: parent.width - 28; height: root.cardHeight - 106; points: root.stats.history.down; ceiling: parent.ceiling }
        }
    }
    Rectangle {
        id: disksCard
        width: parent.width; height: disks.height + 28; radius: 20
        color: theme.colors.card
        Column {
            id: disks
            x: 16; y: 14; width: parent.width - 32
            spacing: 10
            Item {
                width: parent.width; height: 18
                StyledText { text: "Disks"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.DemiBold }
                Caption { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    text: [root.stats.drive ? "Reading " + root.speed(root.stats.diskRead) + "   Writing " + root.speed(root.stats.diskWrite) : "", root.stats.diskTemperature > 0 ? root.stats.degrees(root.stats.diskTemperature) : ""].filter(t => t).join("   ") }
            }
            Repeater {
                model: root.drives
                Column {
                    id: drive
                    required property var modelData
                    readonly property real full: modelData.total ? 1 - modelData.free / modelData.total : 0
                    width: disks.width; spacing: 5
                    Item { width: parent.width; height: 16; Caption { width: parent.width - 170; elide: Text.ElideRight; text: drive.modelData.name; color: theme.colors.primaryText } Caption { anchors.right: parent.right; text: root.size(drive.modelData.free) + " free of " + root.size(drive.modelData.total) } }
                    Bar { width: parent.width; level: drive.full; warn: drive.full >= 0.9 }
                }
            }
        }
    }
    Row {
        spacing: theme.spacing.md
        Wide { icon: "apps"; text: "Running apps"; onClicked: root.pageRequested("tasks") }
        Wide { icon: "monitoring"; text: "System Monitor"; onClicked: { Launch.run(["plasma-systemmonitor"]); root.dismissed() } }
    }
}
