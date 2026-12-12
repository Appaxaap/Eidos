import QtQuick
import Quickshell.Io
import "../../ui"
import "../../ui/components"

// The brightness of one external monitor, set over DDC with ddcutil. DDC is
// slow, so the value is sent when the slider is let go, not while it moves.
Item {
    id: root
    // The monitor's I2C bus, or -1 when it cannot be set this way.
    property int bus: -1
    property real value: 0
    property int maximum: 0
    readonly property bool available: bus >= 0 && maximum > 0
    property real pending: -1

    implicitWidth: row.implicitWidth
    implicitHeight: parent ? parent.height : 26

    Theme { id: theme }

    onBusChanged: { maximum = 0; if (bus >= 0) getter.running = true }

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

    Row {
        id: row
        visible: root.available
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            code: "brightness_6"
            size: 13
            color: theme.colors.secondaryText
        }
        Item {
            id: track
            anchors.verticalCenter: parent.verticalCenter
            width: 72; height: 22
            property real shown: root.value
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 4; radius: 2
                color: theme.colors.outlineVariant
                Rectangle {
                    width: parent.width * track.shown; height: parent.height; radius: 2
                    color: theme.colors.primaryText
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function move(x) { track.shown = Math.max(0.01, Math.min(1, x / width)) }
                onPressed: mouse => move(mouse.x)
                onPositionChanged: mouse => move(mouse.x)
                onReleased: root.send(track.shown)
            }
            Connections {
                target: root
                function onValueChanged() { track.shown = root.value }
            }
        }
        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            text: Math.round(track.shown * 100) + "%"
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.body - 2
        }
    }
}
