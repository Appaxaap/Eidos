pragma ComponentBehavior: Bound

import QtQuick
import ".."

// A switch with more than two places: the lit part slides to the chosen one.
Rectangle {
    id: root
    property var choices: []        // [value, name]
    property string value: ""
    signal picked(string value)
    readonly property int at: Math.max(0, choices.findIndex(c => c[0] === value))
    readonly property real slot: (width - 6) / Math.max(1, choices.length)
    Theme { id: theme; host: root }
    // Every place is as wide as the longest name needs.
    property real widest: 0
    onChoicesChanged: widest = 0
    implicitWidth: choices.length * Math.max(58, Math.ceil(widest) + 12) + 6
    implicitHeight: 30
    radius: height / 2
    color: theme.colors.notchHover
    Rectangle {
        x: 3 + root.at * root.slot; y: 3
        width: root.slot; height: parent.height - 6
        radius: height / 2
        color: theme.colors.accent
        Behavior on x { enabled: !Motion.reduced; NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
    }
    Repeater {
        model: root.choices
        Item {
            id: part
            required property var modelData
            required property int index
            x: 3 + index * root.slot
            width: root.slot; height: root.height
            StyledText {
                onImplicitWidthChanged: root.widest = Math.max(root.widest, implicitWidth)
                Component.onCompleted: root.widest = Math.max(root.widest, implicitWidth)
                anchors.centerIn: parent
                text: part.modelData[1]
                color: root.at === part.index ? theme.colors.background : theme.colors.primaryText
                Behavior on color { ColorAnimation { duration: theme.animation.fast } }
                font.pixelSize: theme.typography.caption
                font.weight: Font.DemiBold
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.picked(part.modelData[0]) }
        }
    }
}
