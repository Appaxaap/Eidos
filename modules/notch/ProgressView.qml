import QtQuick
import "../../ui"
import "../../ui/components"

// What apps are busy with: an icon, the name, how far along, and a bar.
Item {
    id: root
    required property var progress
    readonly property int limit: 4
    implicitHeight: column.implicitHeight
    Theme { id: theme }

    Column {
        id: column
        width: parent.width
        spacing: theme.spacing.md

        Repeater {
            model: Math.min(root.limit, root.progress.count)
            Item {
                id: row
                required property int index
                readonly property var task: root.progress.tasks[index] ?? ({ title: "", detail: "", value: 0, icon: "download", done: false })
                width: column.width
                height: 48

                Rectangle {
                    id: tile
                    width: 44; height: 44
                    radius: 14
                    color: theme.colors.notchRaised
                    Glyph { anchors.centerIn: parent; code: row.task.done ? "check" : row.task.icon; size: 20; color: theme.colors.accent }
                }
                Column {
                    anchors.left: tile.right; anchors.leftMargin: theme.spacing.md
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Item {
                        width: parent.width
                        height: title.implicitHeight
                        StyledText {
                            id: title
                            width: parent.width - percent.width - theme.spacing.sm
                            elide: Text.ElideRight
                            text: row.task.title
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                            font.weight: Font.DemiBold
                        }
                        StyledText {
                            id: percent
                            anchors.right: parent.right
                            text: row.task.done ? "Done" : row.task.value >= 0 ? Math.round(row.task.value * 100) + "%" : ""
                            color: theme.colors.accent
                            font.pixelSize: theme.typography.status
                            font.weight: Font.DemiBold
                        }
                    }
                    StyledText {
                        width: parent.width
                        elide: Text.ElideRight
                        visible: text !== ""
                        text: row.task.detail
                        color: theme.colors.secondaryText
                        font.pixelSize: theme.typography.caption
                    }
                    ProgressBar { width: parent.width; height: 5; value: row.task.value }
                }
            }
        }
        StyledText {
            visible: root.progress.count > root.limit
            text: "and " + (root.progress.count - root.limit) + " more"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.caption
        }
    }
}
