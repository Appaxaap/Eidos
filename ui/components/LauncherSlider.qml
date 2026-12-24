import QtQuick
import ".."

Item {
    id: root
    property string label
    property string suffix
    property real from
    property real to
    property int step
    property real value
    signal moved(real amount)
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
        text: Math.round(root.value) + root.suffix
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
        Rectangle {
            width: parent.width * (root.value - root.from) / (root.to - root.from)
            height: parent.height
            radius: parent.radius
            color: theme.colors.accent
        }
        Rectangle {
            x: parent.width * (root.value - root.from) / (root.to - root.from) - width / 2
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
            const amount = Math.max(0, Math.min(1, mouseX / width))
            const raw = root.from + amount * (root.to - root.from)
            root.moved(Math.round(raw / root.step) * root.step)
        }
        onPressed: mouse => setValue(mouse.x)
        onPositionChanged: mouse => { if (pressed) setValue(mouse.x) }
    }
}
