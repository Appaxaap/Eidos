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
    Theme { id: theme; host: root }

    // "timer" or "stopwatch"
    property string tab: "timer"
    readonly property bool isTimer: tab === "timer"
    readonly property bool ringing: isTimer && keeper.ringing
    readonly property bool running: isTimer ? keeper.timerRunning : keeper.watchRunning
    readonly property bool started: isTimer ? keeper.timerStarted : keeper.watchElapsed > 0

    // Opens on the stopwatch when only the stopwatch is going.
    function reset() {
        if (keeper.ringing) tab = "timer"
        else if (!keeper.timerStarted && keeper.watchElapsed > 0) tab = "stopwatch"
        forceActiveFocus()
    }
    // Clicking the time lets a length be typed: 22 is 22 minutes, 0:30 is 30
    // seconds, 1:45 is an hour and 45 minutes, 1:05:30 has seconds too, and
    // 30s, 10m, 2h or 1h30m say it outright.
    property bool editing: false
    readonly property bool typing: editing
    function parseLength(text) {
        const t = String(text).trim().toLowerCase().replace(/\s+/g, "")
        if (t === "") return -1
        if (/^\d+(\.\d+)?$/.test(t)) return Math.round(parseFloat(t) * 60000)
        const units = t.match(/^(?:(\d+(?:\.\d+)?)h)?(?:(\d+(?:\.\d+)?)m(?:in)?)?(?:(\d+(?:\.\d+)?)s(?:ec)?)?$/)
        if (units && (units[1] || units[2] || units[3]))
            return Math.round((Number(units[1] || 0) * 3600 + Number(units[2] || 0) * 60 + Number(units[3] || 0)) * 1000)
        const parts = t.split(":")
        if (parts.length < 2 || parts.length > 3 || parts.some(p => !/^\d+$/.test(p))) return -1
        const n = parts.map(Number)
        if (n.length === 3) return (n[0] * 3600 + n[1] * 60 + n[2]) * 1000
        // A leading 0 means minutes and seconds; otherwise hours and minutes.
        return /^0+$/.test(parts[0]) ? n[1] * 1000 : (n[0] * 3600 + n[1] * 60) * 1000
    }
    function startEditing() {
        if (!isTimer || keeper.timerStarted) return
        entry.text = ""
        editing = true
        entry.forceActiveFocus()
    }
    function finishEditing(keep) {
        if (!editing) return
        const ms = keep ? parseLength(entry.text) : -1
        editing = false
        if (ms > 0) keeper.timerPick(Math.max(1000, Math.min(99 * 3600000, ms)))
        root.forceActiveFocus()
    }
    onTabChanged: finishEditing(false)
    // Any key stops the alarm.
    function toggle() { if (ringing) keeper.silence(); else if (isTimer) keeper.timerToggle(); else keeper.watchToggle() }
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
        RingingBell { visible: root.ringing; ringing: visible; size: 30; color: theme.colors.accent; anchors.left: parent.left; anchors.leftMargin: theme.spacing.lg; anchors.verticalCenter: parent.verticalCenter }
        RingingBell { visible: root.ringing; ringing: visible; size: 30; color: theme.colors.accent; anchors.right: parent.right; anchors.rightMargin: theme.spacing.lg; anchors.verticalCenter: parent.verticalCenter }
        IconButton {
            visible: root.isTimer && !root.keeper.timerStarted
            anchors.left: parent.left; anchors.leftMargin: theme.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 36; implicitHeight: 36
            code: "remove"
            onClicked: root.keeper.timerAdjust(-60000)
        }
        StyledText {
            id: shown
            visible: !root.editing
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
            SequentialAnimation on scale {
                running: root.ringing && !Motion.reduced
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { to: 1.08; duration: 260; easing.type: Easing.OutCubic }
                NumberAnimation { to: 1; duration: 540; easing.type: Easing.InOutCubic }
            }
            // Click the time to type one.
            MouseArea {
                anchors.fill: parent
                anchors.margins: -8
                enabled: root.isTimer && !root.keeper.timerStarted
                hoverEnabled: true
                cursorShape: enabled ? Qt.IBeamCursor : Qt.ArrowCursor
                onClicked: root.startEditing()
            }
        }
        // The box to type a length in, where the time was.
        Rectangle {
            visible: root.editing
            anchors.centerIn: parent
            width: 220; height: 64; radius: 20
            color: theme.colors.notchRaised
            border.width: 2
            border.color: root.parseLength(entry.text) > 0 || entry.text === "" ? theme.colors.accent : theme.colors.secondaryText
            TextInput {
                id: entry
                anchors.fill: parent
                anchors.margins: 8
                horizontalAlignment: TextInput.AlignHCenter
                verticalAlignment: TextInput.AlignVCenter
                color: theme.colors.primaryText
                selectionColor: theme.colors.accent
                font.pixelSize: 40
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
                maximumLength: 12
                validator: RegularExpressionValidator { regularExpression: /[0-9:.hmsinec ]*/ }
                onAccepted: root.finishEditing(true)
                onActiveFocusChanged: if (!activeFocus && root.editing) root.finishEditing(true)
                Keys.onEscapePressed: event => { root.finishEditing(false); event.accepted = true }
                StyledText {
                    anchors.centerIn: parent
                    visible: entry.text === ""
                    text: "mm or h:mm"
                    color: theme.colors.secondaryText
                    font.pixelSize: 22
                }
            }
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
        // While typing: how to write a length, and what the box will be.
        StyledText {
            visible: root.editing
            anchors.centerIn: parent
            text: {
                const ms = root.parseLength(entry.text)
                if (entry.text === "") return "22 = 22 min · 0:30 = 30 sec · 1:45 = 1 h 45 min"
                return ms > 0 ? "Enter to set " + root.keeper.clock(ms, true) : "Try 22, 0:30, 1:45 or 1h30m"
            }
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.caption
        }
        Row {
            visible: root.isTimer && !root.keeper.timerStarted && !root.editing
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

    // While it rings: one button that can not be missed.
    Rectangle {
        visible: root.ringing
        anchors.horizontalCenter: parent.horizontalCenter
        width: 252; height: 46; radius: 23
        color: stopMouse.containsMouse ? Qt.lighter(Accent.color, 1.15) : Accent.color
        scale: stopMouse.pressed ? 0.95 : 1
        Behavior on scale { NumberAnimation { duration: 120 } }
        Row {
            anchors.centerIn: parent
            spacing: 8
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: "stop"; size: 20; color: theme.colors.background }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Stop"; color: theme.colors.background; font.pixelSize: theme.typography.bodyLarge; font.weight: Font.Bold }
        }
        MouseArea { id: stopMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.keeper.silence() }
    }
    // Reset on the left, start and pause on the right.
    Row {
        visible: !root.ringing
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
