pragma ComponentBehavior: Bound

import QtQuick
import ".."

// One dot per virtual desktop; the current one is stretched.
Row {
    id: root
    required property var workspaces
    property real zoom: 1
    spacing: theme.z(6)
    Theme { id: theme; host: root; zoom: root.zoom }
    Repeater {
        model: root.workspaces.desktops
        Rectangle {
            id: dot
            required property var modelData
            readonly property bool current: modelData.id === root.workspaces.current
            width: theme.z(current ? 20 : 8)
            height: theme.z(8)
            radius: height / 2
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
