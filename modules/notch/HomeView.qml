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
    readonly property int hero: 128
    Theme { id: theme; host: root }

    // ---- the time ----
    readonly property string time: Qt.formatTime(now, prefs.timeFormat)
    Item {
        id: clockSide
        width: root.width - nowCard.width - theme.spacing.lg
        height: root.hero

        Item {
            id: clock
            x: theme.spacing.xs
            width: Math.max(digits.width + (half.text ? half.width + 6 : 0), day.width); height: day.y + day.height
            scale: clockMouse.pressed ? 0.98 : 1
            transformOrigin: Item.Left
            Behavior on scale { NumberAnimation { duration: theme.animation.press } }
            StyledText {
                id: digits
                renderType: Text.NativeRendering     // the other way can lose the weight of this font
                y: -10
                text: root.time.replace(/\s*[AP]M$/i, "")
                color: theme.colors.primaryText
                font.pixelSize: 66
                font.weight: Font.ExtraBold
                font.letterSpacing: -3
            }
            StyledText {
                id: half
                anchors.left: digits.right; anchors.leftMargin: 6
                y: 8
                text: (root.time.match(/[AP]M$/i) || [""])[0]
                color: theme.colors.accent
                font.pixelSize: 15
                font.weight: Font.Bold
            }
            StyledText {
                id: day
                x: 3
                y: 64
                text: Qt.formatDate(root.now, "dddd, MMMM d")
                color: clockMouse.containsMouse ? theme.colors.primaryText : theme.colors.secondaryText
                font.pixelSize: theme.typography.body
                font.weight: Font.Medium
                Behavior on color { ColorAnimation { duration: theme.animation.fast } }
            }
            MouseArea { id: clockMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pageRequested("calendar") }
        }
        Row {
            x: theme.spacing.xs + 3
            anchors.bottom: parent.bottom; anchors.bottomMargin: 4
            height: 24
            spacing: 6
            readonly property bool weathered: root.weather !== null && root.prefs.values.weather && root.weather.ready
            Glyph { visible: parent.weathered; anchors.verticalCenter: parent.verticalCenter; code: root.weather ? root.weather.kind.icon : "cloud"; size: 18; color: theme.colors.accent }
            StyledText {
                visible: parent.weathered
                anchors.verticalCenter: parent.verticalCenter
                text: root.weather ? root.weather.degrees + "°" : ""
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body
                font.weight: Font.Bold
            }
            StyledText {
                id: sky
                visible: parent.weathered
                readonly property var today: root.weather && root.weather.days.length ? root.weather.days[0] : null
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, clockSide.width - 76 - (dots.visible ? dots.width + 14 : 0))
                elide: Text.ElideRight
                text: root.weather ? root.weather.kind.text + (today ? "  ·  " + today.high + "° / " + today.low + "°" : "") : ""
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.status
            }
            Item { visible: parent.weathered && dots.visible; width: 2; height: 1 }
            WorkspaceDots { id: dots; visible: root.prefs.values.workspaces && root.workspaces.desktops.length > 1; anchors.verticalCenter: parent.verticalCenter; workspaces: root.workspaces }
        }
    }

    // Edit mode, just left of the card beside it.
    EditSwitch { anchors.right: clockSide.right; y: (root.hero - height) / 2; on: root.editing; onToggled: root.editToggled() }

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
        width: root.side === "none" ? 0 : 384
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
            x: 14; y: 14
            height: parent.height - 28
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
            anchors.left: record.right; anchors.leftMargin: 16
            anchors.right: parent.right; anchors.rightMargin: 16
            y: 14; height: parent.height - 28
            StyledText { id: title; renderType: Text.NativeRendering; width: parent.width; elide: Text.ElideRight; text: root.plays ? root.player.trackTitle || root.player.identity : "Nothing playing"; color: theme.colors.primaryText; font.pixelSize: theme.typography.bodyLarge; font.weight: Font.Bold }
            StyledText { anchors.top: title.bottom; width: parent.width; elide: Text.ElideRight; text: root.plays ? root.player.trackArtist || root.player.identity : "Put a record on"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }

            // Just beside a button is a miss, not a click on the card.
            MouseArea { visible: root.plays; x: -8; y: buttons.y - 6; width: parent.width + 16; height: parent.height - y + 8 }
            Row {
                id: buttons
                visible: root.plays
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: seek.visible ? seek.top : parent.bottom
                anchors.bottomMargin: seek.visible ? 2 : 6
                spacing: 10
                IconButton { anchors.verticalCenter: parent.verticalCenter; implicitWidth: 28; implicitHeight: 28; iconSize: 18; code: "skip_previous"; opacity: root.plays && root.player.canGoPrevious ? 1 : 0.3; onClicked: if (root.player.canGoPrevious) root.player.previous() }
                IconButton { implicitWidth: 34; implicitHeight: 34; iconSize: 20; active: true; code: root.plays && root.player.isPlaying ? "pause" : "play_arrow"; onClicked: if (root.player.canTogglePlaying) root.player.togglePlaying() }
                IconButton { anchors.verticalCenter: parent.verticalCenter; implicitWidth: 28; implicitHeight: 28; iconSize: 18; code: "skip_next"; opacity: root.plays && root.player.canGoNext ? 1 : 0.3; onClicked: if (root.player.canGoNext) root.player.next() }
            }
            MusicChip { visible: !root.plays; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; icon: "album"; text: "Open music player"; onClicked: root.pageRequested("music") }

            // How far along. Drag or click to jump; live streams have none.
            Item {
                id: seek
                visible: root.timed
                anchors.bottom: parent.bottom; anchors.bottomMargin: -5
                width: parent.width; height: 16
                readonly property real shown: drag.pressed ? drag.at : root.progress
                readonly property bool lively: drag.enabled && (drag.containsMouse || drag.pressed)
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: seek.lively ? 6 : 4; radius: height / 2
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
        width: 384; height: root.hero
        radius: 22
        color: Qt.alpha(theme.colors.primaryText, eventMouse.containsMouse ? 0.09 : 0.05)
        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
        Rectangle {
            id: eventIcon
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            width: 64; height: 64; radius: 20
            color: Qt.alpha(theme.colors.accent, 0.16)
            Glyph { anchors.centerIn: parent; code: "calendar_month"; size: 32; color: theme.colors.accent }
        }
        Column {
            anchors.left: eventIcon.right; anchors.leftMargin: 18
            anchors.right: parent.right; anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            StyledText { text: "Up next"; color: theme.colors.accent; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
            StyledText { width: parent.width; elide: Text.ElideRight; renderType: Text.NativeRendering; text: root.nextEvent ? root.nextEvent.title : ""; color: theme.colors.primaryText; font.pixelSize: theme.typography.bodyLarge; font.weight: Font.Bold }
            StyledText { width: parent.width; elide: Text.ElideRight; text: root.nextEvent ? root.eventTime(root.nextEvent) : ""; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
        }
        MouseArea { id: eventMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pageRequested("calendar") }
    }

    Rectangle {
        visible: root.side === "weather"
        anchors.right: parent.right
        width: 384; height: root.hero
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
                    spacing: 7
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: when.modelData.name; color: when.index ? theme.colors.secondaryText : theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: when.index ? Font.Normal : Font.Bold }
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; code: when.modelData.kind.icon; size: 24; color: when.index ? theme.colors.primaryText : theme.colors.accent }
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: when.modelData.high + "°"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.Bold }
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: when.modelData.low + "°"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
                }
            }
        }
    }

    // ---- the buttons ----
    readonly property bool counting: keeper !== null && keeper.busy
    HomeButtons { id: buttonList; prefs: root.prefs }
    readonly property var buttons: buttonList.shown
    readonly property var lit: ({ terminal: consoleRuns, music: musicRuns, equalizer: equalizerOn, timer: counting })
    readonly property bool named: prefs.values.homeNames

    Rectangle {
        id: tray
        anchors.bottom: parent.bottom
        width: parent.width
        visible: root.buttons.length > 0
        height: rows * tall + pad * 2
        radius: 22
        color: Qt.alpha(theme.colors.primaryText, 0.05)
        readonly property int pad: 5
        // More than fit side by side make two rows.
        readonly property int rows: root.buttons.length > 12 ? 2 : 1
        readonly property int across: Math.max(1, Math.ceil(root.buttons.length / rows))
        readonly property int tall: root.named ? 56 : 42
        readonly property real each: (width - pad * 2) / across
        property int at: -1                 // the one under the pointer
        property int last: 0

        // One highlight, which glides along with the pointer.
        Rectangle {
            readonly property bool power: root.buttons[tray.last]?.id === "power"
            x: tray.pad + tray.last % tray.across * tray.each
            y: tray.pad + Math.floor(tray.last / tray.across) * tray.tall
            width: tray.each; height: tray.tall
            radius: 17
            color: power ? "#ff453a" : theme.colors.primaryText
            opacity: tray.at < 0 ? 0 : power ? 0.85 : 0.13
            Behavior on x { enabled: tray.at >= 0 && !Motion.reduced; NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 0.8 } }
            Behavior on y { enabled: tray.at >= 0 && !Motion.reduced; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
            Behavior on color { ColorAnimation { duration: theme.animation.normal } }
        }
        Repeater {
            model: root.buttons.length
            Item {
                id: tile
                required property int index
                readonly property var it: root.buttons[index] ?? ({})
                readonly property bool here: tray.at === index
                readonly property bool lit: !!root.lit[it.id]
                readonly property bool usage: it.id === "usage"
                readonly property color ink: it.id === "power" && here ? "white" : lit ? theme.colors.accent : theme.colors.primaryText
                x: tray.pad + index % tray.across * tray.each
                y: tray.pad + Math.floor(index / tray.across) * tray.tall
                width: tray.each; height: tray.tall

                // They pop in one after the other when the card opens.
                property real shown: root.open || Motion.reduced ? 1 : 0
                Behavior on shown {
                    enabled: root.open && !Motion.reduced
                    SequentialAnimation { PauseAnimation { duration: 90 + tile.index * 16 } NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                }
                opacity: Math.min(1, shown)
                scale: (0.6 + 0.4 * shown) * (mouse.pressed ? theme.animation.pressScale : 1)

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: tile.here && !Motion.reduced ? 4 : 6
                    width: 30; height: 30
                    Behavior on y { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutBack } }
                    Glyph { anchors.centerIn: parent; code: tile.it.icon ?? "apps"; size: tile.usage ? 14 : 21; color: tile.ink }
                    // How busy the processor is, around its icon.
                    Shape {
                        visible: tile.usage
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath { strokeWidth: 3; strokeColor: Qt.alpha(theme.colors.primaryText, 0.16); fillColor: "transparent"; PathAngleArc { centerX: 15; centerY: 15; radiusX: 13; radiusY: 13; sweepAngle: 360 } }
                        ShapePath {
                            strokeWidth: 3; strokeColor: theme.colors.accent; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                            PathAngleArc {
                                centerX: 15; centerY: 15; radiusX: 13; radiusY: 13; startAngle: -90
                                sweepAngle: Math.max(4, 360 * (root.stats ? root.stats.cpu : 0))
                                Behavior on sweepAngle { enabled: !Motion.reduced; NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                    // Running, or switched on.
                    Rectangle { visible: tile.lit; anchors.right: parent.right; width: 6; height: 6; radius: 3; color: theme.colors.accent }
                }
                StyledText {
                    visible: root.named
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 3
                    width: Math.min(implicitWidth, tile.width - 2)
                    elide: Text.ElideRight
                    text: tile.usage && tile.here && root.stats ? "CPU " + Math.round(root.stats.cpu * 100) + "%"
                        : tile.it.id === "timer" && root.counting ? (root.keeper.timerRunning ? root.keeper.clock(root.keeper.timerLeft, true) : root.keeper.clock(root.keeper.watchElapsed, false))
                        : tile.it.name ?? ""
                    color: tile.here ? (tile.it.id === "power" ? "white" : theme.colors.primaryText) : theme.colors.secondaryText
                    font.pixelSize: theme.typography.label
                    font.weight: Font.Medium
                    font.features: ({ "tnum": 1 })
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onContainsMouseChanged: {
                        if (containsMouse) { tray.last = tile.index; tray.at = tile.index }
                        else if (tray.at === tile.index) tray.at = -1
                    }
                    onClicked: root.pageRequested(tile.it.id)
                }
            }
        }
    }
}
