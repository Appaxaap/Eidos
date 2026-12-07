import QtQuick
import ".."

Rectangle {
    id: root
    required property int code
    property bool active: false
    property int iconSize: 16
    readonly property alias hovered: mouse.containsMouse
    signal clicked()
    Theme { id: theme }
    implicitWidth: 32
    implicitHeight: 32
    radius: height / 2
    color: active ? theme.colors.accent : mouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
    Behavior on color { ColorAnimation { duration: theme.animation.fast } }
    Glyph {
        anchors.centerIn: parent
        code: root.code
        size: root.iconSize
        color: root.active ? theme.colors.background : theme.colors.primaryText
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
