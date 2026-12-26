pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import "../../ui"
import "../../ui/components"

// The full-width bar style. Spread out: workspaces left, music and clock in the
// middle, status right. Otherwise the notch's own contents sit in the middle.
Item {
    id: root
    // Its text follows the Font card in Look.
    readonly property bool eidosTopFont: true
    // Top bar size: everything is laid out at the size it is drawn.
    property real zoom: 1
    readonly property real eidosZoom: zoom
    required property var prefs
    required property var workspaces
    required property var microphone
    required property var audio
    required property var stats
    property var player: null
    property int pending: 0
    property var keeper: null
    property string appIcon: ""
    property int appWindows: 0
    // The pointer rests on the app's icon: its windows may show, under appX().
    readonly property bool overApp: spread && appIcon !== "" && appHover.hovered
    function appX() { return appButton.mapToItem(root, appButton.width / 2, 0).x }
    property date now: new Date()
    readonly property bool spread: prefs.values.barSpread
    // Between things at either end, measured from what is drawn.
    readonly property int gap: theme.spacing.lg
    // The app icon is smaller than its button by this much on each side.
    readonly property int appPad: Math.round((theme.z(28) - theme.z(20)) / 2)
    // The pointer rests on the clock: the home card may open.
    readonly property bool overClock: spread ? clockHover.hovered : middleHover.hovered && !middle.overControls
    // The pointer rests on the player: its card may open, under mediaX().
    readonly property IdleView playerArea: spread ? music : middle
    readonly property bool overMedia: playerArea.showMedia && playerArea.overMedia
    readonly property bool overJob: middle.overJob || micPart.overJob
    // The pill that is on screen: the middle one is hidden when the bar is spread out.
    function jobX() { const item = middle.visible && middle.job !== null ? middle.jobItem : micPart.jobItem; return item.mapToItem(root, item.width / 2, 0).x }
    function mediaX() { const item = playerArea.mediaItem; return item.mapToItem(root, item.width / 2, 0).x }
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var devices: Networking.devices.values
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var battery: UPower.displayDevice
    // Which panel is open, to light up its icon.
    // x is where the panel should hang.
    signal pageRequested(string page, real x)
    // The console: an icon beside the clock while one is running, and a middle
    // click anywhere empty. click: from the icon, not a middle click.
    property bool consoles: false
    property bool consoleBusy: false
    // Spread out: which of the three places has the icon. Otherwise the pill places it.
    readonly property string consoleSide: consoles && spread ? prefs.values.consoleIconSide : ""
    signal consoleRequested(bool click, real x)
    // The music player's icon, the same.
    property bool musics: false
    readonly property string musicSide: musics && spread ? prefs.values.musicIconSide : ""
    signal musicRequested(real x)
    signal sourceRequested(real x)
    signal musicHeld(real x)
    signal keyClicked(string page, real x)  // with Ctrl, Shift or Alt
    function open(page, item) { pageRequested(page, item.mapToItem(root, item.width / 2, 0).x) }
    Theme { id: theme; host: root; zoom: root.zoom }

    Rectangle { anchors.fill: parent; color: theme.colors.notch }

    // Left click: controls. Right click: app menu. Scroll: workspaces.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: event => event.button === Qt.MiddleButton ? root.consoleRequested(false, event.x) : root.pageRequested(event.button === Qt.RightButton ? "launcher" : "controls", event.x)
        onWheel: event => root.workspaces.step(event.angleDelta.y > 0 ? -1 : 1)
    }

    IdleView {
        id: middle
        zoom: root.zoom
        visible: !root.spread
        anchors.horizontalCenter: parent.horizontalCenter
        width: implicitWidth
        height: parent.height
        prefs: root.prefs
        workspaces: root.workspaces
        microphone: root.microphone
        player: root.player
        pending: root.pending
        bell: root.prefs.values.barNotifications
        now: root.now
        keeper: root.keeper
        onTimerClicked: root.pageRequested("timer", middle.mapToItem(root, middle.width / 2, 0).x)
        onJobsClicked: root.open("jobs", middle)
        consoles: root.consoles
        consoleBusy: root.consoleBusy
        musics: root.musics
        onMusicClicked: root.musicRequested(middle.x + middle.width / 2)
        onConsoleClicked: root.consoleRequested(true, middle.x + middle.width / 2)
        onMusicHeld: root.musicHeld(root.mediaX())
        onSourceClicked: root.sourceRequested(root.mediaX())
        HoverHandler { id: middleHover }
    }

    // After the workspaces when spread out, otherwise just left of the middle.
    BarMeters {
        id: readings
        onOpened: page => root.open(page, readings)
        zoom: root.zoom
        visible: root.prefs.monitorOnBar && root.stats.memoryTotal > 0 && !empty
        anchors.verticalCenter: parent.verticalCenter
        x: root.spread ? leftSide.x + leftSide.width - (dots.visible || root.consoleSide === "left" || root.musicSide === "left" ? 0 : root.appPad) + root.gap - pad : middle.x - width - theme.spacing.md
        stats: root.stats
        prefs: root.prefs
        // Never into the middle.
        room: root.spread ? middleRow.x - root.gap - x : middle.x
    }

    // The network speed sits on the right, before the status icons when spread out, otherwise just right of the middle.
    BarMeters {
        id: traffic
        onOpened: page => root.open(page, traffic)
        zoom: root.zoom
        visible: root.prefs.monitorOnBar && root.stats.memoryTotal > 0 && !empty
        anchors.verticalCenter: parent.verticalCenter
        x: root.spread ? rightSide.x - root.gap + pad - width : middle.x + middle.width + theme.spacing.md
        stats: root.stats
        prefs: root.prefs
        network: true
    }

    Row {
        id: leftSide
        visible: root.spread
        x: theme.spacing.md
        height: parent.height
        spacing: root.gap - root.appPad
        IconButton {
            id: appButton
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: theme.z(28); implicitHeight: theme.z(28)
            HoverHandler { id: appHover }
            // A dot for each window, once there is more than one.
            Row {
                visible: root.appIcon !== "" && root.appWindows > 1
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -theme.z(2)
                spacing: theme.z(2)
                Repeater {
                    model: Math.min(root.appWindows, 4)
                    Rectangle { width: theme.z(4); height: width; radius: width / 2; color: theme.colors.accent }
                }
            }
            // The app in front, or the grid when there is none.
            code: root.appIcon ? "" : "apps"
            iconSize: theme.z(14)
            color: "transparent"
            onClicked: root.open("launcher", this)
            // Right click: new window and the like, for the app shown here.
            MouseArea {
                anchors.fill: parent
                enabled: root.appIcon !== ""
                acceptedButtons: Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: root.open("app", parent)
            }
            Image {
                visible: root.appIcon !== ""
                anchors.centerIn: parent
                width: theme.z(20); height: width
                // Exactly the size it is drawn, so it stays sharp.
                sourceSize: Qt.size(width * Screen.devicePixelRatio, width * Screen.devicePixelRatio)
                source: root.appIcon
            }
        }
        WorkspaceDots {
            id: dots
            zoom: root.zoom
            visible: root.prefs.values.workspaces && root.workspaces.desktops.length > 1
            anchors.verticalCenter: parent.verticalCenter
            workspaces: root.workspaces
        }
        ConsoleButton { visible: root.consoleSide === "left"; zoom: root.zoom; anchors.verticalCenter: parent.verticalCenter; busy: root.consoleBusy; onClicked: root.consoleRequested(true, mapToItem(root, width / 2, 0).x) }
        ConsoleButton { code: "album"; visible: root.musicSide === "left"; zoom: root.zoom; anchors.verticalCenter: parent.verticalCenter; onClicked: root.musicRequested(mapToItem(root, width / 2, 0).x) }
    }

    Row {
        id: middleRow
        visible: root.spread
        // Grouped like the notch's own contents; see IdleView.
        readonly property bool hasMedia: music.showMedia
        readonly property bool hasClock: root.prefs.values.clock || timerChip.timerShown
        readonly property bool hasIcons: root.consoleSide === "middle" || root.musicSide === "middle"
        height: parent.height
        spacing: music.outer
        // The whole of it stays centred. When something comes or goes the rest
        // makes room smoothly: both movements run together.
        x: Math.round((parent.width - width) / 2)
        property bool settled: false
        Timer { interval: 1500; running: true; onTriggered: middleRow.settled = true }
        Behavior on x { enabled: middleRow.settled && !Motion.reduced; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        move: Transition { enabled: middleRow.settled && !Motion.reduced; NumberAnimation { properties: "x"; duration: 240; easing.type: Easing.OutCubic } }

        IdleView {
            zoom: root.zoom
            id: music
            part: "media"
            onMusicHeld: root.musicHeld(root.mediaX())
            onSourceClicked: root.sourceRequested(root.mediaX())
            visible: showMedia
            width: implicitWidth
            height: parent.height
            prefs: root.prefs
            workspaces: root.workspaces
            microphone: root.microphone
            player: root.player
        }
        BarSplit { zoom: root.zoom; visible: music.lines && middleRow.hasMedia && middleRow.hasClock }
        Row {
            visible: middleRow.hasClock
            height: parent.height
            spacing: music.inner
            StyledText {
                id: clock
                visible: root.prefs.values.clock
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(root.now, "ddd d MMM    " + root.prefs.timeFormat)
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body
                font.weight: Font.DemiBold
                HoverHandler { id: clockHover; margin: 8 }
                MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: root.open("calendar", clock) }
            }
            // The running timer, beside the clock.
            IdleView {
                zoom: root.zoom
                id: timerChip
                part: "timer"
                visible: timerShown
                width: implicitWidth
                height: parent.height
                prefs: root.prefs
                workspaces: root.workspaces
                microphone: root.microphone
                keeper: root.keeper
                onTimerClicked: root.pageRequested("timer", timerChip.mapToItem(root, width / 2, 0).x)
            }
        }
        BarSplit { zoom: root.zoom; visible: music.lines && (middleRow.hasMedia || middleRow.hasClock) && middleRow.hasIcons }
        Row {
            visible: middleRow.hasIcons
            height: parent.height
            spacing: music.inner
            ConsoleButton { visible: root.consoleSide === "middle"; zoom: root.zoom; anchors.verticalCenter: parent.verticalCenter; busy: root.consoleBusy; onClicked: root.consoleRequested(true, mapToItem(root, width / 2, 0).x) }
            ConsoleButton { code: "album"; visible: root.musicSide === "middle"; zoom: root.zoom; anchors.verticalCenter: parent.verticalCenter; onClicked: root.musicRequested(mapToItem(root, width / 2, 0).x) }
        }
        BarSplit { zoom: root.zoom; visible: music.lines && (middleRow.hasMedia || middleRow.hasClock || middleRow.hasIcons) && micPart.hasNotes }
        // An app is using the microphone, in the middle where it is seen.
        IdleView {
            id: micPart
            zoom: root.zoom
            part: "mic"
            visible: hasNotes
            width: implicitWidth
            height: parent.height
            prefs: root.prefs
            workspaces: root.workspaces
            microphone: root.microphone
            onJobsClicked: root.open("jobs", micPart)
        }
    }

    Row {
        id: rightSide
        visible: root.spread
        // As far from the screen's edge as the app icon on the left.
        anchors.right: parent.right; anchors.rightMargin: theme.spacing.md + root.appPad
        height: parent.height
        spacing: root.gap

        ConsoleButton { visible: root.consoleSide === "right"; zoom: root.zoom; anchors.verticalCenter: parent.verticalCenter; busy: root.consoleBusy; onClicked: root.consoleRequested(true, mapToItem(root, width / 2, 0).x) }
        ConsoleButton { code: "album"; visible: root.musicSide === "right"; zoom: root.zoom; anchors.verticalCenter: parent.verticalCenter; onClicked: root.musicRequested(mapToItem(root, width / 2, 0).x) }

        // Waiting notifications.
        BarBell { visible: root.pending > 0 && root.prefs.values.notifications && root.prefs.values.barNotifications; anchors.verticalCenter: parent.verticalCenter; zoom: root.zoom; count: root.pending; quiet: root.prefs.values.focus }

        BarIcon {
            visible: root.prefs.values.barWifi
            code: root.wired ? "lan" : Networking.wifiEnabled && root.wifi && root.wifi.connected ? "wifi" : "wifi_off"
            anchors.verticalCenter: parent.verticalCenter
            zoom: root.zoom
            onClicked: root.open("wifi", this)
        }
        BarIcon {
            visible: root.prefs.values.barBluetooth
            code: root.adapter && root.adapter.enabled ? "bluetooth" : "bluetooth_disabled"
            anchors.verticalCenter: parent.verticalCenter
            zoom: root.zoom
            onClicked: root.open("bluetooth", this)
        }
        BarIcon {
            visible: root.prefs.values.barSound
            code: root.audio.icon
            anchors.verticalCenter: parent.verticalCenter
            zoom: root.zoom
            onClicked: root.open("sound", this)
        }
        Rectangle {
            id: charge
            visible: root.prefs.values.barBattery && !!(root.battery && root.battery.isLaptopBattery)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.ceil(chargeText.implicitWidth)
            height: theme.z(28)
            radius: height / 2
            color: "transparent"
            StyledText {
                id: chargeText
                anchors.centerIn: parent
                text: charge.visible ? Math.round(root.battery.percentage * 100) + "%" : ""
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body
                font.weight: Font.DemiBold
            }
            MouseArea { id: chargeMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.open("battery", charge) }
        }
    }

    // Rounded screen corners, tucked under the bar.
    Repeater {
        model: root.prefs.values.corners || root.prefs.values.cornersTopOnly ? 2 : 0
        Shape {
            id: corner
            required property int index
            x: index ? root.width - width : 0
            y: root.height
            readonly property int size: theme.z(18)
            width: size; height: size
            preferredRendererType: Shape.CurveRenderer
            transform: Scale { origin.x: corner.size / 2; xScale: corner.index ? -1 : 1 }
            ShapePath {
                strokeWidth: -1
                fillColor: theme.colors.notch
                startX: 0; startY: 0
                PathLine { x: corner.size; y: 0 }
                PathArc { x: 0; y: corner.size; radiusX: corner.size; radiusY: corner.size; direction: PathArc.Counterclockwise }
                PathLine { x: 0; y: 0 }
            }
        }
    }

    // Last, so on top: clicks with a key held, icons included.
    KeyClicks { anchors.fill: parent; prefs: root.prefs; onAsked: (page, x) => root.keyClicked(page, x) }
}
