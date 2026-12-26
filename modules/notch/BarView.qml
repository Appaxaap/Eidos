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
    signal consoleRequested(bool click, real x)
    // The music player's icon, the same.
    property bool musics: false
    signal musicRequested(real x)
    signal sourceRequested(real x)
    signal musicHeld(real x)
    signal keyClicked(string page, real x)  // with Ctrl, Shift or Alt
    // Edit mode: everything on it can be dragged to another place.
    property bool editing: false
    property bool consolesNow: consoles     // really there, not only for edit mode
    property bool musicsNow: musics
    property Item ghost: null
    signal editTapped(real x)
    signal clockTapped(real x)
    signal handled()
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
        consolesNow: root.consolesNow
        musicsNow: root.musicsNow
        editing: root.editing && !root.spread
        ghost: root.ghost
        onEditTapped: root.editTapped(middle.x + middle.width / 2)
        onHandled: root.handled()
        consoleBusy: root.consoleBusy
        musics: root.musics
        onMusicClicked: root.musicRequested(middle.x + middle.width / 2)
        onConsoleClicked: root.consoleRequested(true, middle.x + middle.width / 2)
        onMusicHeld: root.musicHeld(root.mediaX())
        onSourceClicked: root.sourceRequested(root.mediaX())
        clockClicks: true
        onClockTapped: root.clockTapped(middle.x + middle.width / 2)
        HoverHandler { id: middleHover }
    }

    // Spread out: a left, middle and right zone. Everything has its usual place
    // in one of them until it is dragged somewhere else in edit mode.
    Arranger {
        id: arranger
        readonly property string consoleAt: root.prefs.values.consoleIconSide
        readonly property string musicAt: root.prefs.values.musicIconSide
        readonly property var icons: at => (consoleAt === at ? ["console"] : []).concat(musicAt === at ? ["music"] : [])
        usual: [["app", "dots", ...icons("left"), "meters"], ["media", "clock", "timer", ...icons("middle"), "mic"],
            ["traffic", ...icons("right"), "bell", "wifi", "bluetooth", "sound", "battery"]]
        saved: root.prefs.values.barLayout
        sides: ({ console: consoleAt, music: musicAt })
        slots: [appSlot, dotsSlot, consoleSlot, musicSlot, readingsSlot, mediaSlot, clockSlot, timerSlot, micSlot, trafficSlot, bellSlot, wifiSlot, bluetoothSlot, soundSlot, batterySlot]
        // The middle is grouped like the notch's own contents; see IdleView.
        gapOf: (a, b, zone) => zone === 1 ? (a.group === b.group || (a.group === "end" && b.group === "icon") ? music.inner : music.outer)
            : zone === 0 && ["dots", "console", "music"].includes(a.key) && ["dots", "console", "music"].includes(b.key) ? root.gap - root.appPad : root.gap
        lines: music.lines
        lined: 1
        editing: root.editing
    }
    Timer { interval: 1500; running: true; onTriggered: arranger.settled = true }
    // As far from the screen's edge at either end, measured from what is drawn.
    readonly property int edge: theme.spacing.md + appPad
    readonly property var leftPlan: arranger.lay(arranger.now[0], 0, "")
    readonly property var midPlan: arranger.lay(arranger.now[1], 1, "")
    readonly property var rightPlan: arranger.lay(arranger.now[2], 2, "")
    // The whole of the middle stays centred. When something comes or goes the
    // rest makes room smoothly.
    readonly property int midX: Math.round((width - midPlan.end) / 2)
    function midway(key) { return midPlan.at[key] !== undefined }
    function spotOf(key) {
        if (leftPlan.at[key] !== undefined) return edge + leftPlan.at[key]
        if (midPlan.at[key] !== undefined) return midX + midPlan.at[key]
        return rightPlan.at[key] !== undefined ? width - edge - rightPlan.end + rightPlan.at[key] : 0
    }
    readonly property bool lastLeft: {
        const here = arranger.now[0].filter(k => leftPlan.at[k] !== undefined)
        return here[here.length - 1] === "meters"
    }

    Item {
        id: stage
        anchors.fill: parent
        Repeater {
            model: root.spread ? root.midPlan.splits.length : 0
            BarSplit { required property int index; zoom: root.zoom; x: root.midX + (root.midPlan.splits[index] ?? 0) }
        }
        BarSlot {
            id: appSlot
            places: arranger; key: "app"; shown: root.spread; spot: root.spotOf(key); zoom: root.zoom
            before: root.appPad; after: root.appPad; glides: root.midway(key)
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
        }
        BarSlot {
            id: dotsSlot
            places: arranger; key: "dots"; shown: root.spread && root.prefs.values.workspaces && root.workspaces.desktops.length > 1; spot: root.spotOf(key); zoom: root.zoom
            group: "end"; glides: root.midway(key)
            WorkspaceDots {
                id: dots
                zoom: root.zoom
                anchors.verticalCenter: parent.verticalCenter
                workspaces: root.workspaces
            }
        }
        BarSlot {
            id: consoleSlot
            places: arranger; key: "console"; shown: root.spread && root.consoles; spot: root.spotOf(key); zoom: root.zoom
            group: "icon"; absent: !root.consolesNow; glides: root.midway(key)
            ConsoleButton { zoom: root.zoom; anchors.verticalCenter: parent.verticalCenter; busy: root.consoleBusy; onClicked: root.consoleRequested(true, mapToItem(root, width / 2, 0).x) }
        }
        BarSlot {
            id: musicSlot
            places: arranger; key: "music"; shown: root.spread && root.musics; spot: root.spotOf(key); zoom: root.zoom
            group: "icon"; absent: !root.musicsNow; glides: root.midway(key)
            ConsoleButton { code: "album"; zoom: root.zoom; anchors.verticalCenter: parent.verticalCenter; onClicked: root.musicRequested(mapToItem(root, width / 2, 0).x) }
        }
        // After the workspaces when spread out, otherwise just left of the middle.
        BarSlot {
            id: readingsSlot
            places: arranger; key: "meters"; shown: root.prefs.monitorOnBar && root.stats.memoryTotal > 0 && !readings.empty; zoom: root.zoom
            group: "meters"; before: readings.pad; after: readings.pad; glides: root.midway(key)
            spot: root.spread ? root.spotOf(key) : middle.x - width - theme.spacing.md
            BarMeters {
                id: readings
                onOpened: page => root.open(page, readings)
                zoom: root.zoom
                anchors.verticalCenter: parent.verticalCenter
                stats: root.stats
                prefs: root.prefs
                // Never into the middle, where it stands last on the left.
                room: root.spread ? (root.lastLeft ? root.midX - root.gap - readingsSlot.spot : Infinity) : middle.x
            }
        }
        BarSlot {
            id: mediaSlot
            places: arranger; key: "media"; shown: root.spread && music.showMedia; spot: root.spotOf(key); zoom: root.zoom
            absent: root.player === null; glides: root.midway(key)
            IdleView {
                zoom: root.zoom
                id: music
                part: "media"
                onMusicHeld: root.musicHeld(root.mediaX())
                onSourceClicked: root.sourceRequested(root.mediaX())
                width: implicitWidth
                height: parent.height
                prefs: root.prefs
                workspaces: root.workspaces
                microphone: root.microphone
                player: root.player
                staging: root.editing
            }
        }
        BarSlot {
            id: clockSlot
            places: arranger; key: "clock"; shown: root.spread && root.prefs.values.clock; spot: root.spotOf(key); zoom: root.zoom
            glides: root.midway(key)
            StyledText {
                id: clock
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDateTime(root.now, "ddd d MMM    " + root.prefs.timeFormat)
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body
                font.weight: Font.DemiBold
                HoverHandler { id: clockHover; margin: 8 }
                MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: root.clockTapped(clock.mapToItem(root, clock.width / 2, 0).x) }
            }
        }
        // The running timer, beside the clock.
        BarSlot {
            id: timerSlot
            places: arranger; key: "timer"; shown: root.spread && timerChip.timerShown; spot: root.spotOf(key); zoom: root.zoom
            group: "clock"; absent: !timerChip.timerActive && !timerChip.watchActive; glides: root.midway(key)
            IdleView {
                zoom: root.zoom
                id: timerChip
                part: "timer"
                width: implicitWidth
                height: parent.height
                prefs: root.prefs
                workspaces: root.workspaces
                microphone: root.microphone
                keeper: root.keeper
                staging: root.editing
                onTimerClicked: root.pageRequested("timer", timerChip.mapToItem(root, width / 2, 0).x)
            }
        }
        // An app is using the microphone, in the middle where it is seen.
        BarSlot {
            id: micSlot
            places: arranger; key: "mic"; shown: root.spread && micPart.hasNotes; spot: root.spotOf(key); zoom: root.zoom
            absent: !micPart.notesNow; glides: root.midway(key)
            IdleView {
                zoom: root.zoom
                id: micPart
                part: "mic"
                width: implicitWidth
                height: parent.height
                prefs: root.prefs
                workspaces: root.workspaces
                microphone: root.microphone
                onJobsClicked: root.open("jobs", micPart)
                staging: root.editing
            }
        }
        // The network speed: on the right, before the status icons when spread out, otherwise just right of the middle.
        BarSlot {
            id: trafficSlot
            places: arranger; key: "traffic"; shown: root.prefs.monitorOnBar && root.stats.memoryTotal > 0 && !traffic.empty; zoom: root.zoom
            group: "meters"; before: traffic.pad; after: traffic.pad; glides: root.midway(key)
            spot: root.spread ? root.spotOf(key) : middle.x + middle.width + theme.spacing.md
            BarMeters {
                id: traffic
                onOpened: page => root.open(page, traffic)
                zoom: root.zoom
                anchors.verticalCenter: parent.verticalCenter
                stats: root.stats
                prefs: root.prefs
                network: true
            }
        }
        // Waiting notifications.
        BarSlot {
            id: bellSlot
            places: arranger; key: "bell"; shown: root.spread && (root.pending > 0 || root.editing) && root.prefs.values.notifications && root.prefs.values.barNotifications; spot: root.spotOf(key); zoom: root.zoom
            group: "end"; absent: root.pending === 0; glides: root.midway(key)
            BarBell { anchors.verticalCenter: parent.verticalCenter; zoom: root.zoom; count: root.pending || 1; quiet: root.prefs.values.focus }
        }
        BarSlot {
            id: wifiSlot
            places: arranger; key: "wifi"; shown: root.spread && root.prefs.values.barWifi; spot: root.spotOf(key); zoom: root.zoom
            group: "status"; glides: root.midway(key)
            BarIcon {
                code: root.wired ? "lan" : Networking.wifiEnabled && root.wifi && root.wifi.connected ? "wifi" : "wifi_off"
                anchors.verticalCenter: parent.verticalCenter
                zoom: root.zoom
                onClicked: root.open("wifi", this)
            }
        }
        BarSlot {
            id: bluetoothSlot
            places: arranger; key: "bluetooth"; shown: root.spread && root.prefs.values.barBluetooth; spot: root.spotOf(key); zoom: root.zoom
            group: "status"; glides: root.midway(key)
            BarIcon {
                code: root.adapter && root.adapter.enabled ? "bluetooth" : "bluetooth_disabled"
                anchors.verticalCenter: parent.verticalCenter
                zoom: root.zoom
                onClicked: root.open("bluetooth", this)
            }
        }
        BarSlot {
            id: soundSlot
            places: arranger; key: "sound"; shown: root.spread && root.prefs.values.barSound; spot: root.spotOf(key); zoom: root.zoom
            group: "status"; glides: root.midway(key)
            BarIcon {
                code: root.audio.icon
                anchors.verticalCenter: parent.verticalCenter
                zoom: root.zoom
                onClicked: root.open("sound", this)
            }
        }
        BarSlot {
            id: batterySlot
            places: arranger; key: "battery"; shown: root.spread && root.prefs.values.barBattery && !!(root.battery && root.battery.isLaptopBattery); spot: root.spotOf(key); zoom: root.zoom
            group: "status"; glides: root.midway(key)
            Rectangle {
                id: charge
                anchors.verticalCenter: parent.verticalCenter
                width: Math.ceil(chargeText.implicitWidth)
                height: theme.z(28)
                radius: height / 2
                color: "transparent"
                StyledText {
                    id: chargeText
                    anchors.centerIn: parent
                    text: root.battery ? Math.round(root.battery.percentage * 100) + "%" : ""
                    color: theme.colors.primaryText
                    font.pixelSize: theme.typography.body
                    font.weight: Font.DemiBold
                }
                MouseArea { id: chargeMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.open("battery", charge) }
            }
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
    Loader {
        anchors.fill: parent
        z: 100
        active: root.ghost !== null
        sourceComponent: ArrangeLayer {
            places: arranger
            ghost: root.ghost
            editing: root.editing && root.spread
            stage: stage
            zones: (lists, without) => lists.map((keys, zone) => {
                const l = arranger.lay(keys, zone, without)
                const x = zone === 0 ? root.edge : zone === 1 ? Math.round((root.width - l.end) / 2) : root.width - root.edge - l.end
                return { x: x, end: x + l.end, at: l.at }
            })
            onTapped: x => root.editTapped(x)
            onHandled: root.handled()
            onSaved: layout => root.prefs.values.barLayout = layout
        }
    }
}
