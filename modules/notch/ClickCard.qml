pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// Settings: what a click on the bar, notch or island opens while keys are held.
// A row unfolds into everything it can open.
Rectangle {
    id: root
    required property var prefs
    property string unfolded: ""
    readonly property var combos: [["clickCtrl", "Ctrl + click"], ["clickShift", "Shift + click"], ["clickAlt", "Alt + click"],
        ["clickCtrlShift", "Ctrl + Shift + click"], ["clickCtrlAlt", "Ctrl + Alt + click"], ["clickShiftAlt", "Shift + Alt + click"]]
    readonly property var actions: [["", "Nothing"], ["music", "Music player"], ["equalizer", "Equalizer"], ["usage", "PC usage"], ["tasks", "Running apps"], ["terminal", "Console"],
        ["launcher", "App menu"], ["controls", "Quick settings"], ["clipboard", "Things you copied"], ["emoji", "Emoji"], ["calculator", "Calculator"], ["timer", "Timer"], ["notes", "Notes"],
        ["calendar", "Calendar"], ["sound", "Sound"], ["wallpaper", "Wallpaper"], ["screenshot", "Take a screenshot"], ["settings", "These settings"], ["power", "Shut down, restart, sleep"]]
    function nameOf(id) { return actions.find(a => a[0] === id)?.[1] ?? "Nothing" }
    // The combinations that open this, in words: for the page about it.
    function wordsFor(id) { return id === "" ? "" : combos.filter(c => prefs.values[c[0]] === id).map(c => c[1]).join(" or ") }
    width: parent.width
    height: list.height + theme.spacing.md * 2
    radius: 20
    color: theme.colors.card
    Theme { id: theme; host: root }
    Column {
        id: list
        x: theme.spacing.md; y: theme.spacing.md
        width: parent.width - x * 2
        spacing: 2
        StyledText { text: "Click the top of the screen while holding a key"; color: theme.colors.accent; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
        StyledText { width: parent.width; wrapMode: Text.Wrap; bottomPadding: 4; text: "On the bar, notch or island. A click without a key works as always"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
        Repeater {
            model: root.combos
            Column {
                id: combo
                required property var modelData
                readonly property string key: modelData[0]
                readonly property string value: root.prefs.values[key] || ""
                readonly property bool open: root.unfolded === key
                width: list.width
                Rectangle {
                    width: parent.width; height: 34; radius: 10
                    color: rowMouse.containsMouse ? theme.colors.notchHover : "transparent"
                    StyledText { x: 10; anchors.verticalCenter: parent.verticalCenter; text: combo.modelData[1]; color: theme.colors.primaryText; font.pixelSize: theme.typography.status }
                    Rectangle {
                        anchors.right: parent.right; anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: inside.width + 22; height: 26; radius: 13
                        color: theme.colors.notchRaised
                        border.width: 1
                        border.color: combo.open ? theme.colors.accent : "transparent"
                        Row {
                            id: inside
                            anchors.centerIn: parent
                            spacing: 5
                            StyledText { text: root.nameOf(combo.value); color: combo.value ? theme.colors.primaryText : theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
                            Glyph { anchors.verticalCenter: parent.verticalCenter; code: "expand_more"; size: 12; rotation: combo.open ? 180 : 0; color: theme.colors.secondaryText }
                        }
                    }
                    MouseArea { id: rowMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.unfolded = combo.open ? "" : combo.key }
                }
                Flow {
                    visible: combo.open
                    x: 10; width: parent.width - 20
                    topPadding: 6; bottomPadding: 10
                    spacing: 6
                    Repeater {
                        model: combo.open ? root.actions : []
                        MusicChip {
                            required property var modelData
                            text: modelData[1]
                            chosen: combo.value === modelData[0]
                            onClicked: { root.prefs.values[combo.key] = modelData[0]; root.unfolded = "" }
                        }
                    }
                }
            }
        }
    }
}
