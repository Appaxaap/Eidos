import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// Hover card for what is playing: artwork, how far along it is, and buttons.
Item {
    id: root
    property var player: null
    signal sourceClicked()
    signal musicHeld()                      // the cover, pressed for a moment
    readonly property real length: player && player.lengthSupported ? player.length : 0
    readonly property bool timed: !!player && player.positionSupported && length > 0
    readonly property bool seekable: timed && player.canSeek
    readonly property real progress: timed ? Math.max(0, Math.min(1, player.position / length)) : 0
    implicitHeight: column.implicitHeight
    Theme { id: theme; host: root }

    // Reuse the cover as a soft, darkened backdrop for the player card.
    ClippingRectangle {
        id: backdrop
        x: -theme.spacing.sm
        y: -theme.spacing.sm
        width: parent.width + theme.spacing.sm * 2
        height: parent.height + theme.spacing.sm * 2
        radius: theme.radius.xl
        color: theme.colors.notchRaised

        Image {
            id: backdropArtwork
            anchors.fill: parent
            source: root.player ? root.player.trackArtUrl : ""
            sourceSize: Qt.size(720, 480)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            source: backdropArtwork
            visible: backdropArtwork.status === Image.Ready
            blurEnabled: true
            blur: 0.42
            blurMax: 36
            blurMultiplier: 1.0
            autoPaddingEnabled: false
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#48070B10" }
                GradientStop { position: 0.58; color: "#60070B10" }
                GradientStop { position: 1.0; color: "#80070B10" }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: backdrop.radius
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(theme.colors.border.r, theme.colors.border.g, theme.colors.border.b, 0.5)
        }
    }

    // Players do not announce the passing of time; ask while the card shows and
    // something plays. Paused, the position stands still.
    Timer {
        interval: 500
        repeat: true
        triggeredOnStart: true
        running: root.visible && root.timed && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }

    function clock(seconds) {
        const s = Math.max(0, Math.floor(seconds))
        const two = n => String(n).padStart(2, "0")
        return s >= 3600 ? Math.floor(s / 3600) + ":" + two(Math.floor(s / 60) % 60) + ":" + two(s % 60)
            : Math.floor(s / 60) + ":" + two(s % 60)
    }

    Column {
        id: column
        width: parent.width
        spacing: theme.spacing.sm

        Row {
            width: parent.width
            spacing: theme.spacing.md
            ClippingRectangle {
                id: art
                width: 80; height: 80
                radius: theme.radius.sm
                color: theme.colors.notchRaised
                Glyph { anchors.centerIn: parent; code: "music_note"; size: 30 }
                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    // Shrunk smoothly while loading: big artwork drawn straight to this size looks jagged.
                    sourceSize: Qt.size(width * Screen.devicePixelRatio, width * Screen.devicePixelRatio)
                    mipmap: true
                    asynchronous: true
                    source: root.player ? root.player.trackArtUrl : ""
                }
                // A click: what plays. Pressed for a moment: Eidos's own player.
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    pressAndHoldInterval: 400
                    onPressAndHold: root.musicHeld()
                    onClicked: root.sourceClicked()
                }
            }
            Column {
                width: parent.width - art.width - parent.spacing
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.player ? root.player.trackTitle || root.player.identity : ""; color: theme.colors.primaryText; font.pixelSize: theme.typography.bodyLarge; font.weight: Font.Bold }
                StyledText { visible: text !== ""; width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.player ? root.player.trackArtist || "" : ""; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
                StyledText { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.player ? root.player.identity : ""; color: theme.colors.accent; font.pixelSize: theme.typography.label }
            }
        }

        // Click or drag to jump. Hidden for live streams, which have no length.
        Item {
            id: seek
            visible: root.timed
            width: parent.width
            height: 18
            // While dragging, follow the pointer and jump once on release.
            readonly property real shown: drag.pressed ? drag.at : root.progress
            Rectangle {
                id: track
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 6; radius: 3
                color: theme.colors.notchHover
                Rectangle { width: Math.max(height, parent.width * seek.shown); height: parent.height; radius: 3; color: theme.colors.accent }
            }
            Rectangle {
                visible: root.seekable && (drag.containsMouse || drag.pressed)
                anchors.verticalCenter: parent.verticalCenter
                x: (parent.width - width) * seek.shown
                width: 12; height: 12; radius: 6
                color: theme.colors.primaryText
            }
            MouseArea {
                id: drag
                anchors.fill: parent
                enabled: root.seekable
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.PointingHandCursor
                readonly property real at: Math.max(0, Math.min(1, mouseX / width))
                onReleased: root.player.position = at * root.length
            }
        }
        Item {
            width: parent.width
            height: 34
            StyledText { visible: root.timed; anchors.verticalCenter: parent.verticalCenter; text: root.timed ? root.clock(seek.shown * root.length) : ""; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            StyledText { visible: root.timed; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: root.timed ? root.clock(root.length) : ""; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            Row {
                anchors.centerIn: parent
                spacing: theme.spacing.md
                IconButton { anchors.verticalCenter: parent.verticalCenter; implicitWidth: 30; implicitHeight: 30; code: "skip_previous"; opacity: root.player && root.player.canGoPrevious ? 1 : 0.3; onClicked: if (root.player && root.player.canGoPrevious) root.player.previous() }
                IconButton { implicitWidth: 34; implicitHeight: 34; code: root.player && root.player.isPlaying ? "pause" : "play_arrow"; active: true; onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying() }
                IconButton { anchors.verticalCenter: parent.verticalCenter; implicitWidth: 30; implicitHeight: 30; code: "skip_next"; opacity: root.player && root.player.canGoNext ? 1 : 0.3; onClicked: if (root.player && root.player.canGoNext) root.player.next() }
            }
        }
    }
}
