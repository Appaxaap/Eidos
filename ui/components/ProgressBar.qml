import QtQuick
import ".."

// A thin bar that fills as something gets done. Below 0 the total is not known:
// a short piece slides along instead.
Rectangle {
    id: root
    property real value: 0
    property color fill: theme.colors.accent
    readonly property bool unknown: value < 0
    implicitWidth: 120
    implicitHeight: 6
    radius: height / 2
    color: "#33333a"
    clip: true
    Theme { id: theme }

    Rectangle {
        visible: !root.unknown
        width: Math.max(root.height, root.width * Math.min(1, root.value))
        height: parent.height
        radius: height / 2
        color: root.fill
        Behavior on width { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
    }
    Rectangle {
        id: slider
        visible: root.unknown
        width: root.width * 0.3
        height: parent.height
        radius: height / 2
        color: root.fill
        SequentialAnimation on x {
            running: root.unknown && root.visible
            loops: Animation.Infinite
            NumberAnimation { from: -slider.width; to: root.width; duration: 1200; easing.type: Easing.InOutQuad }
        }
    }
}
