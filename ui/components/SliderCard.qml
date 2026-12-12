import QtQuick
import ".."

// Titled card with a thick slider and a chevron to the full settings.
Rectangle {
    id: root
    required property string title
    required property string code
    required property real value
    signal moved(real value)
    signal iconClicked()
    signal opened()
    property bool chevron: true
    Theme { id: theme }
    implicitHeight: 68
    radius: theme.radius.lg
    color: theme.colors.card
    border.width: 1
    border.color: theme.colors.border

    StyledText {
        x: theme.spacing.lg; y: theme.spacing.sm
        text: root.title
        color: theme.colors.primaryText
        font.pixelSize: theme.typography.status
        font.weight: Font.DemiBold
    }
    IconButton {
        anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm
        y: 5
        implicitWidth: 22; implicitHeight: 22
        iconSize: 14
        code: "chevron_right"
        visible: root.chevron
        onClicked: root.opened()
    }
    Rectangle {
        id: track
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.margins: theme.spacing.sm
        height: 26
        radius: 13
        color: theme.colors.background
        Rectangle {
            width: Math.max(parent.height + 8, parent.width * root.value)
            height: parent.height
            radius: parent.radius
            color: theme.colors.accent
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function update(x) { root.moved(Math.max(0, Math.min(1, x / width))) }
            onPressed: event => update(event.x)
            onPositionChanged: event => update(event.x)
        }
        Glyph {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            code: root.code
            size: 15
            color: theme.colors.background
            MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.iconClicked() }
        }
    }
}
