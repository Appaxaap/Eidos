pragma ComponentBehavior: Bound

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
    property bool backable: false   // on in quick settings, to return to the tiles
    signal back()
    spacing: theme.spacing.sm
    Theme { id: theme; host: root }

    function label(name) {
        const base = name.replace(/\.[^.]+$/, "").replace(/[_-]+/g, " ")
        return base.charAt(0).toUpperCase() + base.slice(1)
    }
    function reset() {
        jumpToCurrent()
        forceActiveFocus()
    }
    function jumpToCurrent() {
        for (let i = 0; i < files.count; i++) {
            if (files.get(i, "filePath") === current) { car.currentIndex = i; return }
        }
        car.currentIndex = 0
    }
    function apply() {
        if (selected !== "") Quickshell.execDetached(["plasma-apply-wallpaperimage", selected])
    }
    // What the carousel is on. files.get() cannot be bound to: it does not announce changes.
    property string selected: ""
    property string selectedName: ""
    readonly property bool isCurrent: selected !== "" && selected === current
    function sync() { if (files.count === 0) { selected = ""; selectedName = "" } }

    Keys.onLeftPressed: car.decrementCurrentIndex()
    Keys.onRightPressed: car.incrementCurrentIndex()
    Keys.onReturnPressed: apply()
    Keys.onEnterPressed: apply()

    readonly property string home: Quickshell.env("HOME")
    // Pictures is not searched on its own: it holds personal photos.
    readonly property string folder: prefs.values.wallpaperFolder !== "" ? prefs.values.wallpaperFolder : home + "/Pictures/Wallpapers"
    readonly property string current: Accent.wallpaper.toString().replace("file://", "")

    Process {
        id: chooser
        command: ["kdialog", "--title", "Choose your wallpaper folder", "--getexistingdirectory", root.folder]
        stdout: StdioCollector { onStreamFinished: { const path = text.trim(); if (path !== "") root.prefs.values.wallpaperFolder = path } }
    }

    Item {
        width: parent.width
        height: 32
        IconButton {
            id: backButton
            visible: root.backable
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 32; implicitHeight: 32
            iconSize: 14
            code: "chevron_left"
            onClicked: root.back()
        }
        StyledText {
            anchors.left: root.backable ? backButton.right : parent.left
            anchors.leftMargin: root.backable ? theme.spacing.sm : theme.spacing.xs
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
        onCountChanged: root.sync()
        onStatusChanged: if (status === FolderListModel.Ready) Qt.callLater(root.jumpToCurrent)
    }

    ListView {
        id: car
        width: parent.width
        height: 168
        visible: files.count > 0
        orientation: ListView.Horizontal
        model: files
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - 204) / 2
        preferredHighlightEnd: (width + 204) / 2
        highlightMoveDuration: 260
        onCurrentIndexChanged: root.sync()
        cacheBuffer: 204 * 2
        WheelHandler {
            onWheel: event => {
                const d = Math.abs(event.angleDelta.y) >= Math.abs(event.angleDelta.x) ? event.angleDelta.y : event.angleDelta.x
                if (d > 0) car.decrementCurrentIndex(); else if (d < 0) car.incrementCurrentIndex()
            }
        }
        delegate: Item {
            id: slot
            required property string filePath
            required property int index
            required property string fileName
            readonly property bool mid: ListView.isCurrentItem
            width: 204; height: car.height
            onMidChanged: if (mid) { root.selected = filePath; root.selectedName = fileName }
            Component.onCompleted: if (mid) { root.selected = filePath; root.selectedName = fileName }
            ClippingRectangle {
                id: card
                anchors.centerIn: parent
                width: 216; height: 135
                radius: 16
                color: theme.colors.notchRaised
                scale: slot.mid ? 1 : 0.8
                opacity: slot.mid ? 1 : 0.5
                Behavior on scale { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
                border.width: slot.filePath === root.current ? 2 : 0
                border.color: Accent.color
                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    sourceSize.width: 432
                    sourceSize.height: 270
                    source: "file://" + slot.filePath
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: slot.mid ? root.apply() : car.currentIndex = slot.index
            }
        }
    }

    Item {
        width: parent.width
        height: 34
        visible: files.count > 0
        StyledText {
            anchors.left: parent.left; anchors.leftMargin: theme.spacing.xs
            anchors.verticalCenter: parent.verticalCenter
            text: (car.currentIndex + 1) + " / " + files.count
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.status
        }
        StyledText {
            anchors.centerIn: parent
            width: parent.width - 220
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.selectedName !== "" ? root.label(root.selectedName) : ""
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.bodyLarge
            font.weight: Font.Medium
        }
        Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            width: 76
            radius: 14
            color: root.isCurrent ? theme.colors.notchRaised : applyMouse.containsMouse ? Qt.lighter(Accent.color, 1.15) : Accent.color
            StyledText {
                anchors.centerIn: parent
                text: root.isCurrent ? "Current" : "Apply"
                color: root.isCurrent ? theme.colors.secondaryText : "black"
                font.pixelSize: theme.typography.status
                font.weight: Font.Medium
            }
            MouseArea {
                id: applyMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: root.isCurrent ? Qt.ArrowCursor : Qt.PointingHandCursor
                enabled: !root.isCurrent
                onClicked: root.apply()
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
