pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// A countdown timer and a stopwatch. Space starts and stops, R resets,
// the arrow keys change between the two.
Column {
    id: root
    required property var keeper
    signal dismissed()
    spacing: theme.spacing.md
    Theme { id: theme }

    // "timer" or "stopwatch"
    property string tab: "timer"
    readonly property bool isTimer: tab === "timer"
    readonly property bool running: isTimer ? keeper.timerRunning : keeper.watchRunning
    readonly property bool started: isTimer ? keeper.timerStarted : keeper.watchElapsed > 0

    // Opens on the stopwatch when only the stopwatch is going.
    function reset() {
        if (!keeper.timerStarted && keeper.watchElapsed > 0) tab = "stopwatch"
        forceActiveFocus()
    }
    function toggle() { if (isTimer) keeper.timerToggle(); else keeper.watchToggle() }
    function clear() { if (isTimer) keeper.timerReset(); else keeper.watchReset() }
    Keys.onSpacePressed: toggle()
    Keys.onReturnPressed: toggle()
    Keys.onEnterPressed: toggle()
    Keys.onLeftPressed: tab = "timer"
    Keys.onRightPressed: tab = "stopwatch"
    Keys.onPressed: event => {
        if (event.key === Qt.Key_R) { clear(); event.accepted = true }
        else if (isTimer && (event.key === Qt.Key_Up || event.key === Qt.Key_Plus)) { keeper.timerAdjust(60000); event.accepted = true }
        else if (isTimer && (event.key === Qt.Key_Down || event.key === Qt.Key_Minus)) { keeper.timerAdjust(-60000); event.accepted = true }
    }

    // Timer | Stopwatch
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: 230; height: 36; radius: 18
        color: theme.colors.notchRaised
        Rectangle {
            width: 112; height: 32; radius: 16
            y: 2
            x: root.isTimer ? 2 : 116
            color: theme.colors.notchHover
            Behavior on x { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
        }
        Row {
            anchors.fill: parent
            anchors.margins: 2
            spacing: 4
            Repeater {
                model: [["timer", "Timer", "timer"], ["stopwatch", "Stopwatch", "schedule"]]
                Item {
                    required property var modelData
                    width: 112; height: 32
                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Glyph { anchors.verticalCenter: parent.verticalCenter; code: modelData[2]; size: 15; color: root.tab === modelData[0] ? theme.colors.primaryText : theme.colors.secondaryText }
                        StyledText { anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; font.pixelSize: theme.typography.body; font.weight: Font.Medium; color: root.tab === modelData[0] ? theme.colors.primaryText : theme.colors.secondaryText }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.tab = modelData[0] }
                }
            }
        }
    }

    // The time, with minus and plus either side while a timer is being set.
    Item {
        width: parent.width
        height: 70
        IconButton {
            visible: root.isTimer && !root.keeper.timerStarted
            anchors.left: parent.left; anchors.leftMargin: theme.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 36; implicitHeight: 36
            code: "remove"
            onClicked: root.keeper.timerAdjust(-60000)
        }
        StyledText {
            anchors.centerIn: parent
            text: root.isTimer ? root.keeper.clock(root.keeper.timerLeft, true) : root.keeper.clock(root.keeper.watchElapsed, false)
            color: root.isTimer && root.keeper.timerDone ? theme.colors.accent : theme.colors.primaryText
            font.pixelSize: 56
            font.weight: Font.Bold
            font.letterSpacing: -2
            // Digits all as wide as each other, so the time does not jitter.
            font.features: { "tnum": 1 }
            opacity: root.isTimer && root.keeper.timerStarted && !root.running && !root.keeper.timerDone ? 0.55 : 1
            Behavior on opacity { NumberAnimation { duration: theme.animation.fast } }
        }
        StyledText {
            visible: !root.isTimer
            anchors.left: parent.horizontalCenter; anchors.leftMargin: root.keeper.watchElapsed >= 3600000 ? 112 : 78
            y: 36
            text: "." + String(Math.floor(root.keeper.watchElapsed % 1000 / 10)).padStart(2, "0")
            color: theme.colors.secondaryText
            font.pixelSize: 20
            font.weight: Font.Medium
            font.features: { "tnum": 1 }
        }
        IconButton {
            visible: root.isTimer && !root.keeper.timerStarted
            anchors.right: parent.right; anchors.rightMargin: theme.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 36; implicitHeight: 36
            code: "add"
            onClicked: root.keeper.timerAdjust(60000)
        }
    }

    // Quick lengths, or how far the countdown has got.
    Item {
        width: parent.width
        height: 34
        Row {
            visible: root.isTimer && !root.keeper.timerStarted
            anchors.centerIn: parent
            spacing: theme.spacing.sm
            Repeater {
                model: [1, 5, 10, 15, 30]
                Rectangle {
                    required property int modelData
                    readonly property bool chosen: root.keeper.timerSet === modelData * 60000
                    width: 52; height: 32; radius: 16
                    color: chosen ? theme.colors.accent : chipMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                    Behavior on color { ColorAnimation { duration: theme.animation.fast } }
                    StyledText { anchors.centerIn: parent; text: modelData + "m"; font.pixelSize: theme.typography.body; font.weight: Font.Medium; color: parent.chosen ? theme.colors.background : theme.colors.primaryText }
                    MouseArea { id: chipMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.keeper.timerPick(modelData * 60000) }
                }
            }
        }
        Rectangle {
            visible: root.isTimer && root.keeper.timerStarted && !root.keeper.timerDone
            anchors.centerIn: parent
            width: 240; height: 6; radius: 3
            color: theme.colors.notchRaised
            Rectangle {
                height: parent.height; radius: 3
                width: parent.width * Math.min(1, root.keeper.timerLeft / root.keeper.timerSet)
                color: theme.colors.accent
            }
        }
        StyledText {
            visible: root.isTimer && root.keeper.timerDone && !root.keeper.timerRunning
            anchors.centerIn: parent
            text: "Time is up"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.body
        }
        StyledText {
            visible: !root.isTimer
            anchors.centerIn: parent
            text: root.keeper.watchRunning ? "Running" : root.keeper.watchElapsed > 0 ? "Stopped" : "Press start"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.body
        }
    }

    // Reset on the left, start and pause on the right.
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: theme.spacing.md
        Rectangle {
            width: 120; height: 46; radius: 23
            opacity: root.started ? 1 : 0.4
            color: resetMouse.containsMouse && root.started ? theme.colors.notchHover : theme.colors.notchRaised
            scale: resetMouse.pressed ? 0.95 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            Behavior on opacity { NumberAnimation { duration: theme.animation.fast } }
            StyledText { anchors.centerIn: parent; text: "Reset"; color: theme.colors.primaryText; font.pixelSize: theme.typography.bodyLarge; font.weight: Font.Medium }
            MouseArea { id: resetMouse; anchors.fill: parent; hoverEnabled: true; enabled: root.started; cursorShape: Qt.PointingHandCursor; onClicked: root.clear() }
        }
        Rectangle {
            width: 120; height: 46; radius: 23
            color: goMouse.containsMouse ? Qt.lighter(Accent.color, 1.15) : Accent.color
            scale: goMouse.pressed ? 0.95 : 1
            Behavior on scale { NumberAnimation { duration: 120 } }
            StyledText {
                anchors.centerIn: parent
                text: root.running ? "Pause" : root.isTimer && root.keeper.timerDone ? "Again" : root.started ? "Resume" : "Start"
                color: theme.colors.background
                font.pixelSize: theme.typography.bodyLarge
                font.weight: Font.Medium
            }
            MouseArea { id: goMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.toggle() }
        }
    }
}
