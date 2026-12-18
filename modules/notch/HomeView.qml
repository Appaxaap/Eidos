import QtQuick
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// Hover card: clock on the left, now playing on the right, workspaces below.
Item {
    id: root
    property var player: null
    property date now: new Date()
    required property var workspaces
    required property var prefs
    property var weather: null
    property var keeper: null
    signal pageRequested(string page)
    implicitHeight: 108
    Theme { id: theme }

    Column {
        anchors.left: parent.left; anchors.leftMargin: theme.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        StyledText { text: Qt.formatTime(root.now, root.prefs.timeFormat); color: theme.colors.primaryText; font.pixelSize: 36; font.weight: Font.Bold; font.letterSpacing: -1.4 }
        StyledText { text: Qt.formatDate(root.now, "dddd, MMMM d"); color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
        Row {
            // The player sits to the right, so the city is cut short before it gets there.
            readonly property real room: 236
            visible: root.weather !== null && root.prefs.values.weather && root.weather.ready
            spacing: 5
            topPadding: 2
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: root.weather ? root.weather.kind.icon : "cloud"; size: 16; color: theme.colors.accent }
            StyledText {
                id: summary
                anchors.verticalCenter: parent.verticalCenter
                text: root.weather ? root.weather.degrees + root.weather.unit + "  " + root.weather.kind.text : ""
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.status
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, Math.min(implicitWidth, parent.room - 21 - summary.width - 10))
                elide: Text.ElideRight
                text: root.weather ? "· " + root.weather.place : ""
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.status
            }
        }
    }
    // The timer: a small button, which shows what is left while one runs.
    Rectangle {
        id: timerButton
        z: 1
        readonly property bool busy: root.keeper !== null && root.keeper.busy
        x: 140
        y: 14
        height: 28
        width: busy ? timerLine.width + 20 : 28
        radius: 14
        color: timerMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
        Behavior on width { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
        scale: timerMouse.pressed ? theme.animation.pressScale : timerMouse.containsMouse ? theme.animation.hoverScale : 1
        Behavior on scale { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutBack } }
        Row {
            id: timerLine
            anchors.centerIn: parent
            spacing: 5
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: "timer"; size: 15; color: timerButton.busy ? theme.colors.accent : theme.colors.primaryText }
            StyledText {
                visible: timerButton.busy
                anchors.verticalCenter: parent.verticalCenter
                text: !root.keeper ? "" : root.keeper.timerRunning ? root.keeper.clock(root.keeper.timerLeft, true) : root.keeper.clock(root.keeper.watchElapsed, false)
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.caption
                font.weight: Font.Bold
                font.features: { "tnum": 1 }
            }
        }
        MouseArea { id: timerMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pageRequested("timer") }
    }
    MouseArea {
        width: 200; height: parent.height
        cursorShape: Qt.PointingHandCursor
        onClicked: root.pageRequested("calendar")
    }

    Item {
        id: media
        visible: root.prefs.values.media
        anchors.right: parent.right
        y: theme.spacing.md
        width: 300
        height: 46

        HoverHandler { id: mediaHover }

        // The artwork is the play/pause button.
        ClippingRectangle {
            id: art
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 40; height: 40
            radius: theme.radius.xs
            color: theme.colors.notchRaised
            Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; asynchronous: true; source: root.player ? root.player.trackArtUrl : "" }
            Rectangle {
                anchors.fill: parent
                color: "#99000000"
                visible: root.player !== null && (mediaHover.hovered || !root.player.isPlaying)
            }
            Glyph {
                anchors.centerIn: parent
                visible: root.player === null || mediaHover.hovered || !root.player.isPlaying
                code: root.player === null ? "music_note" : root.player.isPlaying ? "pause" : "play_arrow"
                size: 18
            }
            scale: artMouse.pressed ? theme.animation.pressScale : 1
            Behavior on scale { NumberAnimation { duration: theme.animation.press; easing.type: Easing.OutBack } }
            MouseArea {
                id: artMouse
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying()
            }
        }
        Column {
            id: titles
            anchors.right: art.left; anchors.rightMargin: theme.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            width: 170
            StyledText { width: parent.width; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.player ? root.player.trackTitle || root.player.identity : "Nothing playing"; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.Bold }
            StyledText { width: parent.width; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.player ? root.player.trackArtist || "" : ""; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
        }
        Row {
            anchors.right: titles.left; anchors.rightMargin: theme.spacing.xs
            anchors.verticalCenter: parent.verticalCenter
            visible: root.player !== null && mediaHover.hovered
            IconButton { implicitWidth: 28; implicitHeight: 28; code: "skip_previous"; opacity: root.player && root.player.canGoPrevious ? 1 : 0.3; onClicked: if (root.player && root.player.canGoPrevious) root.player.previous() }
            IconButton { implicitWidth: 28; implicitHeight: 28; code: "skip_next"; opacity: root.player && root.player.canGoNext ? 1 : 0.3; onClicked: if (root.player && root.player.canGoNext) root.player.next() }
        }
    }

    Rectangle {
        visible: root.prefs.values.media && root.prefs.values.workspaces
        anchors.right: parent.right
        anchors.top: media.bottom; anchors.topMargin: theme.spacing.sm
        width: 250; height: 1
        color: theme.colors.notchHover
    }
    WorkspaceDots {
        visible: root.prefs.values.workspaces
        anchors.right: parent.right
        anchors.bottom: parent.bottom; anchors.bottomMargin: theme.spacing.sm
        workspaces: root.workspaces
    }
}
