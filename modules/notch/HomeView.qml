pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// Hover card: the time and the weather, what is playing or the next event, and
// a row of buttons.
// Whatever is not a button takes no clicks, so that a click there does the
// same as on the notch itself: left quick settings, right the app menu.
Item {
    id: root
    property bool open: true
    property var player: null
    property date now: new Date()
    required property var workspaces
    required property var prefs
    property var weather: null
    property var keeper: null
    property var meetings: null
    property var stats: null
    property bool consoleRuns: false
    property bool musicRuns: false
    property bool equalizerOn: false
    property bool editing: false
    signal editToggled()
    signal pageRequested(string page)
    implicitHeight: hero + (tray.visible ? theme.spacing.md + tray.height : 0)
    // The upper part. It can be made bigger in edit mode, and what is in it with it.
    property int hero: 126
    readonly property int beside: side === "none" ? 0 : Math.round(width * 384 / 688)
    // How much bigger than usual: the clock's side, the card beside it, the words in that, and the buttons.
    readonly property real k: Math.max(1, Math.min(hero / 126, clockSide.width / 192))
    readonly property real m: Math.max(1, Math.min(hero / 126, beside / 397))
    readonly property real t: Math.max(1, Math.min(hero / 126, words.width / 140))
    function big(size, by) { return Math.round(size * by) }
    readonly property int above: Math.max(0, Math.round((hero - 126 * k) / 2))
    readonly property bool busy: tray.busy
    Theme { id: theme; host: root }

    // ---- the time ----
    readonly property string time: Qt.formatTime(now, prefs.timeFormat)
    Item {
        id: clockSide
        width: root.width - root.beside - theme.spacing.lg
        height: root.hero

        Item {
            id: clock
            x: theme.spacing.xs; y: root.above
            width: Math.max(digits.width + (half.text ? half.width + 6 * root.k : 0), day.width); height: day.y + day.height
            scale: clockMouse.pressed ? 0.98 : 1
            transformOrigin: Item.Left
            Behavior on scale { NumberAnimation { duration: theme.animation.press } }
            StyledText {
                id: digits
                renderType: Text.NativeRendering     // the other way can lose the weight of this font
                y: Math.round(-10 * root.k)
                text: root.time.replace(/\s*[AP]M$/i, "")
                color: theme.colors.primaryText
                font.pixelSize: Math.round(66 * root.k)
                font.weight: Font.ExtraBold
                font.letterSpacing: -3 * root.k
            }
            StyledText {
                id: half
                anchors.left: digits.right; anchors.leftMargin: root.big(6, root.k)
                y: Math.round(8 * root.k)
                text: (root.time.match(/[AP]M$/i) || [""])[0]
                color: theme.colors.accent
                font.pixelSize: Math.round(15 * root.k)
                font.weight: Font.Bold
            }
            StyledText {
                id: day
                x: root.big(3, root.k)
                y: Math.round(64 * root.k)
                text: Qt.formatDate(root.now, "dddd, MMMM d")
                color: clockMouse.containsMouse ? theme.colors.primaryText : theme.colors.secondaryText
                font.pixelSize: root.big(theme.typography.body, root.k)
                font.weight: Font.Medium
                Behavior on color { ColorAnimation { duration: theme.animation.fast } }
            }
            MouseArea { id: clockMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pageRequested("calendar") }
        }
        Row {
            x: theme.spacing.xs + root.big(3, root.k)
            anchors.bottom: parent.bottom; anchors.bottomMargin: root.above + root.big(4, root.k)
            height: root.big(24, root.k)
            spacing: root.big(6, root.k)
            readonly property bool weathered: root.weather !== null && root.prefs.values.weather && root.weather.ready
            Glyph { visible: parent.weathered; anchors.verticalCenter: parent.verticalCenter; code: root.weather ? root.weather.kind.icon : "cloud"; size: root.big(18, root.k); color: theme.colors.accent }
            StyledText {
                visible: parent.weathered
                anchors.verticalCenter: parent.verticalCenter
                text: root.weather ? root.weather.degrees + "°" : ""
                color: theme.colors.primaryText
                font.pixelSize: root.big(theme.typography.body, root.k)
                font.weight: Font.Bold
            }
            StyledText {
                id: sky
                visible: parent.weathered
                readonly property var today: root.weather && root.weather.days.length ? root.weather.days[0] : null
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, clockSide.width - 76 * root.k - (dotsBox.visible ? dotsBox.width + 14 * root.k : 0))
                elide: Text.ElideRight
                text: root.weather ? root.weather.kind.text + (today ? "  ·  " + today.high + "° / " + today.low + "°" : "") : ""
                color: theme.colors.secondaryText
                font.pixelSize: root.big(theme.typography.status, root.k)
            }
            Item { visible: parent.weathered && dotsBox.visible; width: 2; height: 1 }
            Item {
                id: dotsBox
                visible: root.prefs.values.workspaces && root.workspaces.desktops.length > 1
                anchors.verticalCenter: parent.verticalCenter
                width: dots.width * root.k; height: dots.height * root.k
                WorkspaceDots { id: dots; anchors.centerIn: parent; scale: root.k; workspaces: root.workspaces }
            }
        }
    }

    // Edit mode: a dot under AM or PM, or where that would be.
    EditSwitch {
        id: dot
        readonly property real middle: clock.x + digits.width + 6 * root.k + (half.text ? half.width / 2 : 11 * root.k)
        x: Math.round(middle - width / 2)
        lean: Math.max(0, width / 2 - (half.text ? half.width / 2 / root.k : 11) + 2)
        y: root.above + Math.round(37 * root.k - height / 2)
        scale: root.k
        on: root.editing
        onToggled: root.editToggled()
    }

    // ---- beside it: what is playing, or the week's weather ----
    readonly property bool forecasts: weather !== null && prefs.values.weather && weather.ready && weather.days.length > 1
    // The next event, when there is no player to show.
    readonly property var nextEvent: meetings ? meetings.upcoming : null
    function eventTime(e) {
        const start = new Date(e.start * 1000)
        if (e.start <= meetings.now) return "Now, until " + Qt.formatTime(new Date(e.end * 1000), prefs.timeFormat)
        const sameDay = start.toDateString() === now.toDateString()
        return (sameDay ? "" : Qt.formatDate(start, "ddd") + " ") + Qt.formatTime(start, prefs.timeFormat)
    }
    readonly property string side: {
        const want = prefs.values.homeSide, media = prefs.values.media
        if (want === "none") return "none"
        if (nextEvent !== null && want !== "weather" && (player === null || !media)) return "event"
        if (forecasts && (want === "weather" || !media || (want === "auto" && player === null))) return "weather"
        return media && want !== "weather" ? "music" : "none"
    }
    readonly property bool plays: player !== null
    readonly property real length: plays && player.lengthSupported ? player.length : 0
    readonly property bool timed: plays && player.positionSupported && length > 0
    readonly property real progress: timed ? Math.max(0, Math.min(1, player.position / length)) : 0
    // Players do not announce the passing of time.
    Timer {
        interval: 500
        repeat: true
        triggeredOnStart: true
        running: root.open && root.visible && root.timed && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }

    ClippingRectangle {
        id: nowCard
        visible: root.side === "music"
        anchors.right: parent.right
        width: root.beside
        height: root.hero
        radius: 22
        color: Qt.alpha(theme.colors.primaryText, 0.05)
        readonly property string art: root.plays ? root.player.trackArtUrl : ""

        // The cover far out of focus: its colours light the card.
        Image {
            id: glow
            anchors.fill: parent
            visible: root.prefs.values.homeGlow && nowCard.art !== "" && status === Image.Ready
            source: nowCard.art
            sourceSize: Qt.size(48, 48)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: 0.6
            layer.enabled: visible
            layer.effect: MultiEffect { blurEnabled: true; blurMax: 64; blur: 1; saturation: 0.2; autoPaddingEnabled: false }
        }
        Rectangle { anchors.fill: parent; visible: glow.visible; color: Qt.alpha(Qt.rgba(theme.colors.notch.r, theme.colors.notch.g, theme.colors.notch.b, 1), 0.45) }

        MusicRecord {
            id: record
            x: root.big(14, root.m); y: Math.round((parent.height - height) / 2)
            height: Math.min(parent.height - x * 2, Math.round(parent.width * 0.36))
            peek: Math.round(height * 0.385)
            round: root.big(10, root.m)
            art: nowCard.art
            playing: root.plays && root.player.isPlaying && root.prefs.values.homeRecord
            moving: root.open
            scale: recordMouse.pressed ? theme.animation.pressScale : recordMouse.containsMouse ? theme.animation.hoverScale : 1
            Behavior on scale { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutBack } }
            // Its app; held, or with nothing playing, Eidos's own player.
            MouseArea {
                id: recordMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                pressAndHoldInterval: 400
                onPressAndHold: root.pageRequested("music")
                onClicked: root.pageRequested(root.plays ? "source" : "music")
            }
        }

        Item {
            id: words
            anchors.left: record.right; anchors.leftMargin: root.big(16, root.m)
            anchors.right: parent.right; anchors.rightMargin: root.big(16, root.m)
            // They stay together, in the middle, when there is height to spare.
            height: Math.min(parent.height - root.big(14, root.m) * 2, Math.round(98 * root.t * (root.t > 1.02 ? 1.3 : 1)))
            y: Math.round((parent.height - height) / 2)
            StyledText { id: title; renderType: Text.NativeRendering; width: parent.width; elide: Text.ElideRight; wrapMode: Text.Wrap; maximumLineCount: words.height > 125 * root.t ? 2 : 1; text: root.plays ? root.player.trackTitle || root.player.identity : "Nothing playing"; color: theme.colors.primaryText; font.pixelSize: root.big(theme.typography.bodyLarge, root.t); font.weight: Font.Bold }
            StyledText { anchors.top: title.bottom; width: parent.width; elide: Text.ElideRight; text: root.plays ? root.player.trackArtist || root.player.identity : "Put a record on"; color: theme.colors.secondaryText; font.pixelSize: root.big(theme.typography.status, root.t) }

            // Just beside a button is a miss, not a click on the card.
            MouseArea { visible: root.plays; x: -8; y: buttons.y - 6; width: parent.width + 16; height: parent.height - y + 8 }
            Row {
                id: buttons
                visible: root.plays
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: seek.visible ? seek.top : parent.bottom
                anchors.bottomMargin: root.big(seek.visible ? 2 : 6, root.t)
                spacing: root.big(10, root.t)
                IconButton { anchors.verticalCenter: parent.verticalCenter; implicitWidth: root.big(28, root.t); implicitHeight: implicitWidth; iconSize: root.big(18, root.t); code: "skip_previous"; opacity: root.plays && root.player.canGoPrevious ? 1 : 0.3; onClicked: if (root.player.canGoPrevious) root.player.previous() }
                IconButton { implicitWidth: root.big(34, root.t); implicitHeight: implicitWidth; iconSize: root.big(20, root.t); active: true; code: root.plays && root.player.isPlaying ? "pause" : "play_arrow"; onClicked: if (root.player.canTogglePlaying) root.player.togglePlaying() }
                IconButton { anchors.verticalCenter: parent.verticalCenter; implicitWidth: root.big(28, root.t); implicitHeight: implicitWidth; iconSize: root.big(18, root.t); code: "skip_next"; opacity: root.plays && root.player.canGoNext ? 1 : 0.3; onClicked: if (root.player.canGoNext) root.player.next() }
            }
            MusicChip { visible: !root.plays; scale: root.t; transformOrigin: Item.BottomLeft; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; icon: "album"; text: "Open music player"; onClicked: root.pageRequested("music") }

            // How far along. Drag or click to jump; live streams have none.
            Item {
                id: seek
                visible: root.timed
                anchors.bottom: parent.bottom; anchors.bottomMargin: -5
                width: parent.width; height: root.big(16, root.t)
                readonly property real shown: drag.pressed ? drag.at : root.progress
                readonly property bool lively: drag.enabled && (drag.containsMouse || drag.pressed)
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: root.big(seek.lively ? 6 : 4, root.t); radius: height / 2
                    color: Qt.alpha(theme.colors.primaryText, 0.18)
                    Behavior on height { NumberAnimation { duration: theme.animation.fast } }
                    Rectangle { width: Math.max(height, parent.width * seek.shown); height: parent.height; radius: height / 2; color: theme.colors.accent }
                }
                MouseArea {
                    id: drag
                    anchors.fill: parent
                    enabled: root.timed && root.player.canSeek
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor
                    readonly property real at: Math.max(0, Math.min(1, mouseX / width))
                    onReleased: root.player.position = at * root.length
                }
            }
        }
    }

    Rectangle {
        visible: root.side === "event"
        anchors.right: parent.right
        width: root.beside; height: root.hero
        radius: 22
        color: Qt.alpha(theme.colors.primaryText, eventMouse.containsMouse ? 0.09 : 0.05)
        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
        Rectangle {
            id: eventIcon
            x: root.big(18, root.m)
            anchors.verticalCenter: parent.verticalCenter
            width: root.big(64, root.m); height: width; radius: root.big(20, root.m)
            color: Qt.alpha(theme.colors.accent, 0.16)
            Glyph { anchors.centerIn: parent; code: "calendar_month"; size: root.big(32, root.m); color: theme.colors.accent }
        }
        Column {
            anchors.left: eventIcon.right; anchors.leftMargin: root.big(18, root.m)
            anchors.right: parent.right; anchors.rightMargin: root.big(18, root.m)
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.big(2, root.m)
            StyledText { text: "Up next"; color: theme.colors.accent; font.pixelSize: root.big(theme.typography.caption, root.m); font.weight: Font.Bold }
            StyledText { width: parent.width; elide: Text.ElideRight; renderType: Text.NativeRendering; text: root.nextEvent ? root.nextEvent.title : ""; color: theme.colors.primaryText; font.pixelSize: root.big(theme.typography.bodyLarge, root.m); font.weight: Font.Bold }
            StyledText { width: parent.width; elide: Text.ElideRight; text: root.nextEvent ? root.eventTime(root.nextEvent) : ""; color: theme.colors.secondaryText; font.pixelSize: root.big(theme.typography.status, root.m) }
        }
        MouseArea { id: eventMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pageRequested("calendar") }
    }

    Rectangle {
        visible: root.side === "weather"
        anchors.right: parent.right
        width: root.beside; height: root.hero
        radius: 22
        color: Qt.alpha(theme.colors.primaryText, 0.05)
        Row {
            id: week
            x: 8
            width: parent.width - 16; height: parent.height
            readonly property var days: root.side === "weather" ? root.weather.days.slice(0, 6) : []
            Repeater {
                model: week.days
                Column {
                    id: when
                    required property var modelData
                    required property int index
                    width: week.width / week.days.length
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.big(7, root.m)
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: when.modelData.name; color: when.index ? theme.colors.secondaryText : theme.colors.primaryText; font.pixelSize: root.big(theme.typography.caption, root.m); font.weight: when.index ? Font.Normal : Font.Bold }
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; code: when.modelData.kind.icon; size: root.big(24, root.m); color: when.index ? theme.colors.primaryText : theme.colors.accent }
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: when.modelData.high + "°"; color: theme.colors.primaryText; font.pixelSize: root.big(theme.typography.body, root.m); font.weight: Font.Bold }
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: when.modelData.low + "°"; color: theme.colors.secondaryText; font.pixelSize: root.big(theme.typography.caption, root.m) }
                }
            }
        }
    }

    // ---- the buttons ----
    readonly property bool counting: keeper !== null && keeper.busy
    HomeTray {
        id: tray
        anchors.bottom: parent.bottom
        width: parent.width
        height: implicitHeight
        prefs: root.prefs
        open: root.open
        editing: root.editing
        stats: root.stats
        keeper: root.keeper
        counting: root.counting
        lit: ({ terminal: root.consoleRuns, music: root.musicRuns, equalizer: root.equalizerOn, timer: root.counting })
        onPageRequested: page => root.pageRequested(page)
    }
}
