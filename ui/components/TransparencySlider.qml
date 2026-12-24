import QtQuick
import ".."

Item {
    id: root
    required property var prefs
    // Which setting it moves (0 to max) and what it is called.
    property string key: "backgroundTransparency"
    property string label: "Background transparency"
    property real max: 1        // 1 lets it go fully see-through
    readonly property real value: Math.min(max, Number(prefs.values[key] || 0))
    // The blur switch belongs to the background only.
    readonly property bool blurRow: key === "backgroundTransparency"
    Theme { id: theme; host: root }

    implicitHeight: blurRow ? 84 : 52

    StyledText {
        visible: root.blurRow
        anchors.left: parent.left
        anchors.verticalCenter: blur.verticalCenter
        text: "Blur background"
        color: theme.colors.primaryText
        font.pixelSize: theme.typography.caption
    }
    Toggle {
        id: blur
        visible: root.blurRow
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        checked: !!root.prefs.values.blurBackground
        onToggled: {
            const on = !root.prefs.values.blurBackground
            // A solid background hides the blur, so make it see-through too.
            if (on && root.prefs.values.backgroundTransparency === 0) root.prefs.values.backgroundTransparency = 0.4
            root.prefs.values.blurBackground = on
        }
    }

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
        text: Math.round(root.value * 100) + "%"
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
            width: parent.width * root.value / root.max
            height: parent.height
            radius: parent.radius
            color: theme.colors.accent
        }
        Rectangle {
            x: parent.width * root.value / root.max - width / 2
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
            root.prefs.values[root.key] = Math.round(amount * root.max * 100) / 100
        }
        onPressed: mouse => setValue(mouse.x)
        onPositionChanged: mouse => { if (pressed) setValue(mouse.x) }
    }
}
