pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../ui"
import "../../ui/components"

// Settings > Backup: back up what you chose (settings, pictures, colours, the
// music player's list, playlists) into Eidos's backups folder, named by date;
// and put one back. Eidos itself is never in it.
// The work is done by scripts/backup.sh.
Column {
    id: root
    required property var prefs
    spacing: theme.spacing.md
    Theme { id: theme; host: root }

    readonly property string script: Quickshell.shellPath("scripts/backup.sh")
    readonly property string stateFolder: Quickshell.statePath("")
    readonly property string folder: Quickshell.shellPath("backups")
    property var backups: []          // [{ path, name, bytes, time }], newest first
    property string confirming: ""    // the backup whose Restore or Delete was clicked once
    property string confirmWhat: ""   // "restore" or "delete"
    property string message: ""

    function refresh() { lister.running = true }
    Component.onCompleted: refresh()
    onVisibleChanged: if (visible) refresh()

    function size(bytes) {
        return bytes >= 1048576 ? (bytes / 1048576).toFixed(1) + " MB" : Math.max(1, Math.round(bytes / 1024)) + " KB"
    }
    // "Eidos backup 2026-12-24 03-41-40 - before restore.tar.gz": the date, and any note.
    function describe(b) {
        const when = new Date(b.time * 1000)
        const note = (b.name.match(/ - (.+)\.tar\.gz$/) || [])[1] || ""
        return { when: Qt.formatDateTime(when, "ddd d MMMM yyyy · " + root.prefs.timeFormat), note: note }
    }

    Process {
        id: lister
        command: [root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.backups = text.split("\n").filter(l => l.includes("|")).map(l => {
                    const p = l.split("|")
                    return { path: p[0], name: p[0].split("/").pop(), bytes: Number(p[1]), time: Number(p[2]) }
                }).sort((a, b) => b.time - a.time)
            }
        }
    }
    Process {
        id: maker
        command: [root.script, "create", root.stateFolder]
        stdout: StdioCollector { onStreamFinished: root.message = text.trim() !== "" ? "Backed up: " + text.trim().split("/").pop() : "" }
        stderr: StdioCollector { onStreamFinished: if (text.trim() !== "") root.message = "Could not back up: " + text.trim() }
        onExited: code => {
            if (code === 0) root.prefs.values.lastBackup = new Date().toISOString()
            root.refresh()
        }
    }
    Process {
        id: deleter
        onExited: root.refresh()
    }
    // Restore runs on its own, outside Eidos: it restarts Eidos at the end.
    function restore(b) {
        message = "Restoring… Eidos restarts in a moment."
        Quickshell.execDetached(["systemd-run", "--user", "--collect", "--quiet", "--", root.script, "restore", root.stateFolder, b.path])
    }
    function ask(b, what) {
        if (confirming === b.path && confirmWhat === what) {
            confirming = ""
            if (what === "restore") restore(b)
            else { deleter.command = [root.script, "delete", b.path]; deleter.running = true; message = "" }
            return
        }
        confirming = b.path; confirmWhat = what
        settle.restart()
    }
    Timer { id: settle; interval: 4000; onTriggered: root.confirming = "" }

    component Chip: Rectangle {
        id: chip
        property string label: ""
        property string glyph: ""
        property bool strong: false
        property bool warn: false
        signal clicked()
        width: chipRow.implicitWidth + 24; height: 32; radius: 16
        color: strong || warn ? theme.colors.accent : chipMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
        opacity: enabled ? 1 : 0.4
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6
            Glyph { visible: chip.glyph !== ""; anchors.verticalCenter: parent.verticalCenter; code: chip.glyph; size: 15; color: chip.strong || chip.warn ? "#17171B" : theme.colors.primaryText }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: chip.label; color: chip.strong || chip.warn ? "#17171B" : theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
        }
        MouseArea { id: chipMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.clicked() }
    }

    // Making one.
    Rectangle {
        width: root.width
        height: makeColumn.implicitHeight + theme.spacing.lg * 2
        radius: 20
        color: theme.colors.card
        Column {
            id: makeColumn
            x: theme.spacing.lg; y: theme.spacing.lg
            width: parent.width - x * 2
            spacing: theme.spacing.sm
            StyledText { text: "Back up your settings"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body }
            StyledText {
                width: parent.width
                wrapMode: Text.Wrap
                text: "All your settings: the dock, launcher and tile icons, folders, shortcuts, the lock screen design, colours, the music player's list, your playlists and your notes, in one file named with today's date."
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
            Item { width: 1; height: 4 }
            Row {
                spacing: theme.spacing.sm
                Chip {
                    strong: true
                    enabled: !maker.running
                    glyph: "save"
                    label: maker.running ? "Backing up…" : "Back up now"
                    onClicked: { root.message = ""; maker.running = true }
                }
                Chip {
                    glyph: "folder"
                    label: "Open the folder"
                    onClicked: Quickshell.execDetached(["sh", "-c", 'mkdir -p "$2"; exec "$0" "$1" open "$2"', Quickshell.shellPath("scripts/open-folder.sh"), String(root.prefs.values.fileManager || ""), root.folder])
                }
            }
            StyledText {
                visible: root.message !== ""
                width: parent.width
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                text: root.message
                color: theme.colors.accent
                font.pixelSize: theme.typography.caption
            }
            StyledText {
                width: parent.width
                elide: Text.ElideMiddle
                textFormat: Text.PlainText
                text: "Saved in " + root.folder.replace(Quickshell.env("HOME"), "~")
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.label
            }
        }
    }

    // The ones there are.
    Rectangle {
        width: root.width
        height: listColumn.implicitHeight + theme.spacing.lg * 2
        radius: 20
        color: theme.colors.card
        Column {
            id: listColumn
            x: theme.spacing.lg; y: theme.spacing.lg
            width: parent.width - x * 2
            spacing: theme.spacing.sm
            Item {
                width: parent.width
                height: listTitle.implicitHeight
                StyledText { id: listTitle; text: "Your backups"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body }
                StyledText {
                    anchors.right: parent.right; anchors.verticalCenter: listTitle.verticalCenter
                    text: "Never changes Eidos itself, and keeps notes written since. Now is backed up first"
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.label
                }
            }
            StyledText {
                visible: root.backups.length === 0
                topPadding: 6; bottomPadding: 6
                text: "None yet. Back up now to make the first."
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
            Repeater {
                model: root.backups
                Rectangle {
                    id: entry
                    required property var modelData
                    readonly property var info: root.describe(modelData)
                    readonly property bool asking: root.confirming === modelData.path
                    width: listColumn.width
                    height: 58; radius: 16
                    color: theme.colors.notchRaised
                    Rectangle {
                        id: entryIcon
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        width: 38; height: 38; radius: 12
                        color: theme.colors.card
                        Glyph { anchors.centerIn: parent; code: entry.info.note !== "" ? "history" : "save"; size: 19; color: theme.colors.accent }
                    }
                    Column {
                        anchors.left: entryIcon.right; anchors.leftMargin: 12
                        anchors.right: entryButtons.left; anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText { width: parent.width; elide: Text.ElideRight; text: entry.info.when; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                        StyledText {
                            width: parent.width; elide: Text.ElideRight
                            text: root.size(entry.modelData.bytes) + (entry.info.note !== "" ? " · made " + entry.info.note : "")
                            color: theme.colors.secondaryText; font.pixelSize: theme.typography.label
                        }
                    }
                    Row {
                        id: entryButtons
                        anchors.right: parent.right; anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Chip {
                            warn: entry.asking && root.confirmWhat === "restore"
                            glyph: "history"
                            label: warn ? "Click again to restore" : "Restore"
                            onClicked: root.ask(entry.modelData, "restore")
                        }
                        Chip {
                            warn: entry.asking && root.confirmWhat === "delete"
                            glyph: "delete"
                            label: warn ? "Click again to delete" : "Delete"
                            onClicked: root.ask(entry.modelData, "delete")
                        }
                    }
                }
            }
        }
    }
}
