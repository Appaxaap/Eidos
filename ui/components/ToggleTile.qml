import QtQuick
import ".."

// Icon toggles the radio; the rest of the tile opens its details.
Rectangle {
    id: root
    required property int code
    required property string title
    required property string subtitle
    property bool active: false
    signal toggled()
    signal opened()
    Theme { id: theme }
    implicitHeight: 52
    radius: theme.radius.md
    color: mouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised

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
        code: root.code
        active: root.active
        onClicked: root.toggled()
    }
    Column {
        anchors.left: button.right; anchors.leftMargin: theme.spacing.sm
        anchors.right: chevron.left
        anchors.verticalCenter: parent.verticalCenter
        Text { width: parent.width; elide: Text.ElideRight; text: root.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
        Text { width: parent.width; elide: Text.ElideRight; text: root.subtitle; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
    }
    Glyph {
        id: chevron
        anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        code: 0xF0142
        color: theme.colors.secondaryText
    }
}
