pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// The pill: current media (when there is a player), the clock and workspaces.
Item {
    id: root
    // Its text follows the Font card in Look.
    readonly property bool eidosTopFont: true
    property var player: null
    property int pending: 0
    property bool bell: true   // the bar can hide the bell on its own
    // The timer or the stopwatch, so its progress shows while it runs.
    // When both are going, the countdown wins: it is the one that ends.
    property var keeper: null
    signal timerClicked()
    signal jobsClicked()
    readonly property bool timerShown: showTimer || timerBox.width > 0
    readonly property bool timerActive: keeper !== null && keeper.timerStarted && !keeper.timerDone
    readonly property bool watchActive: keeper !== null && keeper.watchElapsed > 0
    readonly property bool chipIsWatch: !timerActive && watchActive
    readonly property bool showTimer: (part === "" || part === "timer") && (timerActive || watchActive)
    property date now: new Date()
    required property var workspaces
    required property var prefs
    required property var microphone
    // The spread-out bar uses this in pieces: "media" in the middle, "timer" beside the clock, "mic"
    // (the microphone pill) beside it, "status" (waiting notifications) on the right. Empty means everything.
    property string part: ""
    readonly property bool showPrivacy: (part === "" || part === "mic") && prefs.values.privacyDots
    readonly property var job: (part === "" || part === "mic") && prefs.values.liveActivities ? microphone.activity.current : null
    readonly property var meeting: part === "" || part === "mic" ? microphone.meetings.current : null
    readonly property bool showMedia: part !== "status" && part !== "timer" && part !== "mic" && prefs.values.media && player !== null
    readonly property bool showClock: part === "" && prefs.values.clock
    readonly property bool showWorkspaces: part === "" && prefs.values.workspaces && workspaces.desktops.length > 1
    // Hovering a control must not expand the island, or it would move away.
    readonly property bool overControls: micHover.hovered || cameraPill.hovered || screenPill.hovered || jobHover.hovered || meetingHover.hovered || timerHover.hovered || mediaHover.hovered || workspaceHover.hovered
    // For the player's hover card: the whole player, or only artwork and title.
    readonly property bool overMedia: mediaHover.hovered
    readonly property bool overTrack: artHover.hovered || titleHover.hovered
    // The live activity pill: hovering it opens the same list a click does.
    readonly property bool overJob: jobHover.hovered
    readonly property var jobItem: jobPill
    readonly property Item mediaItem: mediaRow
    // Nothing to show in it right now.
    readonly property bool empty: row.implicitWidth === 0
    // The bell with how many are waiting. Worked out here, not from the
    // layout: a hidden row is not laid out, so `empty` would not notice.
    readonly property bool showBell: part !== "media" && part !== "timer" && pending > 0 && prefs.values.notifications && bell
    implicitWidth: row.implicitWidth + (showMedia ? theme.spacing.md : theme.spacing.lg) * 2
    Theme { id: theme }

    component MediaButton: IconButton {
        implicitWidth: 24
        implicitHeight: 24
        iconSize: 15
        color: hovered ? theme.colors.notchHover : "transparent"
        anchors.verticalCenter: parent.verticalCenter
    }

    // A coloured dot and the app's name. Click to go to the app.
    component PrivacyPill: Rectangle {
        id: pill
        property string app: ""
        property string what: ""
        property color tint
        readonly property bool hovered: pillHover.hovered
        visible: root.showPrivacy && app !== ""
        anchors.verticalCenter: parent.verticalCenter
        width: pillRow.width + 18
        height: 26
        radius: 13
        color: Qt.alpha(tint, hovered ? 0.34 : 0.22)
        HoverHandler { id: pillHover }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.microphone.raise(pill.app, pill.app) }
        Row {
            id: pillRow
            anchors.centerIn: parent
            spacing: 6
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 3.5; color: pill.tint }
            StyledText { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 90); elide: Text.ElideRight; textFormat: Text.PlainText; text: pill.app; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: pill.what; color: pill.tint; font.pixelSize: theme.typography.caption }
        }
    }

    Row {
        id: row
        anchors.centerIn: parent
        height: parent.height
        spacing: theme.spacing.md

        // An app is using the microphone: click the name to go to it.
        Rectangle {
            visible: (root.part === "" || root.part === "mic") && root.microphone.indicate
            anchors.verticalCenter: parent.verticalCenter
            width: micRow.width + 4
            height: 26
            radius: 13
            // Look > Microphone chip colour: a shade up from the bar by default.
            readonly property string picked: String(root.prefs.values.micChipColor || "")
            readonly property color base: picked === "" ? theme.colors.lift("#25252B") : picked === "wallpaper" ? Accent.darkTint : picked
            color: Qt.rgba(base.r, base.g, base.b, (1 - Accent.backgroundTransparency) * (1 - (root.prefs.values.micChipTransparency || 0)))
            HoverHandler { id: micHover }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.microphone.open() }
            Row {
                id: micRow
                anchors.verticalCenter: parent.verticalCenter
                x: 2
                height: 22
                spacing: 6
                leftPadding: 8
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 3.5; color: root.microphone.muted ? "#e5484d" : theme.colors.accent }
                StyledText { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 110); elide: Text.ElideRight; textFormat: Text.PlainText; text: root.microphone.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: root.microphone.muted ? "muted" : "mic on"; color: root.microphone.muted ? "#e5484d" : theme.colors.accent; font.pixelSize: theme.typography.caption }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: 22; implicitHeight: 22
                    iconSize: 13
                    code: root.microphone.muted ? "mic_off" : "mic"
                    color: root.microphone.muted ? "#e5484d" : hovered ? theme.colors.notchHover : "transparent"
                    onClicked: root.microphone.toggleMute()
                }
                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: 22; implicitHeight: 22
                    iconSize: 12
                    code: "close"
                    color: hovered ? theme.colors.notchHover : "transparent"
                    onClicked: root.microphone.hide()
                }
            }
        }

        PrivacyPill { id: cameraPill; app: root.microphone.privacy.camera; what: "camera"; tint: "#30d158" }
        // A screen recording: click it to stop.
        Rectangle {
            visible: (root.part === "" || root.part === "mic") && root.microphone.recorder.recording
            anchors.verticalCenter: parent.verticalCenter
            width: recRow.width + 18
            height: 26
            radius: 13
            color: Qt.alpha("#e5484d", recHover.hovered ? 0.34 : 0.22)
            HoverHandler { id: recHover }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.microphone.recorder.stop() }
            Row {
                id: recRow
                anchors.centerIn: parent
                spacing: 6
                Rectangle {
                    id: recDot
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7; height: 7; radius: 3.5
                    color: "#e5484d"
                    SequentialAnimation on opacity {
                        running: root.microphone.recorder.recording && !Motion.reduced
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.35; duration: 700 }
                        NumberAnimation { to: 1; duration: 700 }
                    }
                }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: root.microphone.recorder.clock }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: recHover.hovered ? "stop" : "recording"; color: "#e5484d"; font.pixelSize: theme.typography.caption }
            }
        }
        PrivacyPill { id: screenPill; app: root.microphone.privacy.screen; what: "sees screen"; tint: "#bf5af2" }

        // A meeting about to start.
        Rectangle {
            visible: root.meeting !== null
            anchors.verticalCenter: parent.verticalCenter
            width: meetingRow.width + 14
            height: 26
            radius: 13
            color: Qt.alpha("#ff9f0a", 0.22)
            HoverHandler { id: meetingHover }
            Row {
                id: meetingRow
                x: 9
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                StyledText { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 130); elide: Text.ElideRight; textFormat: Text.PlainText; text: root.meeting ? root.meeting.title : ""; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: root.microphone.meetings.when; color: "#ff9f0a"; font.pixelSize: theme.typography.caption }
                Rectangle {
                    visible: root.meeting !== null && root.meeting.link !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: joinText.implicitWidth + 16
                    height: 20
                    radius: 10
                    color: "#30d158"
                    StyledText { id: joinText; anchors.centerIn: parent; text: "Join"; color: "#06210d"; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.microphone.meetings.join() }
                }
                IconButton { anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; code: "close"; iconSize: 12; onClicked: root.microphone.meetings.dismiss() }
            }
        }

        // Background work. A click shows it; a right click puts it away.
        Rectangle {
            id: jobPill
            readonly property color tint: !root.job || root.job.state === "running" ? "#0a84ff" : root.job.state === "done" ? "#30d158" : "#ff453a"
            visible: root.job !== null
            anchors.verticalCenter: parent.verticalCenter
            width: jobRow.width + 18
            height: 26
            radius: 13
            color: Qt.alpha(tint, jobHover.hovered ? 0.34 : 0.22)
            HoverHandler { id: jobHover }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: event => event.button === Qt.RightButton ? root.microphone.activity.hide(root.job.key) : root.jobsClicked()
            }
            Row {
                id: jobRow
                anchors.centerIn: parent
                spacing: 6
                Rectangle {
                    id: jobDot
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7; height: 7; radius: 3.5
                    color: jobPill.tint
                    SequentialAnimation on opacity {
                        running: root.job !== null && root.job.state === "running" && !Motion.reduced
                        loops: Animation.Infinite
                        onRunningChanged: if (!running) jobDot.opacity = 1
                        NumberAnimation { to: 0.25; duration: 700 }
                        NumberAnimation { to: 1; duration: 700 }
                    }
                }
                StyledText { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 120); elide: Text.ElideMiddle; textFormat: Text.PlainText; text: root.job ? root.job.name : ""; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    color: jobPill.tint
                    font.pixelSize: theme.typography.caption
                    text: {
                        const job = root.job
                        if (!job) return ""
                        if (job.state !== "running") return job.state === "done" ? "Done" : "Failed"
                        if (job.detail !== "") return job.detail
                        const s = Math.max(0, Math.floor((root.microphone.activity.now - job.since) / 1000))
                        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
                    }
                }
                StyledText { anchors.verticalCenter: parent.verticalCenter; visible: root.microphone.activity.shown.length > 1; text: "+" + (root.microphone.activity.shown.length - 1); color: theme.colors.primaryText; font.pixelSize: theme.typography.caption }
            }
        }

        // A timer is counting down: a ring around its icon and the time left.
        // A stopwatch: the time so far, and a ring that fills once a minute.
        // It grows in and out instead of popping.
        Item {
            id: timerBox
            visible: root.showTimer || width > 0
            anchors.verticalCenter: parent.verticalCenter
            height: 26
            width: root.showTimer ? timerPill.width : 0
            opacity: root.showTimer ? 1 : 0
            clip: true
            Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Rectangle {
                id: timerPill
                width: timerRow.width + 18
                height: 26
                radius: 13
                color: timerHover.hovered ? theme.colors.notchHover : theme.colors.notchRaised
                HoverHandler { id: timerHover }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.timerClicked() }
                Row {
                    id: timerRow
                    anchors.centerIn: parent
                    spacing: 6
                    opacity: root.keeper && (root.chipIsWatch ? root.keeper.watchRunning : root.keeper.timerRunning) ? 1 : 0.6
                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18; height: 18
                        Canvas {
                            id: ring
                            anchors.fill: parent
                            readonly property real fraction: !root.keeper ? 0
                                : root.chipIsWatch ? (root.keeper.watchElapsed % 60000) / 60000
                                : Math.min(1, root.keeper.timerLeft / Math.max(1, root.keeper.timerSet))
                            readonly property color tint: theme.colors.accent
                            onFractionChanged: requestPaint()
                            onTintChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d")
                                c.reset()
                                c.lineWidth = 2
                                c.lineCap = "round"
                                c.strokeStyle = Qt.rgba(1, 1, 1, 0.14)
                                c.beginPath(); c.arc(9, 9, 7.5, 0, Math.PI * 2); c.stroke()
                                c.strokeStyle = tint
                                c.beginPath(); c.arc(9, 9, 7.5, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * fraction); c.stroke()
                            }
                        }
                        Glyph { anchors.centerIn: parent; code: root.chipIsWatch ? "schedule" : "timer"; size: 9; color: theme.colors.primaryText }
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: !root.keeper ? "" : root.chipIsWatch ? root.keeper.clock(root.keeper.watchElapsed, false) : root.keeper.clock(root.keeper.timerLeft, true)
                        color: theme.colors.primaryText
                        font.pixelSize: theme.typography.caption
                        font.weight: Font.DemiBold
                        font.features: { "tnum": 1 }
                    }
                }
            }
        }

        Row {
            id: mediaRow
            visible: root.showMedia
            height: parent.height
            spacing: theme.spacing.xs

            HoverHandler { id: mediaHover }

            Item {
                id: art
                // The bar is drawn scaled (Top bar size), but a ClippingRectangle
                // is painted to a picture of its own size first, and stretching
                // that looks bad. So it is laid out at the size it ends up on
                // screen and brought back down here, which cancels the stretch.
                readonly property real drawn: Math.max(0.8, Math.min(1.6, Number(root.prefs.values.topScale) || 1))
                anchors.verticalCenter: parent.verticalCenter
                width: 22; height: 22
                HoverHandler { id: artHover }
                ClippingRectangle {
                    width: parent.width * art.drawn; height: width
                    scale: 1 / art.drawn
                    transformOrigin: Item.TopLeft
                    radius: 6 * art.drawn
                    color: theme.colors.notchRaised
                    Glyph { anchors.centerIn: parent; code: "music_note"; size: 13 * art.drawn }
                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        // Shrunk smoothly while loading: big artwork drawn straight to this size looks jagged.
                        sourceSize: Qt.size(width * Screen.devicePixelRatio, width * Screen.devicePixelRatio)
                        mipmap: true
                        asynchronous: true
                        source: root.player ? root.player.trackArtUrl : ""
                    }
                }
            }
            StyledText {
                visible: root.prefs.values.mediaTitle
                anchors.verticalCenter: parent.verticalCenter
                leftPadding: theme.spacing.xs
                rightPadding: theme.spacing.xs
                width: Math.min(implicitWidth, 150)
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.player ? root.player.trackTitle || root.player.identity : ""
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.caption
                HoverHandler { id: titleHover }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.player && root.player.canRaise) root.player.raise()
                }
            }
            MediaButton { visible: root.prefs.values.mediaButtons; code: "skip_previous"; opacity: root.player && root.player.canGoPrevious ? 1 : 0.3; onClicked: if (root.player && root.player.canGoPrevious) root.player.previous() }
            MediaButton { visible: root.prefs.values.mediaButtons; code: root.player && root.player.isPlaying ? "pause" : "play_arrow"; onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying() }
            MediaButton { visible: root.prefs.values.mediaButtons; code: "skip_next"; opacity: root.player && root.player.canGoNext ? 1 : 0.3; onClicked: if (root.player && root.player.canGoNext) root.player.next() }
        }

        Rectangle {
            visible: root.showMedia && (root.showClock || root.showWorkspaces)
            anchors.verticalCenter: parent.verticalCenter
            width: 1; height: 14
            color: theme.colors.notchHover
        }

        StyledText {
            visible: root.showClock
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatTime(root.now, root.prefs.timeFormat)
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.body
            font.weight: Font.DemiBold
        }

        Rectangle {
            visible: root.showClock && root.showWorkspaces
            anchors.verticalCenter: parent.verticalCenter
            width: 1; height: 14
            color: theme.colors.notchHover
        }

        // Something is waiting in the notification list.
        Row {
            visible: root.showBell
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: root.prefs.values.focus ? "notifications_off" : "notifications"; size: 13; color: theme.colors.accent }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: root.pending; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption }
        }

        Item {
            id: dots
            visible: root.showWorkspaces
            width: workspaceDots.width
            height: parent.height
            HoverHandler { id: workspaceHover }
            WorkspaceDots { id: workspaceDots; anchors.verticalCenter: parent.verticalCenter; workspaces: root.workspaces }
        }
    }
}
