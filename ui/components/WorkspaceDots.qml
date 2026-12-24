pragma ComponentBehavior: Bound

import QtQuick
import ".."

// One dot per virtual desktop; the current one is stretched.
Row {
    id: root
    required property var workspaces
    spacing: 6
    Theme { id: theme; host: root }
    Repeater {
        model: root.workspaces.desktops
        Rectangle {
            id: dot
            required property var modelData
            readonly property bool current: modelData.id === root.workspaces.current
            width: current ? 20 : 8
            height: 8
            radius: 4
            color: current ? theme.colors.accent : mouse.containsMouse ? theme.colors.primaryText : theme.colors.secondaryText
            Behavior on width { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
            MouseArea {
                id: mouse
                anchors.fill: parent
                // Half the spacing each side, so neighbouring targets don't overlap.
                anchors.leftMargin: -3
                anchors.rightMargin: -3
                anchors.topMargin: -8
                anchors.bottomMargin: -8
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.workspaces.activate(dot.modelData.id)
            }
        }
    }
}
