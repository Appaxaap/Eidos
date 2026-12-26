import QtQuick
import "../../ui"
import "../../ui/components"

// Edit mode on and off: a pencil and an upright switch.
Item {
    id: root
    property bool on: false
    signal toggled()
    implicitWidth: 52
    implicitHeight: 48
    Theme { id: theme; host: root }
    Glyph {
        anchors.verticalCenter: parent.verticalCenter
        width: 20; height: 20
        code: "edit"; size: 16
        color: root.on ? theme.colors.accent : mouse.containsMouse ? theme.colors.primaryText : theme.colors.secondaryText
    }
    Rectangle {
        anchors.right: parent.right; anchors.rightMargin: 2
        anchors.verticalCenter: parent.verticalCenter
        width: 22; height: 42; radius: 11
        color: root.on ? theme.colors.accent : mouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
        // Up is on.
        Rectangle {
            x: 3; width: 16; height: mouse.pressed && !Motion.reduced ? 20 : 16; radius: 8
            y: root.on ? 3 : parent.height - height - 3
            color: root.on ? theme.colors.background : theme.colors.primaryText
            Behavior on y { NumberAnimation { duration: Motion.reduced ? 0 : 240; easing.type: Easing.OutBack } }
            Behavior on height { NumberAnimation { duration: theme.animation.press } }
        }
    }
    MouseArea { id: mouse; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
}
