pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// Settings: the columns of the music player's playlist.
Rectangle {
    id: root
    required property var prefs
    width: parent.width
    height: list.height + theme.spacing.md * 2
    radius: 20
    color: theme.colors.card
    Theme { id: theme; host: root }
    MusicColumns { id: columns; prefs: root.prefs }
    Column {
        id: list
        x: theme.spacing.md; y: theme.spacing.md
        width: parent.width - x * 2
        spacing: 8
        Item {
            width: parent.width; height: 20
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Playlist columns"; color: theme.colors.accent; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
            TextLink { visible: root.prefs.values.musicColumns !== ""; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; text: "Reset"; onClicked: columns.reset() }
        }
        Flow {
            width: parent.width
            spacing: 6
            Repeater {
                model: columns.catalog
                MusicChip {
                    required property var modelData
                    text: modelData.id === "num" ? "Number" : modelData.label
                    chosen: columns.has(modelData.id)
                    opacity: modelData.id === "title" ? 0.6 : 1     // always there
                    onClicked: columns.toggle(modelData.id)
                }
            }
        }
        StyledText { width: parent.width; wrapMode: Text.Wrap; text: "On the player, drag a heading to move its column and its edge to size it. Click one to sort, right-click for this list."; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
    }
}
