import QtQuick
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// The pill: current media (when there is a player), the clock and workspaces.
Item {
    id: root
    property var player: null
    property int pending: 0
    // What apps are busy with, as a ring or, on the bar, a thin bar.
    property var progress: null
    readonly property bool hasProgress: prefs.values.appProgress && progress !== null && progress.count > 0
    readonly property bool showProgress: (part === "" || part === "progress") && hasProgress
    // While something is in progress, the player shrinks to its picture.
    readonly property bool compact: showMedia && hasProgress && prefs.values.progressShrinksPlayer
    readonly property bool overProgress: showProgress && progressHover.hovered
    readonly property Item progressItem: progressRow
    signal progressClicked()
    property date now: new Date()
    required property var workspaces
    required property var prefs
    required property var microphone
    // The spread-out bar uses this in pieces: "media" in the middle, "status"
    // (microphone and notifications) on the right. Empty means everything.
    property string part: ""
    readonly property bool showMedia: (part === "" || part === "media") && prefs.values.media && player !== null
    readonly property bool showClock: part === "" && prefs.values.clock
    readonly property bool showWorkspaces: part === "" && prefs.values.workspaces && workspaces.desktops.length > 1
    // Hovering a control must not expand the island, or it would move away.
    readonly property bool overControls: overProgress || micHover.hovered || mediaHover.hovered || workspaceHover.hovered
    // For the player's hover card: the whole player, or only artwork and title.
    readonly property bool overMedia: mediaHover.hovered
    readonly property bool overTrack: artHover.hovered || titleHover.hovered
    readonly property Item mediaItem: mediaRow
    implicitWidth: row.implicitWidth + (part === "progress" ? theme.spacing.xs : showMedia ? theme.spacing.md : theme.spacing.lg) * 2
    Theme { id: theme }

    component MediaButton: IconButton {
        implicitWidth: 24
        implicitHeight: 24
        iconSize: 15
        color: hovered ? theme.colors.notchHover : "transparent"
        anchors.verticalCenter: parent.verticalCenter
    }

    Row {
        id: row
        anchors.centerIn: parent
        height: parent.height
        spacing: theme.spacing.md

        // Apps at work: rings in the notch and island, a thin bar on the bar.
        Item {
            id: progressRow
            readonly property bool thin: root.prefs.style === "bar"
            readonly property var first: root.progress && root.progress.count > 0 ? root.progress.tasks[0] : null
            visible: root.showProgress
            anchors.verticalCenter: parent.verticalCenter
            width: thin ? thinRow.width : rings.width
            height: 26
            HoverHandler { id: progressHover }
            MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: root.progressClicked() }
            Row {
                id: rings
                visible: !progressRow.thin
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: root.progress ? Math.min(2, root.progress.count) : 0
                    ProgressRing {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18; height: 18
                        value: root.progress.tasks[index] ? root.progress.tasks[index].value : 0
                    }
                }
                StyledText {
                    visible: root.progress && root.progress.count > 2
                    anchors.verticalCenter: parent.verticalCenter
                    text: "+" + (root.progress ? root.progress.count - 2 : 0)
                    color: theme.colors.accent
                    font.pixelSize: theme.typography.caption
                    font.weight: Font.DemiBold
                }
            }
            Row {
                id: thinRow
                visible: progressRow.thin
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Glyph { anchors.verticalCenter: parent.verticalCenter; code: root.progress && root.progress.count > 1 ? "download" : progressRow.first ? progressRow.first.icon : "download"; size: 14; color: theme.colors.accent }
                ProgressBar { anchors.verticalCenter: parent.verticalCenter; width: 64; height: 4; value: root.progress ? root.progress.average : 0 }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: !root.progress ? "" : root.progress.count > 1 ? root.progress.count + " tasks" : root.progress.average >= 0 ? Math.round(root.progress.average * 100) + "%" : ""
                    color: theme.colors.accent
                    font.pixelSize: theme.typography.caption
                    font.weight: Font.DemiBold
                }
            }
        }

        // An app is using the microphone: click the name to go to it.
        Rectangle {
            visible: (root.part === "" || root.part === "status") && root.microphone.indicate
            anchors.verticalCenter: parent.verticalCenter
            width: micRow.width + 4
            height: 26
            radius: 13
            color: "#3a2810"
            HoverHandler { id: micHover }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.microphone.open() }
            Row {
                id: micRow
                anchors.verticalCenter: parent.verticalCenter
                x: 2
                height: 22
                spacing: 6
                leftPadding: 8
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 3.5; color: root.microphone.muted ? "#e5484d" : "#ff9f0a" }
                StyledText { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, 110); elide: Text.ElideRight; textFormat: Text.PlainText; text: root.microphone.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: root.microphone.muted ? "muted" : "mic on"; color: root.microphone.muted ? "#e5484d" : "#ff9f0a"; font.pixelSize: theme.typography.caption }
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

        Row {
            id: mediaRow
            visible: root.showMedia
            height: parent.height
            spacing: theme.spacing.xs

            HoverHandler { id: mediaHover }

            ClippingRectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 22; height: 22
                radius: 6
                color: theme.colors.notchRaised
                HoverHandler { id: artHover }
                Glyph { anchors.centerIn: parent; code: "music_note"; size: 13 }
                Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; source: root.player ? root.player.trackArtUrl : "" }
            }
            StyledText {
                visible: root.prefs.values.mediaTitle && !root.compact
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
            MediaButton { visible: root.prefs.values.mediaButtons && !root.compact; code: "skip_previous"; opacity: root.player && root.player.canGoPrevious ? 1 : 0.3; onClicked: if (root.player && root.player.canGoPrevious) root.player.previous() }
            MediaButton { visible: root.prefs.values.mediaButtons && !root.compact; code: root.player && root.player.isPlaying ? "pause" : "play_arrow"; onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying() }
            MediaButton { visible: root.prefs.values.mediaButtons && !root.compact; code: "skip_next"; opacity: root.player && root.player.canGoNext ? 1 : 0.3; onClicked: if (root.player && root.player.canGoNext) root.player.next() }
        }

        Rectangle {
            visible: root.showMedia && (root.showClock || root.showWorkspaces || root.showProgress)
            anchors.verticalCenter: parent.verticalCenter
            width: 1; height: 14
            color: theme.colors.notchHover
        }

        StyledText {
            visible: root.showClock
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatTime(root.now, "HH:mm")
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
            visible: (root.part === "" || root.part === "status") && root.pending > 0 && root.prefs.values.notifications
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
