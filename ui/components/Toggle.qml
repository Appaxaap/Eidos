import QtQuick
import ".."

Rectangle {
    id: root
    property bool checked: false
    signal toggled()
    Theme { id: theme }
    implicitWidth: 40
    implicitHeight: 22
    radius: height / 2
    color: checked ? theme.colors.accent : theme.colors.notchHover
    Behavior on color { ColorAnimation { duration: theme.animation.fast } }
    Rectangle {
        width: 16; height: 16; radius: 8
        y: 3
        x: root.checked ? root.width - width - 3 : 3
        color: root.checked ? theme.colors.background : theme.colors.primaryText
        Behavior on x { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
    }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
}
