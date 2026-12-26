import QtQuick
import ".."

// Icon toggles the setting; the rest of the tile opens its details.
Rectangle {
    id: root
    required property string code
    required property string title
    required property string subtitle
    property bool active: false
    signal toggled()
    signal opened()
    Theme { id: theme; host: root }
    implicitHeight: 62
    radius: height / 2
    color: mouse.containsMouse ? theme.colors.notchRaised : theme.colors.card
    border.width: 1
    border.color: theme.colors.border
    Behavior on color { ColorAnimation { duration: theme.animation.fast } }
    scale: mouse.pressed && !Motion.reduced ? 0.98 : 1
    Behavior on scale { NumberAnimation { duration: theme.animation.press; easing.type: Easing.OutCubic } }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.opened()
    }
    IconButton {
        id: button
        anchors.left: parent.left; anchors.leftMargin: theme.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        implicitWidth: 44
        implicitHeight: 44
        iconSize: 19
        code: root.code
        active: root.active
        onClicked: root.toggled()
    }
    Column {
        anchors.left: button.right; anchors.leftMargin: theme.spacing.sm
        anchors.right: parent.right; anchors.rightMargin: theme.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        StyledText { width: parent.width; elide: Text.ElideRight; text: root.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
        StyledText { width: parent.width; elide: Text.ElideRight; text: root.subtitle; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
    }
}
