pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"
import "../../ui/Shortcuts.js" as Shortcuts

// Every Eidos shortcut on one card, opened with Windows + /.
Column {
    id: root
    spacing: theme.spacing.xs
    Theme { id: theme }

    StyledText { text: "Keyboard shortcuts"; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.Bold; bottomPadding: theme.spacing.xs }
    Repeater {
        model: Shortcuts.list
        Item {
            id: line
            required property var modelData
            width: root.width
            height: keys.height
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - keys.width - theme.spacing.md
                elide: Text.ElideRight
                text: line.modelData[1]
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
            Rectangle {
                id: keys
                anchors.right: parent.right
                width: label.implicitWidth + theme.spacing.md
                height: label.implicitHeight + theme.spacing.xs
                radius: height / 2
                color: theme.colors.notchRaised
                StyledText { id: label; anchors.centerIn: parent; text: line.modelData[0]; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
            }
        }
    }
}
