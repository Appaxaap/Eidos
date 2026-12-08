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
    implicitHeight: main.implicitHeight
    Theme { id: theme }
    readonly property bool usageShown: prefs.values.monitor && prefs.values.monitorControls && !prefs.monitorOnBar

    function settings(module) {
        Launch.run(["kcmshell6", module])
        root.dismissed()
    }
    function refresh() { nightState.running = true }
    onEnabledChanged: if (!enabled) tray.close()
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

    // A row inside the network block. The round button switches, the rest opens.
    component Link: Item {
        id: link
        property string code
        property string title
        property string subtitle
        property bool active: false
        signal toggled()
        signal opened()
        height: 42
        Rectangle { anchors.fill: parent; radius: height / 2; color: linkMouse.containsMouse ? theme.colors.notchHover : "transparent" }
        MouseArea { id: linkMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: link.opened() }
        IconButton {
            id: knob
            x: 1
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 40; implicitHeight: 40
            iconSize: 18
            idle: theme.colors.notchHover; over: "#33333B"
            code: link.code
            active: link.active
            onClicked: link.toggled()
        }
        Column {
            anchors.left: knob.right; anchors.leftMargin: theme.spacing.sm
            anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            StyledText { width: parent.width; elide: Text.ElideRight; text: link.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
            StyledText { width: parent.width; elide: Text.ElideRight; text: link.subtitle; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
        }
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

        // Switches on the left, brightness and volume upright beside them.
        Row {
            id: top
            width: parent.width
            spacing: theme.spacing.sm

            Column {
                id: switches
                width: top.width - sound.width - top.spacing - (display.visible ? display.width + top.spacing : 0)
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
                            onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                            onOpened: root.pageRequested("wifi")
                        }
                        Link {
                            width: parent.width
                            active: !!(root.adapter && root.adapter.enabled)
                            code: active ? "bluetooth" : "bluetooth_disabled"
                            title: "Bluetooth"
                            subtitle: !active ? "Off" : root.connectedDevice ? root.connectedDevice.name : "On"
                            onToggled: if (root.adapter) root.adapter.enabled = !root.adapter.enabled
                            onOpened: root.pageRequested("bluetooth")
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
                    StyledText { text: Qt.formatTime(root.now, "HH:mm"); color: theme.colors.primaryText; font.pixelSize: 36; font.weight: Font.Black }
                    StyledText { text: Qt.formatDate(root.now, "ddd, d MMMM"); color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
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
            Row {
                x: theme.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                spacing: theme.spacing.sm
                visible: !!(root.battery && root.battery.isLaptopBattery)
                Glyph { anchors.verticalCenter: parent.verticalCenter; code: UPower.onBattery ? "battery_full" : "battery_charging"; size: 14; color: theme.colors.primaryText }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: root.battery ? Math.round(root.battery.percentage * 100) + "%" : ""; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: UPower.onBattery ? "On battery" : "Plugged in"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            }
            Row {
                anchors.right: parent.right
                spacing: theme.spacing.sm
                Repeater {
                    model: [["crop", "screenshot"], ["settings", "settings"], ["power_settings_new", "power"]]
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
