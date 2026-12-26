pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// The top of the music player: the record, what is playing, and the buttons.
ClippingRectangle {
    id: root
    required property var player
    required property var prefs
    property bool open: true
    readonly property alias levels: spectrum.levels
    signal openAsked()                      // play with nothing in the list
    signal pressed()
    radius: 22
    color: Qt.alpha(theme.colors.primaryText, 0.05)
    Theme { id: theme; host: root }

    readonly property string art: player.art ? "file://" + player.art.split("/").map(encodeURIComponent).join("/") : ""

    // The cover again, far out of focus: its colours light the card.
    Image {
        id: glow
        anchors.fill: parent
        visible: root.prefs.values.musicGlow && root.art !== "" && status === Image.Ready
        source: root.art
        sourceSize: Qt.size(48, 48)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        opacity: 0.5
        layer.enabled: visible
        layer.effect: MultiEffect { blurEnabled: true; blurMax: 64; blur: 1; saturation: 0.15; autoPaddingEnabled: false }
    }
    // So that words stay readable on any cover.
    Rectangle { anchors.fill: parent; visible: glow.visible; color: Qt.alpha(Qt.rgba(theme.colors.notch.r, theme.colors.notch.g, theme.colors.notch.b, 1), 0.5) }
    MouseArea { anchors.fill: parent; onPressed: root.pressed() }

    // A button without a plate: lights up under the pointer, coloured when on.
    component Plain: Item {
        id: plain
        property string code: ""
        property int size: 18
        property bool on: false
        signal clicked()
        width: 32; height: 32
        Rectangle { anchors.fill: parent; radius: width / 2; color: theme.colors.primaryText; opacity: plainMouse.containsMouse ? 0.12 : 0; Behavior on opacity { NumberAnimation { duration: theme.animation.fast } } }
        Glyph { anchors.centerIn: parent; code: plain.code; size: plain.size; color: plain.on ? theme.colors.accent : theme.colors.primaryText; opacity: plain.on || plainMouse.containsMouse ? 1 : 0.75 }
        Rectangle { visible: plain.on; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 1; width: 4; height: 4; radius: 2; color: theme.colors.accent }
        scale: plainMouse.pressed ? theme.animation.pressScale : 1
        MouseArea { id: plainMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: plain.clicked() }
    }

    MusicRecord {
        id: record
        x: 14; y: 14
        height: parent.height - 28
        art: root.art
        playing: root.player.playing
        moving: root.open
    }

    Item {
        id: words
        anchors.left: record.right; anchors.leftMargin: 18
        anchors.right: parent.right; anchors.rightMargin: 18
        y: 14; height: parent.height - 28
        readonly property real room: width - (spectrum.visible ? spectrum.width + 22 : 0)

        // Small print, then the bars under it.
        StyledText {
            anchors.right: parent.right
            y: 1
            text: [root.player.kbps ? root.player.kbps + " kb/s" : "", root.player.now.rate ? Math.round(root.player.now.rate / 100) / 10 + " kHz" : "",
                !root.player.now.channels ? "" : root.player.now.channels === 1 ? "Mono" : root.player.now.channels === 2 ? "Stereo" : root.player.now.channels + " ch"].filter(x => x).join("  ·  ")
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.label
            font.features: ({ "tnum": 1 })
        }
        Spectrum {
            id: spectrum
            anchors.right: parent.right
            y: 21
            visible: usable && root.prefs.values.musicSpectrum && !Motion.reduced
            playing: root.player.playing
            shown: root.open && visible
        }

        // A title too long for its line slides past, as Winamp's did.
        Item {
            id: ticker
            y: 14; width: words.room; height: 30
            clip: true
            readonly property real over: titleText.implicitWidth - width
            readonly property bool slides: over > 0 && root.open && !Motion.reduced
            StyledText {
                id: titleText
                anchors.verticalCenter: parent.verticalCenter
                width: Motion.reduced ? ticker.width : implicitWidth
                elide: Motion.reduced ? Text.ElideRight : Text.ElideNone
                textFormat: Text.PlainText
                text: root.player.error || root.player.now.title || "Nothing playing"
                color: root.player.error ? "#ff6b6b" : theme.colors.primaryText
                font.pixelSize: 21
                font.weight: Font.Bold
                onTextChanged: x = 0
            }
            SequentialAnimation {
                running: ticker.slides
                loops: Animation.Infinite
                onRunningChanged: if (!running) titleText.x = 0
                PauseAnimation { duration: 2500 }
                NumberAnimation { target: titleText; property: "x"; from: 0; to: -Math.max(0, ticker.over); duration: Math.max(1, ticker.over) * 28 }
                PauseAnimation { duration: 1800 }
                NumberAnimation { target: titleText; property: "x"; to: 0; duration: 500; easing.type: Easing.InOutCubic }
            }
        }
        StyledText { y: 46; width: words.room; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.player.now.artist || (root.player.tracks.length ? "" : "Add some music to begin"); color: theme.colors.primaryText; opacity: 0.85; font.pixelSize: theme.typography.body }
        StyledText { y: 65; width: words.room; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.player.now.album || ""; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }

        // Where it is in the song.
        Item {
            id: progress
            y: words.height - 58; width: parent.width; height: 20
            StyledText {
                id: gone
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(38, implicitWidth)
                text: root.player.clock(seek.pressed ? seek.shown * root.player.length : root.player.position)
                color: root.player.playing ? theme.colors.accent : theme.colors.secondaryText
                font.pixelSize: theme.typography.status
                font.weight: Font.Bold
                font.features: ({ "tnum": 1 })
            }
            MusicSlider {
                id: seek
                anchors.left: gone.right; anchors.right: whole.left
                anchors.leftMargin: 8; anchors.rightMargin: 8
                late: true
                enabled: root.player.length > 0
                value: root.player.length > 0 ? root.player.position / root.player.length : 0
                step: root.player.length > 0 ? 5 / root.player.length : 0
                onMoved: to => root.player.ask("seek", { to: to * root.player.length })
            }
            StyledText {
                id: whole
                property bool counting: false        // what is left, instead of how long it is
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(38, implicitWidth)
                horizontalAlignment: Text.AlignRight
                text: counting ? "-" + root.player.clock(root.player.length - root.player.position) : root.player.clock(root.player.length)
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.status
                font.features: ({ "tnum": 1 })
                MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: whole.counting = !whole.counting }
            }
        }

        Row {
            id: transport
            x: -7
            y: words.height - 37
            spacing: 3
            Plain { anchors.verticalCenter: parent.verticalCenter; code: "shuffle"; size: 16; on: root.player.shuffle; onClicked: root.player.ask("shuffle", { on: !root.player.shuffle }) }
            Plain { anchors.verticalCenter: parent.verticalCenter; code: "skip_previous"; size: 21; onClicked: root.player.ask("previous") }
            Rectangle {
                id: play
                width: 42; height: 42; radius: 21
                color: theme.colors.accent
                scale: playMouse.pressed ? theme.animation.pressScale : playMouse.containsMouse ? 1.06 : 1
                Behavior on scale { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutBack } }
                Glyph { anchors.centerIn: parent; code: root.player.playing ? "pause" : "play_arrow"; size: 22; color: theme.colors.background }
                MouseArea { id: playMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.player.tracks.length ? root.player.ask("toggle") : root.openAsked() }
            }
            Plain { anchors.verticalCenter: parent.verticalCenter; code: "skip_next"; size: 21; onClicked: root.player.ask("next") }
            Plain { anchors.verticalCenter: parent.verticalCenter; code: "stop"; size: 18; onClicked: root.player.ask("stop") }
            Plain { anchors.verticalCenter: parent.verticalCenter; code: root.player.repeat === "one" ? "repeat_one" : "repeat"; size: 16; on: root.player.repeat !== "off"; onClicked: root.player.ask("repeat", { to: ({ off: "all", all: "one", one: "off" })[root.player.repeat] }) }
        }

        Item {
            id: loud
            anchors.right: parent.right
            anchors.left: transport.right; anchors.leftMargin: 14
            y: words.height - 26; height: 20
            property int before: 60          // the volume to go back to
            Glyph {
                id: speakerIcon
                anchors.verticalCenter: parent.verticalCenter
                code: root.player.volume ? "volume_up" : "volume_off"; size: 16; color: theme.colors.primaryText; opacity: 0.75
                MouseArea {
                    anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor
                    onClicked: { const v = root.player.volume; if (v) loud.before = v; root.player.setVolume(v ? 0 : loud.before) }
                }
            }
            MusicSlider { anchors.left: speakerIcon.right; anchors.leftMargin: 8; anchors.right: side.left; anchors.rightMargin: 14; value: root.player.volume / 100; onMoved: to => root.player.setVolume(to * 100) }
            Row {
                id: side
                anchors.right: parent.right
                spacing: 6
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "L"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                MusicSlider { width: Math.max(44, Math.min(90, loud.width * 0.22)); middle: true; value: (root.player.balance + 1) / 2; onMoved: to => root.player.setBalance(to * 2 - 1) }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "R"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
            }
        }
    }
}
