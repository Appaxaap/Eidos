import QtQuick
import ".."

Rectangle {
    id: root
    required property string code
    property bool active: false
    property int iconSize: 16
    readonly property alias hovered: mouse.containsMouse
    signal clicked()
    Theme { id: theme; host: root }
    implicitWidth: 32
    implicitHeight: 32
    radius: height / 2
    color: active ? theme.colors.accent : mouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
    Behavior on color { ColorAnimation { duration: theme.animation.fast } }
    scale: mouse.pressed ? theme.animation.pressScale : mouse.containsMouse ? theme.animation.hoverScale : 1
    Behavior on scale { NumberAnimation { duration: mouse.pressed ? theme.animation.press : theme.animation.hover; easing.type: Easing.OutBack } }
    Glyph {
        anchors.centerIn: parent
        code: root.code
        size: root.iconSize
        // An odd gap cannot be split evenly, which leaves the icon off centre.
        readonly property int box: Math.round(root.iconSize * 1.25)
        width: box - Math.abs(root.height - box) % 2
        height: width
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
