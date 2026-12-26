pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// A settings card for the folder something is saved in: where it is, a button
// that opens it and one that chooses another.
Rectangle {
    id: root
    required property var prefs
    required property string key       // the setting, "" in it for the usual folder
    required property string usual     // the usual folder
    property string label: ""
    readonly property string folder: String(prefs.values[key] || "") || usual
    property bool choosing: false
    height: content.height + theme.spacing.md * 2
    radius: 20
    color: theme.colors.card
    Theme { id: theme; host: root }

    // Made first if nothing was saved in it yet.
    Process {
        id: opener
        command: ["sh", "-c", 'mkdir -p "$3"; exec "$1" "$2" open "$3"', "sh", Quickshell.shellPath("scripts/open-folder.sh"), String(root.prefs.values.fileManager || ""), root.folder]
    }

    component Pill: Rectangle {
        id: pill
        property string code
        property string label
        signal clicked()
        width: inside.width + 26; height: 34; radius: 17
        color: pillMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
        Row {
            id: inside
            anchors.centerIn: parent
            spacing: 7
            Glyph { visible: pill.code !== ""; anchors.verticalCenter: parent.verticalCenter; code: pill.code; size: 15; color: theme.colors.accent }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: pill.label; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption }
        }
        MouseArea { id: pillMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pill.clicked() }
    }

    Column {
        id: content
        x: theme.spacing.md; y: theme.spacing.md
        width: parent.width - x * 2
        spacing: theme.spacing.sm
        StyledText { text: root.label; color: theme.colors.accent; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
        StyledText {
            width: parent.width
            text: root.folder.startsWith(Quickshell.env("HOME") + "/") ? "~" + root.folder.slice(Quickshell.env("HOME").length) : root.folder
            elide: Text.ElideMiddle
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.body
        }
        Flow {
            width: parent.width
            spacing: 8
            Pill { code: "folder_open"; label: "Open folder"; onClicked: opener.running = true }
            Pill { code: "edit"; label: root.choosing ? "Cancel" : "Change"; onClicked: root.choosing = !root.choosing }
            Pill { visible: root.folder !== root.usual; code: "undo"; label: "Usual folder"; onClicked: { root.prefs.values[root.key] = ""; root.choosing = false } }
        }
        Loader {
            width: parent.width
            active: root.choosing
            visible: active
            sourceComponent: FilePicker {
                mode: "folder"
                onPicked: path => { root.prefs.values[root.key] = path === root.usual ? "" : path; root.choosing = false }
                onCancelled: root.choosing = false
            }
        }
    }
}
