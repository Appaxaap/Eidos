import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// One pinned app in the menu. Left click opens it, right click removes it.
Rectangle {
    id: root
    required property var launcher
    required property int index
    property int size: 34
    readonly property var app: launcher.appFor(index)
    Theme { id: theme }

    width: size
    height: size
    radius: theme.radius.sm
    color: mouse.containsMouse && app ? theme.colors.notchHover : theme.colors.card
    border.width: launcher.full ? 1 : 0
    border.color: theme.colors.accent

    IconImage {
        anchors.centerIn: parent
        visible: !!root.app
        width: root.size - 14
        height: width
        source: !root.app ? "" : String(root.app.icon).startsWith("/") ? "file://" + root.app.icon
            : Quickshell.iconPath(root.app.icon, "application-x-executable")
    }
    Glyph { anchors.centerIn: parent; visible: !root.app; code: "keep"; rotation: 45; size: 14; color: theme.colors.secondaryText }
    StyledText {
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3
        text: root.index + 1
        color: theme.colors.secondaryText
        font.pixelSize: 9
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: !!root.app
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => event.button === Qt.RightButton ? root.launcher.unpin(root.index) : root.launcher.launch(root.index)
    }
}
