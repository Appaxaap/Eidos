import QtQuick
import ".."

// Icon, level track and percentage. Used by both the OSD and the controls.
Item {
    id: root
    required property string code
    required property real value
    property bool interactive: true
    signal moved(real value)
    signal iconClicked()
    // Animate the level itself, so resizing the notch cannot stall the fill.
    property real shown: value
    Behavior on shown { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
    Theme { id: theme; host: root }
    implicitHeight: 28

    Glyph {
        id: icon
        width: 24; height: parent.height
        code: root.code
        size: 18
        MouseArea { anchors.fill: parent; enabled: root.interactive; onClicked: root.iconClicked() }
    }
    Rectangle {
        id: track
        anchors.left: icon.right; anchors.leftMargin: theme.spacing.md
        anchors.right: percent.left; anchors.rightMargin: theme.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        height: 8
        radius: 4
        color: theme.colors.notchRaised
        Rectangle {
            width: track.width * root.shown
            height: parent.height
            radius: parent.radius
            color: theme.colors.accent
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -10
            enabled: root.interactive
            cursorShape: Qt.PointingHandCursor
            function update(x) { root.moved(Math.max(0, Math.min(1, (x - 10) / track.width))) }
            onPressed: event => update(event.x)
            onPositionChanged: event => update(event.x)
        }
    }
    StyledText {
        id: percent
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: 38
        horizontalAlignment: Text.AlignRight
        text: Math.round(root.value * 100) + "%"
        color: theme.colors.primaryText
        font.pixelSize: theme.typography.status
        font.weight: Font.Medium
    }
}
