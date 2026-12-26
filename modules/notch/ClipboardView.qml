import QtQuick
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// Clipboard history. Enter or click copies, then paste with Ctrl+V.
Column {
    id: root
    required property var clipboard
    property date now: new Date()
    signal dismissed()
    spacing: theme.spacing.sm
    Theme { id: theme; host: root }

    readonly property var shown: {
        const words = search.text.toLowerCase().trim()
        return clipboard.sorted.filter(e => !words || (e.text || e.kind).toLowerCase().includes(words))
    }
    readonly property var selected: shown[list.currentIndex] || null

    function reset() {
        search.text = ""
        list.currentIndex = 0
        list.positionViewAtBeginning()
        clipboard.refresh()
        search.forceActiveFocus()
    }
    function copy(entry) {
        if (!entry) return
        clipboard.run("copy", entry.id)
        root.dismissed()
    }
    function age(entry) {
        const minutes = Math.floor((now.getTime() / 1000 - entry.time) / 60)
        return minutes < 1 ? "now" : minutes < 60 ? minutes + "m" : Math.floor(minutes / 60) + "h"
    }
    function fileNames(text) {
        return text.split(/\r?\n/).filter(l => l && l[0] !== "#").map(l => {
            const name = l.replace(/\/+$/, "").split("/").pop()
            try { return decodeURIComponent(name) } catch (e) { return name }
        }).join(", ")
    }

    Item {
        width: parent.width
        height: 36
        Glyph { x: theme.spacing.xs; anchors.verticalCenter: parent.verticalCenter; code: "content_paste_search"; size: 18; color: theme.colors.secondaryText }
        TextInput {
            id: search
            anchors.fill: parent
            anchors.leftMargin: 36
            anchors.rightMargin: clearButton.width + theme.spacing.sm
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            color: theme.colors.primaryText
            font.family: Fonts.text
            font.letterSpacing: -0.3
            font.pixelSize: theme.typography.bodyLarge
            onTextChanged: list.currentIndex = 0
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onReturnPressed: root.copy(root.selected)
            Keys.onEnterPressed: root.copy(root.selected)
            Keys.onPressed: event => {
                if (!root.selected) return
                if (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier)) {
                    root.clipboard.run("pin", root.selected.id)
                    event.accepted = true
                } else if (event.key === Qt.Key_Delete && cursorPosition === text.length) {
                    root.clipboard.run("delete", root.selected.id)
                    event.accepted = true
                }
            }
            StyledText {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: search.text.length === 0
                text: "Search clipboard…"
                color: theme.colors.secondaryText
                font: search.font
            }
        }
        IconButton {
            id: clearButton
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            code: "delete_sweep"
            onClicked: root.clipboard.run("clear")
        }
    }

    Rectangle { width: parent.width; height: 1; color: theme.colors.border }

    ListView {
        id: list
        width: parent.width
        height: 340
        clip: true
        spacing: theme.spacing.xs
        boundsBehavior: Flickable.StopAtBounds
        model: root.shown
        keyNavigationWraps: true
        highlightMoveDuration: theme.animation.selection
        highlightMoveVelocity: -1
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            Rise { target: row; order: row.index }
            readonly property bool picture: modelData.kind === "image"
            width: list.width
            height: picture ? 92 : Math.max(52, label.implicitHeight + 18)
            radius: theme.radius.sm
            color: ListView.isCurrentItem ? theme.colors.notchRaised : "transparent"

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: list.currentIndex = row.index
                onClicked: root.copy(row.modelData)
            }
            ClippingRectangle {
                id: thumbnail
                visible: row.picture
                x: theme.spacing.md
                anchors.verticalCenter: parent.verticalCenter
                width: 128; height: 76
                radius: 8
                color: theme.colors.notchHover
                Image {
                    anchors.fill: parent
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 256
                    source: row.picture ? "file://" + row.modelData.file : ""
                }
            }
            Glyph {
                id: kindIcon
                visible: !row.picture
                x: theme.spacing.md
                anchors.verticalCenter: parent.verticalCenter
                code: row.modelData.kind === "files" ? "draft" : /^https?:\/\/\S+$/.test(row.modelData.text) ? "link" : "notes"
                size: 16
                color: theme.colors.secondaryText
            }
            StyledText {
                id: label
                anchors.left: row.picture ? thumbnail.right : kindIcon.right
                anchors.leftMargin: theme.spacing.md
                anchors.right: side.left
                anchors.rightMargin: theme.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: row.picture ? "Image · " + Math.max(1, Math.round(row.modelData.size / 1024)) + " KB"
                    : row.modelData.kind === "files" ? root.fileNames(row.modelData.text) : row.modelData.text
                color: row.picture ? theme.colors.secondaryText : theme.colors.primaryText
                font.pixelSize: theme.typography.status
            }
            Row {
                id: side
                anchors.right: parent.right
                anchors.rightMargin: theme.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    rightPadding: theme.spacing.xs
                    visible: !row.modelData.pinned
                    text: root.age(row.modelData)
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.caption
                }
                IconButton {
                    implicitWidth: 28; implicitHeight: 28
                    iconSize: 14
                    code: "keep"
                    rotation: 45   // tilted, like a pin pushed into a board
                    active: row.modelData.pinned
                    onClicked: root.clipboard.run("pin", row.modelData.id)
                }
                IconButton {
                    implicitWidth: 28; implicitHeight: 28
                    iconSize: 14
                    code: "close"
                    onClicked: root.clipboard.run("delete", row.modelData.id)
                }
            }
        }
        StyledText {
            anchors.centerIn: parent
            visible: list.count === 0
            text: search.text ? "Nothing found" : "Copy something and it shows up here"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.body
        }
    }

    StyledText {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: "Enter copy  ·  Ctrl+P pin  ·  Del remove  ·  Kept for 24 hours unless pinned"
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.caption
    }
}
