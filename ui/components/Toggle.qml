import QtQuick
import ".."

Rectangle {
    id: root
    property bool checked: false
    signal toggled()
    Theme { id: theme; host: root }
    implicitWidth: 40
    implicitHeight: 22
    radius: height / 2
    color: checked ? theme.colors.accent : theme.colors.notchHover
    Behavior on color { ColorAnimation { duration: theme.animation.fast } }
    Rectangle {
        height: 16; radius: 8
        y: 3
        x: root.checked ? root.width - width - 3 : 3
        color: root.checked ? theme.colors.background : theme.colors.primaryText
        width: mouse.pressed && !Motion.reduced ? 20 : 16
        Behavior on width { NumberAnimation { duration: theme.animation.press } }
        Behavior on x { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
    }
    MouseArea { id: mouse; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
}
