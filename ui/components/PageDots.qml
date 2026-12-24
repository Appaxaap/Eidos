pragma ComponentBehavior: Bound

import QtQuick
import ".."

// A row of page dots; the current one is long. Hidden with one page.
Row {
    id: dots
    property int count: 1
    property int current: 0
    signal picked(int index)
    visible: count > 1
    anchors.horizontalCenter: parent ? parent.horizontalCenter : undefined
    spacing: 6
    Theme { id: theme; host: dots }
    Repeater {
        model: dots.count
        Rectangle {
            id: dot
            required property int index
            readonly property bool here: dots.current === index
            anchors.verticalCenter: parent.verticalCenter
            width: here ? 18 : 6; height: 6; radius: 3
            color: here ? theme.colors.primaryText : theme.colors.secondaryText
            Behavior on width { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
            MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: dots.picked(dot.index) }
        }
    }
}
