pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import "../../ui"
import "../../ui/components"
import "../../services"

Item {
    id: root
    required property var audio
    required property var brightness
    required property var prefs
    required property var notifications
    required property var stats
    property var weather: null
    property date now: new Date()
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var network: wifi ? wifi.networks.values.find(n => n.connected) ?? null : null
    readonly property var connectedDevice: adapter ? adapter.devices.values.find(d => d.connected) ?? null : null
    readonly property var battery: UPower.displayDevice
    property bool nightEnabled: false
    property bool nightInhibited: false
    signal pageRequested(string page)
    signal dismissed()
    signal replyRequested(var notification)
    // Notifications get a column on the right, or sit under the buttons.
    readonly property bool aside: prefs.values.notifications && prefs.values.notificationsAside
    // "wifi", "bluetooth" or "battery" shows that screen where the buttons are, so
    // the panel stays under the pointer.
    property string detail: ""
    readonly property bool typing: !!details.item && !!details.item.typing
    readonly property bool holding: !!details.item && !!details.item.holding
    implicitHeight: details.item ? Math.max(main.implicitHeight, details.item.implicitHeight) : main.implicitHeight
    onDetailChanged: if (detail) { loaded = detail; tray.close() }
    // 0 shows the buttons, 1 the list. The list stays loaded while it slides away.
    property string loaded: ""
    property real reveal: detail ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: theme.animation.slow; easing.type: Easing.OutCubic } }
    Component.onCompleted: loaded = detail
    Theme { id: theme }
    readonly property bool usageShown: prefs.values.monitor && prefs.values.monitorControls && !prefs.monitorOnBar

    function settings(module) {
        Launch.run(["kcmshell6", module])
        root.dismissed()
    }
    function refresh() { nightState.running = true }
    onEnabledChanged: if (!enabled) { tray.close(); detail = "" }
    function toggleNightLight() {
        if (!nightEnabled) { settings("kcm_nightlight"); return }
        Quickshell.execDetached(["qdbus6", "org.kde.kglobalaccel", "/component/kwin", "invokeShortcut", "Toggle Night Color"])
        nightRefresh.restart()
    }

    Process {
        id: nightState
        command: ["qdbus6", "org.kde.KWin", "/org/kde/KWin/NightLight", "org.freedesktop.DBus.Properties.GetAll", "org.kde.KWin.NightLight"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.nightEnabled = /^enabled: true$/m.test(text)
                root.nightInhibited = /^inhibited: true$/m.test(text)
            }
        }
    }
    Timer { id: nightRefresh; interval: 300; onTriggered: root.refresh() }

    // A row inside the network block. Clicking it shows the list to choose from.
    component Link: Rectangle {
        id: link
        property string code
        property string title
        property string subtitle
        property bool active: false
        signal opened()
        height: 42
        radius: height / 2
        color: linkMouse.containsMouse ? theme.colors.notchHover : "transparent"
        Rectangle {
            id: knob
            x: 1
            anchors.verticalCenter: parent.verticalCenter
            width: 40; height: 40; radius: 20
            color: link.active ? theme.colors.accent : theme.colors.notchHover
            Glyph { anchors.centerIn: parent; code: link.code; size: 18; color: link.active ? theme.colors.background : theme.colors.primaryText }
        }
        Column {
            anchors.left: knob.right; anchors.leftMargin: theme.spacing.sm
            anchors.right: arrow.left; anchors.rightMargin: theme.spacing.xs
            anchors.verticalCenter: parent.verticalCenter
            StyledText { width: parent.width; elide: Text.ElideRight; text: link.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
            StyledText { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: link.subtitle; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
        }
        Glyph { id: arrow; anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm; anchors.verticalCenter: parent.verticalCenter; code: "chevron_right"; size: 12; color: theme.colors.secondaryText }
        MouseArea { id: linkMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: link.opened() }
    }

    // A small switch: the whole pill flips it.
    component Chip: Rectangle {
        id: chip
        property string code
        property string title
        property bool active: false
        signal toggled()
        height: 48
        radius: height / 2
        color: chipMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
        Rectangle {
            x: 5
            anchors.verticalCenter: parent.verticalCenter
            width: 38; height: 38; radius: 19
            color: chip.active ? theme.colors.accent : theme.colors.notchHover
            Glyph { anchors.centerIn: parent; code: chip.code; size: 15; color: chip.active ? theme.colors.background : theme.colors.primaryText }
        }
        StyledText { x: 51; width: parent.width - x - theme.spacing.sm; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: chip.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
        MouseArea { id: chipMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.toggled() }
    }

    // An upright slider that fills from the bottom. The arrow opens KDE's settings.
    component Tall: Rectangle {
        id: tall
        property string code
        property real value: 0
        property bool dimmed: false
        property bool iconClicks: false
        signal moved(real value)
        signal iconClicked()
        signal opened()
        // The fill never gets shorter than this, so the icon always sits on it.
        readonly property int foot: 66
        readonly property real filled: foot + (height - foot) * Math.max(0, Math.min(1, value))
        width: 62
        radius: 22
        color: theme.colors.notchRaised

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: tall.filled
            radius: tall.radius
            color: tall.dimmed ? theme.colors.secondaryText : theme.colors.primaryText
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            preventStealing: true
            function update(y) { tall.moved(Math.max(0, Math.min(1, (height - y - tall.foot / 2) / (height - tall.foot)))) }
            onPressed: event => update(event.y)
            onPositionChanged: event => update(event.y)
            onWheel: event => tall.moved(Math.max(0, Math.min(1, tall.value + (event.angleDelta.y > 0 ? 0.05 : -0.05))))
        }
        Glyph {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 12
            code: tall.code
            size: 19
            color: theme.colors.background
            MouseArea { anchors.fill: parent; anchors.margins: -10; enabled: tall.iconClicks; cursorShape: Qt.PointingHandCursor; onClicked: tall.iconClicked() }
        }
        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 40
            text: Math.round(tall.value * 100) + "%"
            color: theme.colors.background
            font.pixelSize: theme.typography.caption
            font.weight: Font.Bold
        }
        Glyph {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8
            code: "chevron_right"
            size: 12
            // Dark once the fill reaches up here.
            color: tall.filled > tall.height - 20 ? theme.colors.background : theme.colors.secondaryText
            MouseArea { anchors.fill: parent; anchors.margins: -7; cursorShape: Qt.PointingHandCursor; onClicked: tall.opened() }
        }
    }

    Column {
        id: main
        width: root.aside ? 408 : root.width
        spacing: theme.spacing.sm
        // Hidden, not removed: the panel keeps this height while a list is open.
        // The buttons leave in the first half, the list arrives in the second.
        opacity: Math.max(0, 1 - root.reveal * 2)
        x: -32 * root.reveal
        enabled: !root.detail

        // Switches on the left, brightness and volume upright beside them.
        Row {
            id: controlsRow
            width: parent.width
            spacing: theme.spacing.sm

            Column {
                id: switches
                width: controlsRow.width - sound.width - controlsRow.spacing - (display.visible ? display.width + controlsRow.spacing : 0)
                spacing: theme.spacing.sm
                Rectangle {
                    width: parent.width
                    height: 108
                    radius: theme.radius.lg
                    color: theme.colors.notchRaised
                    Column {
                        x: theme.spacing.sm; y: theme.spacing.sm
                        width: parent.width - x * 2
                        spacing: theme.spacing.sm
                        Link {
                            width: parent.width
                            active: Networking.wifiEnabled
                            code: Networking.wifiEnabled ? "wifi" : "wifi_off"
                            title: "Wi-Fi"
                            subtitle: !Networking.wifiEnabled ? "Off" : root.network ? root.network.name : "Not connected"
                                onOpened: root.detail = "wifi"
                        }
                        Link {
                            width: parent.width
                            active: !!(root.adapter && root.adapter.enabled)
                            code: active ? "bluetooth" : "bluetooth_disabled"
                            title: "Bluetooth"
                            subtitle: !active ? "Off" : root.connectedDevice ? root.connectedDevice.name : "On"
                                onOpened: root.detail = "bluetooth"
                        }
                    }
                }
                Row {
                    width: parent.width
                    spacing: theme.spacing.sm
                    Chip {
                        width: (switches.width - parent.spacing) / 2
                        code: "do_not_disturb_on"
                        title: "Focus"
                        active: root.prefs.values.focus
                        onToggled: root.prefs.values.focus = !root.prefs.values.focus
                    }
                    Chip {
                        width: (switches.width - parent.spacing) / 2
                        code: "bedtime"
                        title: "Night"
                        active: root.nightEnabled && !root.nightInhibited
                        onToggled: root.toggleNightLight()   // opens its setup the first time
                    }
                }
            }
            Tall {
                id: display
                visible: root.brightness.available
                height: switches.height
                code: "brightness_6"
                value: root.brightness.value
                onMoved: value => root.brightness.setBrightness(value)
                onOpened: root.settings("kcm_kscreen")
            }
            Tall {
                id: sound
                height: switches.height
                code: root.audio.muted ? "volume_off" : "volume_up"
                value: root.audio.volume
                dimmed: root.audio.muted
                iconClicks: true
                onIconClicked: root.audio.toggleMute()
                onMoved: value => root.audio.setVolume(value)
                onOpened: root.settings("kcm_pulseaudio")
            }
        }

        // The time (opens the calendar) and, if wanted, how busy the PC is.
        Row {
            id: middle
            visible: !tray.menuOpen
            width: parent.width
            spacing: theme.spacing.sm
            readonly property real half: (width - spacing) / 2
            Rectangle {
                width: root.usageShown ? middle.half : middle.width
                height: 92
                radius: theme.radius.lg
                color: clockMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                Column {
                    x: theme.spacing.lg
                    anchors.verticalCenter: parent.verticalCenter
                    StyledText { text: Qt.formatTime(root.now, "h:mm AP"); color: theme.colors.primaryText; font.pixelSize: 36; font.weight: Font.Black }
                    StyledText { text: Qt.formatDate(root.now, "ddd, d MMMM"); color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
                    // The city has a line of its own, so a long name is not squeezed beside the date.
                    Row {
                        visible: root.weather !== null && root.prefs.values.weather && root.weather.ready
                        spacing: 3
                        Glyph { anchors.verticalCenter: parent.verticalCenter; code: "location_on"; size: 12; color: theme.colors.accent }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, 112)
                            elide: Text.ElideRight
                            text: root.weather ? root.weather.place : ""
                            color: theme.colors.secondaryText
                            font.pixelSize: theme.typography.caption
                        }
                    }
                }
                // The weather fills the right side of the card.
                Column {
                    visible: root.weather !== null && root.prefs.values.weather && root.weather.ready
                    anchors.right: parent.right; anchors.rightMargin: theme.spacing.lg
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Glyph { anchors.right: parent.right; code: root.weather ? root.weather.kind.icon : "cloud"; size: 28; color: theme.colors.accent }
                    StyledText {
                        anchors.right: parent.right
                        text: root.weather ? root.weather.degrees + root.weather.unit : ""
                        color: theme.colors.primaryText
                        font.pixelSize: 20
                        font.weight: Font.Bold
                    }
                }
                MouseArea { id: clockMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pageRequested("calendar") }
            }
            SystemCard {
                visible: root.usageShown
                width: middle.half
                height: 92
                compact: true
                stats: root.stats
                onOpened: root.dismissed()
            }
        }

        NotificationList {
            visible: root.prefs.values.notifications && !root.aside && !tray.menuOpen
            width: parent.width
            service: root.notifications
            onReplyRequested: n => root.replyRequested(n)
        }

        TrayCard {
            id: tray
            width: parent.width
            onUsed: root.dismissed()
        }

        // Battery on the left, screenshot, settings and power on the right.
        Item {
            width: parent.width
            height: 34
            Rectangle {
                visible: !!(root.battery && root.battery.isLaptopBattery)
                width: batteryLine.width + theme.spacing.md * 2
                height: parent.height
                radius: height / 2
                color: batteryMouse.containsMouse ? theme.colors.notchRaised : "transparent"
                Row {
                    id: batteryLine
                    anchors.centerIn: parent
                    spacing: theme.spacing.sm
                    Glyph { anchors.verticalCenter: parent.verticalCenter; code: UPower.onBattery ? "battery_full" : "battery_charging"; size: 14; color: theme.colors.primaryText }
                    StyledText { anchors.verticalCenter: parent.verticalCenter; text: root.battery ? Math.round(root.battery.percentage * 100) + "%" : ""; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
                    StyledText { anchors.verticalCenter: parent.verticalCenter; text: UPower.onBattery ? "On battery" : "Plugged in"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
                    Glyph { anchors.verticalCenter: parent.verticalCenter; code: "chevron_right"; size: 11; color: theme.colors.secondaryText }
                }
                MouseArea { id: batteryMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.detail = "battery" }
            }
            Row {
                anchors.right: parent.right
                spacing: theme.spacing.sm
                Repeater {
                    model: [["timer", "timer"], ["wallpaper", "wallpaper"], ["crop", "screenshot"], ["settings", "settings"], ["power_settings_new", "power"]]
                    IconButton {
                        required property var modelData
                        implicitWidth: 34; implicitHeight: 34
                        iconSize: 15
                        code: modelData[0]
                        onClicked: root.pageRequested(modelData[1])
                    }
                }
            }
        }
    }

    // Loaded only while open, so scanning stops when it closes.
    Loader {
        id: details
        width: main.width
        active: root.detail !== "" || root.reveal > 0
        enabled: root.detail !== ""
        opacity: Math.max(0, root.reveal * 2 - 1)
        x: 32 * (1 - root.reveal)
        sourceComponent: root.loaded === "wifi" ? wifiList : root.loaded === "bluetooth" ? bluetoothList
            : root.loaded === "battery" ? batteryInfo : null
    }
    // The space left under the list's title.
    readonly property int listHeight: main.implicitHeight - 32 - theme.spacing.md
    Component {
        id: wifiList
        WifiView { listHeight: root.listHeight; onBack: root.detail = ""; onDismissed: root.dismissed() }
    }
    Component {
        id: bluetoothList
        BluetoothView { listHeight: root.listHeight; onBack: root.detail = ""; onDismissed: root.dismissed() }
    }

    Component {
        id: batteryInfo
        BatteryView { onBack: root.detail = "" }
    }

    Rectangle {
        visible: root.aside
        x: main.width + theme.spacing.md
        width: 1
        height: parent.height
        color: theme.colors.border
    }
    // Only built when shown, so there are never two lists.
    Loader {
        active: root.aside
        x: main.width + theme.spacing.md * 2 + 1
        width: parent.width - x
        height: parent.height
        sourceComponent: NotificationList {
            fill: true
            service: root.notifications
            onReplyRequested: n => root.replyRequested(n)
        }
    }
}
