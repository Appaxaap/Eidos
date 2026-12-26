import QtQuick
import ".."

// A slider for a size, as a percentage: from `from` to `to` in steps of
// `step`. Double-click puts it back to `neutral` (100%). With a unit other
// than "%", the value is shown as it is ("+1.5 px").
Item {
    id: root
    required property var prefs
    property string key: "topScale"
    property string label: "Size"
    property real from: 0.8
    property real to: 1.6
    property real step: 0.05
    property real neutral: 1
    property string unit: "%"
    property string under: ""      // what to say for a value below `from`
    readonly property real value: prefs.values[key] === undefined || prefs.values[key] === null ? neutral : Number(prefs.values[key])
    readonly property real amount: Math.max(0, Math.min(1, (value - from) / (to - from)))
    Theme { id: theme; host: root }

    implicitHeight: 52

    StyledText {
        anchors.left: parent.left
        anchors.top: parent.top
        text: root.label
        color: theme.colors.primaryText
        font.pixelSize: theme.typography.caption
    }
    StyledText {
        anchors.right: parent.right
        anchors.top: parent.top
        text: root.under !== "" && root.value < root.from ? root.under : root.unit === "%" ? Math.round(root.value * 100) + "%"
            : (root.value > 0 ? "+" : "") + root.value.toFixed(1) + " " + root.unit
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.caption
    }

    Rectangle {
        id: track
        x: 8
        anchors.top: parent.top
        anchors.topMargin: 32
        width: parent.width - 16
        height: 4
        radius: 2
        color: theme.colors.outlineVariant
        // Where 100% is.
        Rectangle {
            x: parent.width * (root.neutral - root.from) / (root.to - root.from) - 1
            anchors.verticalCenter: parent.verticalCenter
            width: 2; height: 10; radius: 1
            color: theme.colors.secondaryText
        }
        Rectangle {
            width: parent.width * root.amount
            height: parent.height
            radius: parent.radius
            color: theme.colors.accent
        }
        Rectangle {
            x: parent.width * root.amount - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 14
            height: 14
            radius: 7
            color: theme.colors.primaryText
            border.width: 2
            border.color: theme.colors.accent
        }
    }

    MouseArea {
        x: track.x
        y: track.y - 12
        width: track.width
        height: 28
        cursorShape: Qt.PointingHandCursor
        function setValue(mouseX) {
            const a = Math.max(0, Math.min(1, mouseX / width))
            const v = root.from + a * (root.to - root.from)
            root.prefs.values[root.key] = Math.round(Math.round(v / root.step) * root.step * 100) / 100
        }
        onPressed: mouse => setValue(mouse.x)
        onPositionChanged: mouse => { if (pressed) setValue(mouse.x) }
        onDoubleClicked: root.prefs.values[root.key] = root.neutral
    }
}
