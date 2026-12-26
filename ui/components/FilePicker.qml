pragma ComponentBehavior: Bound

import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import ".."

// A file and folder browser inside the panel, in place of a dialog window
// (which opens behind other windows, or closes the panel when clicked).
// mode: "file" picks a file, "picture" a picture, "folder" a folder, "music" any
// number of songs: it stays open, with a tick on what was picked. "sound" one song.
Rectangle {
    id: root
    property string mode: "file"
    property string folder: Quickshell.env("HOME")
    property var taken: []
    property color buttonColor: theme.colors.card      // a shade that shows on this colour
    onModeChanged: taken = []
    signal picked(string path)
    signal cancelled()
    readonly property string home: Quickshell.env("HOME")
    height: 320
    radius: 14
    color: theme.colors.notchRaised
    clip: true
    Theme { id: theme; host: root }

    // Paths as shown: ~ for home.
    function pretty(path) { return path === home ? "~" : path.startsWith(home + "/") ? "~" + path.slice(home.length) : path }
    function up() {
        if (folder === "/") return
        const at = folder.lastIndexOf("/")
        folder = at <= 0 ? "/" : folder.slice(0, at)
    }

    readonly property var songs: ["mp3", "flac", "ogg", "oga", "opus", "m4a", "m4b", "aac", "wav", "wma", "aiff", "aif", "ape", "wv", "mpc", "alac", "mka",
        "ac3", "dts", "dsf", "dff", "tta", "mod", "xm", "it", "s3m", "m3u", "m3u8", "pls"].reduce((all, end) => all.concat(["*." + end, "*." + end.toUpperCase()]), [])

    FolderListModel {
        id: files
        folder: "file://" + root.folder
        showDirsFirst: true
        showHidden: false
        showDotAndDotDot: false
        showFiles: root.mode !== "folder"
        sortCaseSensitive: false
        nameFilters: root.mode === "picture" ? ["*.png", "*.svg", "*.jpg", "*.jpeg", "*.webp", "*.ico", "*.bmp", "*.gif",
            "*.PNG", "*.SVG", "*.JPG", "*.JPEG", "*.WEBP"] : root.mode === "music" || root.mode === "sound" ? root.songs : []
    }

    component Button: Rectangle {
        id: button
        property string glyph: ""
        property string label: ""
        property bool strong: false
        signal clicked()
        width: Math.max(30, buttonRow.implicitWidth + (label !== "" ? 22 : 12)); height: 30; radius: 15
        color: strong ? theme.colors.accent : buttonMouse.containsMouse ? theme.colors.notchHover : root.buttonColor
        opacity: enabled ? 1 : 0.4
        Row {
            id: buttonRow
            anchors.centerIn: parent
            spacing: 5
            Glyph { visible: button.glyph !== ""; anchors.verticalCenter: parent.verticalCenter; code: button.glyph; size: 15; color: button.strong ? "#17171B" : theme.colors.primaryText }
            StyledText { visible: button.label !== ""; anchors.verticalCenter: parent.verticalCenter; text: button.label; color: button.strong ? "#17171B" : theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
        }
        MouseArea { id: buttonMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: button.clicked() }
    }

    // Where it is, and the ways about.
    Row {
        id: bar
        x: 8; y: 8
        width: parent.width - 16
        spacing: 6
        Button { glyph: "arrow_back"; enabled: root.folder !== "/"; onClicked: root.up() }
        Button { label: "Home"; onClicked: root.folder = root.home }
        StyledText {
            width: bar.width - x - (chooseHere.visible ? chooseHere.width + 6 : 0) - closeButton.width - 6
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 4
            elide: Text.ElideMiddle
            textFormat: Text.PlainText
            text: root.pretty(root.folder)
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.caption
            font.weight: Font.DemiBold
        }
        Button { id: chooseHere; visible: root.mode === "folder" || root.mode === "music"; strong: true; glyph: "check"; label: root.mode === "music" ? "Add this folder" : "Choose this folder"; onClicked: root.picked(root.folder) }
        Button { id: closeButton; glyph: "close"; onClicked: root.cancelled() }
    }

    ListView {
        id: list
        anchors.top: bar.bottom; anchors.topMargin: 6
        anchors.bottom: parent.bottom; anchors.bottomMargin: 6
        x: 6
        width: parent.width - 12
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 650
        maximumFlickVelocity: 12000
        FastWheel { flickable: list }
        model: files
        delegate: Rectangle {
            id: entry
            required property string fileName
            required property string filePath
            required property bool fileIsDir
            width: list.width
            height: 34; radius: 10
            color: entryMouse.containsMouse ? theme.colors.notchHover : "transparent"
            readonly property bool picture: !fileIsDir && /\.(png|svg|jpe?g|webp|ico|bmp|gif)$/i.test(fileName)
            Glyph {
                id: entryIcon
                x: 10; anchors.verticalCenter: parent.verticalCenter
                visible: !thumb.visible
                code: entry.fileIsDir ? "folder" : root.mode !== "music" && root.mode !== "sound" ? "draft" : root.taken.includes(entry.filePath) ? "check" : "music_note"
                size: 17
                color: entry.fileIsDir ? theme.colors.accent : theme.colors.secondaryText
            }
            Image {
                id: thumb
                x: 8; anchors.verticalCenter: parent.verticalCenter
                width: 22; height: 22
                visible: entry.picture && status === Image.Ready
                source: entry.picture ? "file://" + entry.filePath : ""
                sourceSize: Qt.size(44, 44)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
            }
            StyledText {
                x: 40; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 30
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: entry.fileName
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.caption
            }
            Glyph {
                visible: entry.fileIsDir
                anchors.right: parent.right; anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                code: "chevron_right"; size: 12; color: theme.colors.secondaryText
            }
            MouseArea {
                id: entryMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                // A folder opens; a file is the one picked.
                onClicked: {
                    if (entry.fileIsDir) { root.folder = entry.filePath; return }
                    if (root.taken.includes(entry.filePath)) return
                    if (root.mode === "music") root.taken = root.taken.concat([entry.filePath])
                    root.picked(entry.filePath)
                }
            }
        }
        StyledText {
            visible: list.count === 0 && files.status === FolderListModel.Ready
            anchors.centerIn: parent
            text: root.mode === "folder" ? "No folders in here" : root.mode === "picture" ? "No pictures in here" : root.mode === "music" || root.mode === "sound" ? "No music in here" : "Nothing in here"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.caption
        }
    }
}
