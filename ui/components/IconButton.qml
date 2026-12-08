import QtQuick
import ".."

Rectangle {
    id: root
    required property string code
    property bool active: false
    property int iconSize: 16
    readonly property alias hovered: mouse.containsMouse
    // Change these when the button sits on a block of its own default colour.
    property color idle: theme.colors.notchRaised
    property color over: theme.colors.notchHover
    signal clicked()
    Theme { id: theme }
    implicitWidth: 32
    implicitHeight: 32
    radius: height / 2
    color: active ? theme.colors.accent : mouse.containsMouse ? over : idle
    Behavior on color { ColorAnimation { duration: theme.animation.fast } }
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
