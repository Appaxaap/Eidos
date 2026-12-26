pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// A folder of apps, opened upward from the dock. Same grid options as the
// launcher: icon size, columns and rows.
Rectangle {
    id: root

    property var folder: null
    property bool shown: false
    property int iconSize: 48
    property int columns: 4
    property int rows: 3

    signal picked(var app)

    Theme { id: theme }

    readonly property var apps: folder && folder.apps ? folder.apps : []
    readonly property int cellWidth: iconSize + theme.spacing.lg
    readonly property int cellHeight: iconSize + theme.spacing.xs * 2 + 18
    readonly property int visibleCount: Math.max(1, columns * rows)
    readonly property var shownApps: apps.slice(0, visibleCount)

    implicitWidth: grid.width + theme.spacing.lg * 2
    implicitHeight: header.height + grid.height + theme.spacing.lg * 2 + theme.spacing.xs

    radius: theme.radius.lg
    color: theme.colors.notch
    border.width: 1
    border.color: theme.colors.outlineVariant

    opacity: shown ? 1 : 0
    visible: opacity > 0
    transformOrigin: Item.Bottom
    scale: shown ? 1 : 0.94

    Behavior on opacity { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }

    StyledText {
        id: header
        x: theme.spacing.lg
        y: theme.spacing.lg
        text: root.folder ? String(root.folder.name || "") : ""
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.label
        font.weight: Font.DemiBold
        font.letterSpacing: 0.4
    }

    Grid {
        id: grid
        x: theme.spacing.lg
        y: header.y + header.height + theme.spacing.xs
        columns: Math.max(1, root.columns)
        spacing: 0

        Repeater {
            model: root.shownApps

            delegate: Item {
                id: cell
                required property var modelData
                width: root.cellWidth
                height: root.cellHeight

                Rectangle {
                    id: box
                    width: root.iconSize + theme.spacing.xs * 2
                    height: width
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    radius: theme.radius.md
                    color: tap.containsMouse ? theme.colors.notchHover : "transparent"
                    Behavior on color { ColorAnimation { duration: theme.animation.hover } }

                    IconImage {
                        anchors.centerIn: parent
                        width: root.iconSize
                        height: root.iconSize
                        source: cell.modelData.iconSource || ""
                    }
                }

                StyledText {
                    anchors.top: box.bottom
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: String(cell.modelData.name || "")
                    color: tap.containsMouse ? theme.colors.primaryText : theme.colors.secondaryText
                    font.pixelSize: theme.typography.caption
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                MouseArea {
                    id: tap
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(cell.modelData)
                }
            }
        }
    }
}
