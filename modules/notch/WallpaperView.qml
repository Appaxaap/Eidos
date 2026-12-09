import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// Pick a wallpaper from a folder. Everything follows it, accent colour included.
Column {
    id: root
    required property var prefs
    signal dismissed()
    spacing: theme.spacing.sm
    Theme { id: theme }

    readonly property string home: Quickshell.env("HOME")
    // Pictures is not searched on its own: it holds personal photos.
    readonly property string folder: prefs.values.wallpaperFolder !== "" ? prefs.values.wallpaperFolder : home + "/Pictures/Wallpapers"
    readonly property string current: Accent.wallpaper.toString().replace("file://", "")
    readonly property int columns: 3
    readonly property real cell: Math.floor((width - theme.spacing.xs * 2) / columns)

    Process {
        id: chooser
        command: ["kdialog", "--title", "Choose your wallpaper folder", "--getexistingdirectory", root.folder]
        stdout: StdioCollector { onStreamFinished: { const path = text.trim(); if (path !== "") root.prefs.values.wallpaperFolder = path } }
    }

    Item {
        width: parent.width
        height: 32
        StyledText {
            anchors.left: parent.left; anchors.leftMargin: theme.spacing.xs
            anchors.verticalCenter: parent.verticalCenter
            text: "Wallpaper"
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.bodyLarge
            font.weight: Font.Medium
        }
        Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            width: Math.min(folderLabel.implicitWidth, 160) + 44
            radius: 14
            color: folderMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
            Glyph { x: 10; anchors.verticalCenter: parent.verticalCenter; code: "folder"; size: 16; color: theme.colors.secondaryText }
            StyledText {
                id: folderLabel
                x: 34; anchors.verticalCenter: parent.verticalCenter
                text: root.folder.split("/").pop() || "Folder"
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 160)
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.status
            }
            MouseArea {
                id: folderMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { chooser.running = true }
            }
        }
    }

    FolderListModel {
        id: files
        folder: "file://" + root.folder
        nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.webp", "*.JPG", "*.JPEG", "*.PNG", "*.WEBP"]
        showDirs: false
        sortField: FolderListModel.Name
    }

    GridView {
        id: grid
        width: parent.width
        height: files.count === 0 ? 96 : Math.min(3, Math.ceil(files.count / root.columns)) * cellHeight
        visible: files.count > 0
        clip: true
        cellWidth: root.cell
        cellHeight: Math.round(root.cell * 0.62)
        model: files
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            required property string filePath
            required property string fileName
            readonly property bool active: filePath === root.current
            width: grid.cellWidth; height: grid.cellHeight
            ClippingRectangle {
                id: card
                anchors.fill: parent
                anchors.margins: 4
                radius: theme.radius.sm
                color: theme.colors.notchRaised
                border.width: parent.active ? 2 : 0
                border.color: Accent.color
                Image {
                    id: thumb
                    anchors.fill: parent
                    anchors.margins: card.border.width
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    sourceSize.width: 240
                    sourceSize.height: 150
                    source: "file://" + filePath
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: card.radius
                    color: "white"
                    opacity: thumbMouse.containsMouse && !card.parent.active ? 0.12 : 0
                }
                MouseArea {
                    id: thumbMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["plasma-apply-wallpaperimage", filePath])
                }
            }
        }
    }

    // Nothing to show yet.
    Item {
        width: parent.width
        height: 96
        visible: files.count === 0
        Column {
            anchors.centerIn: parent
            spacing: theme.spacing.xs
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "No pictures in this folder"
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body
            }
            StyledText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Choose a folder with wallpapers at the top right."
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.status
            }
        }
    }
}
