pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../ui"
import "../../ui/components"

// Settings: what a timer sounds like when it is up. A click chooses and plays
// one. Your own are copied, so moving or deleting the file later does no harm.
Rectangle {
    id: root
    required property var prefs
    required property var notifications
    width: parent.width
    height: list.height + theme.spacing.md * 2
    radius: 20
    color: theme.colors.card
    Theme { id: theme; host: root }

    readonly property var own: String(prefs.values.timerOwn).split("|").filter(p => p !== "")
    readonly property var sounds: [
        { file: "timer-sunrise", label: "Sunrise" }, { file: "timer-marimba", label: "Marimba" },
        { file: "timer-lofi", label: "Lo-fi" }, { file: "timer-radar", label: "Radar" },
        { file: "timer-sonar", label: "Sonar" }, { file: "timer-arcade", label: "Arcade" },
        { file: "timer-clock", label: "Alarm clock" }, { file: "timer-bell", label: "Old bell" }
    ].concat(own.map(p => ({ file: p, label: p.split("/").pop().replace(/\.[^.]+$/, ""), own: true })))
    property bool browsing: false
    property string problem: ""

    function choose(file) { prefs.values.timerSound = file; notifications.playSound(file) }
    function forget(file) {
        if (prefs.values.timerSound === file) prefs.values.timerSound = "timer-sunrise"
        prefs.values.timerOwn = own.filter(p => p !== file).join("|")
        // Only ever the copy Eidos made.
        if (file.startsWith(adder.folder + "/")) Quickshell.execDetached(["rm", "-f", "--", file])
    }
    Process {
        id: adder
        readonly property string folder: Quickshell.statePath("sounds")
        property string source: ""
        command: [Quickshell.shellPath("scripts/timer-sound.sh"), "add", source, folder]
        stdout: StdioCollector { onStreamFinished: {
            const path = text.trim()
            if (path === "") return
            root.prefs.values.timerOwn = root.own.concat([path]).join("|")
            root.choose(path)
        } }
        stderr: StdioCollector { onStreamFinished: root.problem = text.trim() }
    }

    Column {
        id: list
        x: theme.spacing.md; y: theme.spacing.md
        width: parent.width - x * 2
        spacing: 10
        Item {
            width: parent.width; height: 20
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Sound"; color: theme.colors.accent; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
        }
        Grid {
            id: grid
            columns: Math.max(2, Math.floor(width / 190))
            width: parent.width
            spacing: 8
            Repeater {
                model: root.sounds
                Rectangle {
                    id: tile
                    required property var modelData
                    readonly property bool chosen: root.prefs.values.timerSound === modelData.file
                    width: (grid.width - grid.spacing * (grid.columns - 1)) / grid.columns
                    height: 46; radius: 16
                    color: chosen ? Qt.alpha(theme.colors.accent, 0.2) : mouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                    border.width: chosen ? 1.5 : 0
                    border.color: theme.colors.accent
                    scale: mouse.pressed ? theme.animation.pressScale : 1
                    Behavior on color { ColorAnimation { duration: theme.animation.fast } }
                    Behavior on scale { NumberAnimation { duration: theme.animation.press } }
                    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.choose(tile.modelData.file) }
                    Glyph { id: sign; x: 14; anchors.verticalCenter: parent.verticalCenter; code: tile.modelData.own ? "music_note" : "notifications_active"; size: 17; color: tile.chosen ? theme.colors.accent : theme.colors.secondaryText }
                    StyledText {
                        x: 40; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - (tile.modelData.own ? 38 : 12)
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: tile.modelData.label
                        color: theme.colors.primaryText
                        font.pixelSize: theme.typography.status
                        font.weight: tile.chosen ? Font.DemiBold : Font.Normal
                    }
                    IconButton {
                        visible: !!tile.modelData.own
                        anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: 26; implicitHeight: 26; iconSize: 14
                        code: "close"
                        onClicked: root.forget(tile.modelData.file)
                    }
                }
            }
            Rectangle {
                width: (grid.width - grid.spacing * (grid.columns - 1)) / grid.columns
                height: 46; radius: 16
                color: "transparent"
                border.width: 1.5
                border.color: addMouse.containsMouse ? theme.colors.accent : theme.colors.notchHover
                Glyph { x: 14; anchors.verticalCenter: parent.verticalCenter; code: "add"; size: 17; color: theme.colors.accent }
                StyledText { x: 40; anchors.verticalCenter: parent.verticalCenter; text: adder.running ? "Adding…" : "Your own…"; color: theme.colors.primaryText; font.pixelSize: theme.typography.status }
                MouseArea { id: addMouse; anchors.fill: parent; hoverEnabled: true; enabled: !adder.running; cursorShape: Qt.PointingHandCursor; onClicked: { root.problem = ""; root.browsing = !root.browsing } }
            }
        }
        StyledText { visible: root.problem !== ""; width: parent.width; wrapMode: Text.Wrap; text: root.problem; color: "#ff6b6b"; font.pixelSize: theme.typography.caption }
        FilePicker {
            visible: root.browsing
            width: parent.width
            mode: "sound"
            onPicked: path => { root.browsing = false; adder.source = path; adder.running = true }
            onCancelled: root.browsing = false
        }
    }
}
