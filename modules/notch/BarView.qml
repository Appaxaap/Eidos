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
    property string openView: "idle"
    // x is where the panel should hang.
    signal pageRequested(string page, real x)
    // The console: an icon beside the clock while one is running, and a middle
    // click anywhere empty. click: from the icon, not a middle click.
    property bool consoles: false
    property bool consoleBusy: false
    signal consoleRequested(bool click)
    function open(page, item) { pageRequested(page, item.mapToItem(root, item.width / 2, 0).x) }
    Theme { id: theme; host: root }

    Rectangle { anchors.fill: parent; color: theme.colors.notch }

    // Left click: controls. Right click: app menu. Scroll: workspaces.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: event => event.button === Qt.MiddleButton ? root.consoleRequested(false) : root.pageRequested(event.button === Qt.RightButton ? "launcher" : "controls", event.x)
        onWheel: event => root.workspaces.step(event.angleDelta.y > 0 ? -1 : 1)
    }

    IdleView {
        id: middle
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
        HoverHandler { id: middleHover }
    }

    // After the workspaces when spread out, otherwise just left of the middle.
    BarMeters {
        visible: root.prefs.values.monitor && root.prefs.values.barMeters && (root.prefs.values.monitorCpu || root.prefs.values.monitorRam || root.prefs.values.monitorDisk) && root.prefs.values.monitorBar && root.stats.memoryTotal > 0
        anchors.verticalCenter: parent.verticalCenter
        x: root.spread ? leftSide.x + leftSide.width + theme.spacing.md : middle.x - width - theme.spacing.md
        stats: root.stats
        shown: ({ cpu: root.prefs.shownMeters.cpu, ram: root.prefs.shownMeters.ram, disk: root.prefs.shownMeters.disk, net: false })
    }

    // The network speed sits on the right, before the status icons when spread out, otherwise just right of the middle.
    BarMeters {
        visible: root.prefs.values.monitor && root.prefs.values.barNetSpeed && root.prefs.values.monitorNetwork && root.prefs.values.monitorBar && root.stats.memoryTotal > 0
        anchors.verticalCenter: parent.verticalCenter
        x: root.spread ? rightSide.x - width : middle.x + middle.width + theme.spacing.md + (root.consoles ? 34 : 0)
        stats: root.stats
        shown: ({ cpu: false, ram: false, disk: false, net: true })
    }

    Row {
        id: leftSide
        visible: root.spread
        x: theme.spacing.md
        height: parent.height
        spacing: theme.spacing.md
        IconButton {
            id: appButton
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 28; implicitHeight: 28
            HoverHandler { id: appHover }
            // A dot for each window, once there is more than one.
            Row {
                visible: root.appIcon !== "" && root.appWindows > 1
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -2
                spacing: 2
                Repeater {
                    model: Math.min(root.appWindows, 4)
                    Rectangle { width: 4; height: 4; radius: 2; color: theme.colors.accent }
                }
            }
            // The app in front, or the grid when there is none.
            code: root.appIcon ? "" : "apps"
            iconSize: 14
            active: root.openView === "launcher"
            color: active ? theme.colors.accent : hovered ? theme.colors.notchHover : "transparent"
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
                width: 20; height: 20
                sourceSize: Qt.size(40, 40)
                source: root.appIcon
            }
        }
        WorkspaceDots {
            visible: root.prefs.values.workspaces && root.workspaces.desktops.length > 1
            anchors.verticalCenter: parent.verticalCenter
            workspaces: root.workspaces
        }
    }

    // Not spread out, the middle is one piece: the icon goes beside it.
    ConsoleButton { visible: root.consoles && !root.spread; x: middle.x + middle.width + theme.spacing.sm; anchors.verticalCenter: parent.verticalCenter; busy: root.consoleBusy; onClicked: root.consoleRequested(true) }

    Row {
        id: middleRow
        visible: root.spread
        anchors.horizontalCenter: parent.horizontalCenter
        height: parent.height
        spacing: theme.spacing.md

        IdleView {
            id: music
            part: "media"
            visible: showMedia
            width: implicitWidth
            height: parent.height
            prefs: root.prefs
            workspaces: root.workspaces
            microphone: root.microphone
            player: root.player
        }
        Rectangle {
            visible: music.showMedia && clock.visible
            anchors.verticalCenter: parent.verticalCenter
            width: 1; height: 14
            color: theme.colors.notchHover
        }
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
        // Part of the row, so the middle centres itself again when it comes and goes.
        ConsoleButton { visible: root.consoles && root.spread; anchors.verticalCenter: parent.verticalCenter; busy: root.consoleBusy; onClicked: root.consoleRequested(true) }
        // An app is using the microphone, in the middle where it is seen.
        IdleView {
            id: micPart
            part: "mic"
            visible: !empty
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
        anchors.right: parent.right; anchors.rightMargin: theme.spacing.md
        height: parent.height
        spacing: theme.spacing.xs

        // Waiting notifications.
        IdleView {
            part: "status"
            visible: showBell   // otherwise it leaves a gap before the icons
            width: implicitWidth
            height: parent.height
            prefs: root.prefs
            workspaces: root.workspaces
            microphone: root.microphone
            player: root.player
            pending: root.pending
            bell: root.prefs.values.barNotifications
        }

        component Status: IconButton {
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 28; implicitHeight: 28
            iconSize: 15
            property string page
            active: root.openView === page
            color: active ? theme.colors.accent : hovered ? theme.colors.notchHover : "transparent"
            onClicked: root.open(page, this)
        }
        Status {
            visible: root.prefs.values.barWifi
            code: root.wired ? "lan" : Networking.wifiEnabled && root.wifi && root.wifi.connected ? "wifi" : "wifi_off"
            page: "wifi"
        }
        Status {
            visible: root.prefs.values.barBluetooth
            code: root.adapter && root.adapter.enabled ? "bluetooth" : "bluetooth_disabled"
            page: "bluetooth"
        }
        Status {
            visible: root.prefs.values.barSound
            code: root.audio.icon
            page: "sound"
        }
        Rectangle {
            id: charge
            visible: root.prefs.values.barBattery && !!(root.battery && root.battery.isLaptopBattery)
            anchors.verticalCenter: parent.verticalCenter
            width: chargeText.width + theme.spacing.md
            height: 28
            radius: 14
            color: root.openView === "battery" ? theme.colors.accent : chargeMouse.containsMouse ? theme.colors.notchHover : "transparent"
            StyledText {
                id: chargeText
                anchors.centerIn: parent
                text: charge.visible ? Math.round(root.battery.percentage * 100) + "%" : ""
                color: root.openView === "battery" ? theme.colors.background : theme.colors.primaryText
                font.pixelSize: theme.typography.caption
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
            width: 18; height: 18
            preferredRendererType: Shape.CurveRenderer
            transform: Scale { origin.x: 9; xScale: corner.index ? -1 : 1 }
            ShapePath {
                strokeWidth: -1
                fillColor: theme.colors.notch
                startX: 0; startY: 0
                PathLine { x: 18; y: 0 }
                PathArc { x: 0; y: 18; radiusX: 18; radiusY: 18; direction: PathArc.Counterclockwise }
                PathLine { x: 0; y: 0 }
            }
        }
    }
}
