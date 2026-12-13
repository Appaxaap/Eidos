pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

Column {
    id: root
    property date now: new Date()
    property int offset: 0
    readonly property date month: new Date(now.getFullYear(), now.getMonth() + offset, 1)
    spacing: theme.spacing.sm
    Theme { id: theme }

    // Day shown in grid cell `index`; weeks start on Monday.
    function day(index) {
        const lead = (month.getDay() + 6) % 7
        return new Date(month.getFullYear(), month.getMonth(), 1 - lead + index)
    }

    Item {
        width: parent.width
        height: 32
        IconButton { code: "arrow_back"; onClicked: root.offset-- }
        StyledText {
            anchors.centerIn: parent
            text: Qt.formatDate(root.month, "MMMM yyyy")
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.body
            font.weight: Font.Bold
            MouseArea { anchors.fill: parent; onClicked: root.offset = 0 }
        }
        IconButton { anchors.right: parent.right; code: "arrow_forward"; onClicked: root.offset++ }
    }
    Row {
        Repeater {
            model: ["M", "T", "W", "T", "F", "S", "S"]
            StyledText {
                required property string modelData
                width: root.width / 7
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.label
                font.weight: Font.Bold
            }
        }
    }
    Grid {
        columns: 7
        Repeater {
            model: 42
            Item {
                id: cell
                required property int index
                readonly property date date: root.day(index)
                readonly property bool today: date.toDateString() === root.now.toDateString()
                width: root.width / 7
                height: 33
                Rise { target: cell; order: Math.floor(cell.index / 7); distance: 6 }
                Rectangle { anchors.centerIn: parent; width: 28; height: 28; radius: 14; color: theme.colors.accent; visible: cell.today }
                StyledText {
                    anchors.centerIn: parent
                    text: cell.date.getDate()
                    color: cell.today ? theme.colors.background
                        : cell.date.getMonth() === root.month.getMonth() ? theme.colors.primaryText : theme.colors.secondaryText
                    font.pixelSize: theme.typography.caption
                    font.weight: cell.today ? Font.Bold : Font.Medium
                }
            }
        }
    }
}
