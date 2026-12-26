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
    // Top bar size: everything is laid out at the size it is drawn.
    property real zoom: 1
    readonly property real eidosZoom: zoom
    property var player: null
    property int pending: 0
    property bool bell: true   // the bar can hide the bell on its own
    // The timer or the stopwatch, so its progress shows while it runs.
    // When both are going, the countdown wins: it is the one that ends.
    property var keeper: null
    signal timerClicked()
    signal jobsClicked()
    signal sourceClicked()      // a click on the cover or the title: bring up what plays
    signal musicHeld()                      // the cover, pressed for a moment: Eidos's own player
    // The console icon while one is running: at either end, or beside the clock.
    property bool consoles: false
    property bool consoleBusy: false
    signal consoleClicked()
    // And the music player's, the same.
    property bool musics: false
    signal musicClicked()
    // Edit mode: everything can be dragged to another place, also what is not
    // there at the moment. The bar does the dragging for its own pieces.
    property bool editing: false
    property bool staging: editing
    property Item ghost: null
    property bool consolesNow: consoles     // really there, not only for edit mode
    property bool musicsNow: musics
    signal editTapped()
    property bool clockClicks: false        // in the bar, a click on the clock is for the clock
    signal clockTapped()
    signal handled()
    readonly property bool timerShown: showTimer || timerBox.width > 0
    readonly property bool ringing: keeper !== null && keeper.ringing
    readonly property bool timerActive: keeper !== null && keeper.timerStarted && (!keeper.timerDone || ringing)
    readonly property bool watchActive: keeper !== null && keeper.watchElapsed > 0
    readonly property bool chipIsWatch: !timerActive && watchActive
    readonly property bool showTimer: (part === "" || part === "timer") && (timerActive || watchActive || staging)
    property date now: new Date()
    required property var workspaces
    required property var prefs
    required property var microphone
    // The spread-out bar uses this in pieces: "media" in the middle, "timer" beside the clock, "mic"
    // (the microphone pill) beside it. Empty means everything.
    property string part: ""
    readonly property bool showPrivacy: (part === "" || part === "mic") && prefs.values.privacyDots
    readonly property var job: (part === "" || part === "mic") && prefs.values.liveActivities ? microphone.activity.current : null
    readonly property var meeting: part === "" || part === "mic" ? microphone.meetings.current : null
    readonly property bool showMedia: part !== "timer" && part !== "mic" && prefs.values.media && (player !== null || staging)
    readonly property bool showClock: part === "" && prefs.values.clock
    readonly property bool showWorkspaces: part === "" && prefs.values.workspaces && workspaces.desktops.length > 1
    // Hovering a control must not expand the island, or it would move away.
    readonly property bool overControls: micHover.hovered || cameraPill.hovered || screenPill.hovered || jobHover.hovered || meetingHover.hovered || timerHover.hovered || consoleButton.hovered || musicButton.hovered || mediaHover.hovered || workspaceHover.hovered
    // For the player's hover card: the whole player, or only artwork and title.
    readonly property bool overMedia: mediaHover.hovered
    readonly property bool overTrack: artHover.hovered || titleHover.hovered
    // The live activity pill: hovering it opens the same list a click does.
    readonly property bool overJob: jobHover.hovered
    readonly property var jobItem: jobPill
    readonly property Item mediaItem: mediaRow
    // The bell with how many are waiting.
    readonly property bool showBell: part === "" && (pending > 0 || staging) && prefs.values.notifications && bell
    readonly property bool showMic: (part === "" || part === "mic") && (microphone.indicate || staging)
    // What goes on: the microphone, the camera, the screen, a meeting, background work.
    readonly property bool notesNow: microphone.indicate || meeting !== null || job !== null || (showPrivacy && (microphone.privacy.camera !== "" || microphone.privacy.screen !== ""))
    readonly property bool hasNotes: showMic || notesNow
    readonly property int inner: theme.z(12)
    readonly property bool lines: prefs.values.groupLines
    readonly property int outer: theme.z(lines ? 14 : 24)
    // A piece on the bar has no edge of its own.
    implicitWidth: plan.end + (part === "" ? theme.spacing.lg * 2 : 0)
    Theme { id: theme; host: root; zoom: root.zoom }

    component MediaButton: IconButton {
        implicitWidth: theme.z(24)
        implicitHeight: theme.z(24)
        iconSize: theme.z(15)
        color: "transparent"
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
        width: pillRow.width + theme.z(18)
        height: theme.z(26)
        radius: height / 2
        color: Qt.alpha(tint, hovered ? 0.34 : 0.22)
        HoverHandler { id: pillHover }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.microphone.raise(pill.app, pill.app) }
        Row {
            id: pillRow
            anchors.centerIn: parent
            spacing: theme.z(6)
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: theme.z(7); height: width; radius: width / 2; color: pill.tint }
            StyledText { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, theme.z(90)); elide: Text.ElideRight; textFormat: Text.PlainText; text: pill.app; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: pill.what; color: pill.tint; font.pixelSize: theme.typography.caption }
        }
    }

    Arranger {
        id: arranger
        readonly property string consoleAt: root.prefs.values.consoleIconSide
        readonly property string musicAt: root.prefs.values.musicIconSide
        readonly property var icons: at => (consoleAt === at ? ["console"] : []).concat(musicAt === at ? ["music"] : [])
        usual: [[...icons("left"), "media", "clock", "timer", ...icons("middle"), "bell", "dots", ...icons("right"), "mic"]]
        saved: root.part === "" ? root.prefs.values.pillLayout : ""
        sides: ({ console: consoleAt, music: musicAt })
        slots: [consoleSlot, musicSlot, mediaSlot, clockSlot, timerSlot, bellSlot, dotsSlot, micSlot]
        // Everything inside a group is `inner` apart and the groups are `outer`
        // apart (or from the line between them), measured from what is drawn.
        gapOf: (a, b) => a.group === b.group || (a.group === "end" && b.group === "icon") ? root.inner : root.outer
        lines: root.lines
        editing: root.editing
    }
    readonly property var plan: arranger.lay(arranger.now[0], 0, "")

    Item {
        id: row
        anchors.centerIn: parent
        width: root.plan.end
        height: parent.height
        Repeater {
            model: root.plan.splits.length
            BarSplit { required property int index; zoom: root.zoom; x: root.plan.splits[index] ?? 0 }
        }
        BarSlot {
            id: consoleSlot
            places: arranger; key: "console"; shown: root.consoles && root.part === ""; spot: root.plan.at.console ?? 0; zoom: root.zoom
            group: "icon"; absent: !root.consolesNow
            ConsoleButton { id: consoleButton; zoom: root.zoom; anchors.verticalCenter: parent.verticalCenter; busy: root.consoleBusy; onClicked: root.consoleClicked() }
        }
        BarSlot {
            id: musicSlot
            places: arranger; key: "music"; shown: root.musics && root.part === ""; spot: root.plan.at.music ?? 0; zoom: root.zoom
            group: "icon"; absent: !root.musicsNow
            ConsoleButton { id: musicButton; code: "album"; zoom: root.zoom; anchors.verticalCenter: parent.verticalCenter; onClicked: root.musicClicked() }
        }
        BarSlot {
            id: mediaSlot
            places: arranger; key: "media"; shown: root.showMedia; spot: root.plan.at.media ?? 0; zoom: root.zoom
            absent: root.player === null
            Row {
                id: mediaRow
                height: parent.height
                spacing: root.inner

                HoverHandler { id: mediaHover }

                Item {
                    id: art
                    anchors.verticalCenter: parent.verticalCenter
                    width: theme.z(22); height: width
                    HoverHandler { id: artHover }
                    scale: artMouse.pressed && !Motion.reduced ? 0.82 : 1
                    Behavior on scale { NumberAnimation { duration: artMouse.pressed ? artMouse.pressAndHoldInterval : theme.animation.hover; easing.type: Easing.OutQuad } }
                    MouseArea {
                        id: artMouse
                        anchors.fill: parent
                        anchors.margins: -4
                        pressAndHoldInterval: 400
                        cursorShape: Qt.PointingHandCursor
                        onPressAndHold: root.musicHeld()
                        onClicked: root.sourceClicked()
                    }
                    ClippingRectangle {
                        anchors.fill: parent
                        radius: theme.z(6)
                        color: theme.colors.notchRaised
                        Glyph { anchors.centerIn: parent; code: "music_note"; size: theme.z(13) }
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
                    width: Math.min(implicitWidth, theme.z(150))
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: root.player ? root.player.trackTitle || root.player.identity : "What is playing"
                    color: theme.colors.primaryText
                    font.pixelSize: theme.typography.caption
                    HoverHandler { id: titleHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.sourceClicked()
                    }
                }
                // The drawings fill less than their buttons: the space around them is
                // taken off, so that the gaps are the same as everywhere else.
                Item {
                    visible: root.prefs.values.mediaButtons
                    height: parent.height
                    width: buttons.width - buttons.spare * 2
                    Row {
                        id: buttons
                        readonly property int spare: theme.z(7)
                        x: -spare
                        height: parent.height
                        spacing: root.inner - spare * 2
                        MediaButton { code: "skip_previous"; opacity: root.player && root.player.canGoPrevious ? 1 : 0.3; onClicked: if (root.player && root.player.canGoPrevious) root.player.previous() }
                        MediaButton { code: root.player && root.player.isPlaying ? "pause" : "play_arrow"; onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying() }
                        MediaButton { code: "skip_next"; opacity: root.player && root.player.canGoNext ? 1 : 0.3; onClicked: if (root.player && root.player.canGoNext) root.player.next() }
                    }
                }
            }
        }
        BarSlot {
            id: clockSlot
            places: arranger; key: "clock"; shown: root.showClock; spot: root.plan.at.clock ?? 0; zoom: root.zoom
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatTime(root.now, root.prefs.timeFormat)
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body
                font.weight: Font.DemiBold
                MouseArea { visible: root.clockClicks; anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: root.clockTapped() }
            }
        }
        BarSlot {
            id: timerSlot
            places: arranger; key: "timer"; shown: root.timerShown; spot: root.plan.at.timer ?? 0; zoom: root.zoom
            group: "clock"; absent: !root.timerActive && !root.watchActive
            Item {
                id: timerBox
                visible: root.showTimer || width > 0
                anchors.verticalCenter: parent.verticalCenter
                height: theme.z(26)
                width: root.showTimer ? timerPill.width : 0
                opacity: root.showTimer ? 1 : 0
                clip: true
                Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 200 } }
                Rectangle {
                    id: timerPill
                    width: timerRow.width + theme.z(18)
                    height: theme.z(26)
                    radius: height / 2
                    color: root.ringing ? theme.colors.accent : timerHover.hovered ? theme.colors.notchHover : theme.colors.notchRaised
                    HoverHandler { id: timerHover }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (root.ringing) root.keeper.silence(); else root.timerClicked() }
                    Row {
                        id: timerRow
                        anchors.centerIn: parent
                        spacing: theme.z(6)
                        opacity: root.keeper && (root.chipIsWatch ? root.keeper.watchRunning : root.keeper.timerRunning || root.ringing) ? 1 : 0.6
                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: theme.z(18); height: width
                            Canvas {
                                id: ring
                                visible: !root.ringing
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
                                    c.scale(width / 18, height / 18)
                                    c.lineWidth = 2
                                    c.lineCap = "round"
                                    c.strokeStyle = Qt.rgba(1, 1, 1, 0.14)
                                    c.beginPath(); c.arc(9, 9, 7.5, 0, Math.PI * 2); c.stroke()
                                    c.strokeStyle = tint
                                    c.beginPath(); c.arc(9, 9, 7.5, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * fraction); c.stroke()
                                }
                            }
                            RingingBell { visible: root.ringing; ringing: visible; anchors.centerIn: parent; size: theme.z(15); color: theme.colors.background }
                            Glyph { visible: !root.ringing; anchors.centerIn: parent; code: root.chipIsWatch ? "schedule" : "timer"; size: theme.z(9); color: theme.colors.primaryText }
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: !root.keeper ? "" : root.ringing ? "Stop" : root.chipIsWatch ? root.keeper.clock(root.keeper.watchElapsed, false) : root.keeper.clock(root.keeper.timerLeft, true)
                            color: root.ringing ? theme.colors.background : theme.colors.primaryText
                            font.pixelSize: theme.typography.caption
                            font.weight: Font.DemiBold
                            font.features: { "tnum": 1 }
                        }
                    }
                }
            }
        }
        // Something is waiting in the notification list.
        BarSlot {
            id: bellSlot
            places: arranger; key: "bell"; shown: root.showBell; spot: root.plan.at.bell ?? 0; zoom: root.zoom
            group: "end"; absent: root.pending === 0
            BarBell { anchors.verticalCenter: parent.verticalCenter; zoom: root.zoom; count: root.pending || 1; quiet: root.prefs.values.focus }
        }
        BarSlot {
            id: dotsSlot
            places: arranger; key: "dots"; shown: root.showWorkspaces; spot: root.plan.at.dots ?? 0; zoom: root.zoom
            group: "end"
            Item {
                id: dots
                width: workspaceDots.width
                height: parent.height
                HoverHandler { id: workspaceHover }
                WorkspaceDots { id: workspaceDots; anchors.verticalCenter: parent.verticalCenter; workspaces: root.workspaces; zoom: root.zoom }
            }
        }
        // What goes on. The microphone: click the name to go to the app.
        BarSlot {
            id: micSlot
            places: arranger; key: "mic"; shown: root.hasNotes; spot: root.plan.at.mic ?? 0; zoom: root.zoom
            absent: !root.notesNow
            Row {
                height: parent.height
                spacing: root.inner
                Rectangle {
                    id: chip
                    visible: root.showMic
                    anchors.verticalCenter: parent.verticalCenter
                    // See-through, it is no pill any more and needs no room around its edge.
                    readonly property bool bare: color.a < 0.04
                    width: micRow.width + (bare ? -theme.z(6) : theme.z(4))
                    height: theme.z(26)
                    radius: height / 2
                    // Look > Microphone chip colour: a shade up from the bar by default.
                    readonly property string picked: String(root.prefs.values.micChipColor || "")
                    readonly property color base: picked === "" ? theme.colors.lift("#25252B") : picked === "wallpaper" ? Accent.darkTint : picked
                    color: Qt.rgba(base.r, base.g, base.b, (1 - Accent.backgroundTransparency) * (1 - (root.prefs.values.micChipTransparency || 0)))
                    HoverHandler { id: micHover }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.microphone.open() }
                    Row {
                        id: micRow
                        anchors.verticalCenter: parent.verticalCenter
                        x: chip.bare ? 0 : theme.z(2)
                        height: theme.z(22)
                        leftPadding: chip.bare ? 0 : theme.z(8)
                        Row {
                            height: parent.height
                            spacing: theme.z(6)
                            rightPadding: theme.z(5)
                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: theme.z(7); height: width; radius: width / 2; color: root.microphone.muted ? "#e5484d" : theme.colors.accent }
                            StyledText { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, theme.z(110)); elide: Text.ElideRight; textFormat: Text.PlainText; text: root.microphone.title || "An app"; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                            StyledText { anchors.verticalCenter: parent.verticalCenter; text: root.microphone.muted ? "muted" : "mic on"; color: root.microphone.muted ? "#e5484d" : theme.colors.accent; font.pixelSize: theme.typography.caption }
                        }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: theme.z(22); implicitHeight: theme.z(22)
                            iconSize: theme.z(13)
                            code: root.microphone.muted ? "mic_off" : "mic"
                            color: root.microphone.muted ? "#e5484d" : "transparent"
                            onClicked: root.microphone.toggleMute()
                        }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitWidth: theme.z(22); implicitHeight: theme.z(22)
                            iconSize: theme.z(12)
                            code: "close"
                            color: "transparent"
                            onClicked: root.microphone.hide()
                        }
                    }
                }

                PrivacyPill { id: cameraPill; app: root.microphone.privacy.camera; what: "camera"; tint: "#30d158" }
                PrivacyPill { id: screenPill; app: root.microphone.privacy.screen; what: "sees screen"; tint: "#bf5af2" }

                // A meeting about to start.
                Rectangle {
                    visible: root.meeting !== null
                    anchors.verticalCenter: parent.verticalCenter
                    width: meetingRow.width + theme.z(14)
                    height: theme.z(26)
                    radius: height / 2
                    color: Qt.alpha("#ff9f0a", 0.22)
                    HoverHandler { id: meetingHover }
                    Row {
                        id: meetingRow
                        x: theme.z(9)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: theme.z(6)
                        StyledText { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, theme.z(130)); elide: Text.ElideRight; textFormat: Text.PlainText; text: root.meeting ? root.meeting.title : ""; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                        StyledText { anchors.verticalCenter: parent.verticalCenter; text: root.microphone.meetings.when; color: "#ff9f0a"; font.pixelSize: theme.typography.caption }
                        Rectangle {
                            visible: root.meeting !== null && root.meeting.link !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            width: joinText.implicitWidth + theme.z(16)
                            height: theme.z(20)
                            radius: height / 2
                            color: "#30d158"
                            StyledText { id: joinText; anchors.centerIn: parent; text: "Join"; color: "#06210d"; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.microphone.meetings.join() }
                        }
                        IconButton { anchors.verticalCenter: parent.verticalCenter; width: theme.z(20); height: theme.z(20); code: "close"; iconSize: theme.z(12); onClicked: root.microphone.meetings.dismiss() }
                    }
                }

                // Background work. A click shows it; a right click puts it away.
                Rectangle {
                    id: jobPill
                    readonly property color tint: !root.job || root.job.state === "running" ? "#0a84ff" : root.job.state === "done" ? "#30d158" : "#ff453a"
                    visible: root.job !== null
                    anchors.verticalCenter: parent.verticalCenter
                    width: jobRow.width + theme.z(18)
                    height: theme.z(26)
                    radius: height / 2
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
                        spacing: theme.z(6)
                        Rectangle {
                            id: jobDot
                            anchors.verticalCenter: parent.verticalCenter
                            width: theme.z(7); height: width; radius: width / 2
                            color: jobPill.tint
                            SequentialAnimation on opacity {
                                running: root.job !== null && root.job.state === "running" && !Motion.reduced
                                loops: Animation.Infinite
                                onRunningChanged: if (!running) jobDot.opacity = 1
                                NumberAnimation { to: 0.25; duration: 700 }
                                NumberAnimation { to: 1; duration: 700 }
                            }
                        }
                        StyledText { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, theme.z(120)); elide: Text.ElideMiddle; textFormat: Text.PlainText; text: root.job ? root.job.name : ""; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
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
            }
        }
    }
    Loader {
        anchors.fill: parent
        z: 100
        active: root.part === "" && root.ghost !== null
        sourceComponent: ArrangeLayer {
            places: arranger
            ghost: root.ghost
            editing: root.editing
            stage: row
            zones: (lists, without) => { const l = arranger.lay(lists[0], 0, without), x = (row.width - l.end) / 2; return [{ x: x, end: x + l.end, at: l.at }] }
            onTapped: root.editTapped()
            onHandled: root.handled()
            onSaved: layout => root.prefs.values.pillLayout = layout
        }
    }
}
