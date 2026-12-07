import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import "../../ui"
import "../../ui/components"
import "../../services"

Column {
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
    spacing: theme.spacing.sm
    Theme { id: theme }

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

    Item {
        width: parent.width
        height: 26
        IconButton {
            id: powerButton
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 26; implicitHeight: 26
            iconSize: 14
            code: "power_settings_new"
            onClicked: root.pageRequested("power")
        }
        IconButton {
            id: settingsButton
            anchors.right: powerButton.left; anchors.rightMargin: theme.spacing.xs
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 26; implicitHeight: 26
            iconSize: 14
            code: "settings"
            onClicked: root.pageRequested("settings")
        }
        IconButton {
            id: screenshotButton
            anchors.right: settingsButton.left; anchors.rightMargin: theme.spacing.xs
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 26; implicitHeight: 26
            iconSize: 14
            code: "crop"
            onClicked: root.pageRequested("screenshot")
        }
        StyledText { x: theme.spacing.sm; anchors.verticalCenter: parent.verticalCenter; text: Qt.formatTime(root.now, "HH:mm"); color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.Bold }
        Row {
            anchors.right: screenshotButton.left; anchors.rightMargin: theme.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            spacing: theme.spacing.sm
            visible: !!(root.battery && root.battery.isLaptopBattery)
            StyledText { text: UPower.onBattery ? "On battery" : "Plugged in"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            StyledText { text: visible ? Math.round(root.battery.percentage * 100) + "%" : ""; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
        }
    }

    Grid {
        width: parent.width
        columns: 2
        spacing: theme.spacing.sm
        readonly property real cell: (width - spacing) / 2
        ToggleTile {
            width: parent.cell
            active: Networking.wifiEnabled
            code: Networking.wifiEnabled ? "wifi" : "wifi_off"
            title: "Wi-Fi"
            subtitle: !Networking.wifiEnabled ? "Off" : root.network ? root.network.name : "Not connected"
            onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
            onOpened: root.pageRequested("wifi")
        }
        ToggleTile {
            width: parent.cell
            active: root.prefs.values.focus
            code: "do_not_disturb_on"
            title: "Focus"
            subtitle: active ? "Popups silenced" : "Off"
            onToggled: root.prefs.values.focus = !root.prefs.values.focus
            onOpened: root.prefs.values.focus = !root.prefs.values.focus
        }
        ToggleTile {
            width: parent.cell
            active: !!(root.adapter && root.adapter.enabled)
            code: active ? "bluetooth" : "bluetooth_disabled"
            title: "Bluetooth"
            subtitle: !active ? "Off" : root.connectedDevice ? root.connectedDevice.name : "On"
            onToggled: if (root.adapter) root.adapter.enabled = !root.adapter.enabled
            onOpened: root.pageRequested("bluetooth")
        }
        ToggleTile {
            width: parent.cell
            active: root.nightEnabled && !root.nightInhibited
            code: "bedtime"
            title: "Night Light"
            subtitle: !root.nightEnabled ? "Set up" : root.nightInhibited ? "Paused" : "On"
            onToggled: root.toggleNightLight()
            onOpened: root.settings("kcm_nightlight")
        }
    }

    SliderCard {
        width: parent.width
        visible: root.brightness.available
        title: "Display"
        code: "brightness_6"
        value: root.brightness.value
        onMoved: value => root.brightness.setBrightness(value)
        onOpened: root.settings("kcm_kscreen")
    }
    SliderCard {
        width: parent.width
        title: "Sound"
        code: root.audio.muted ? "volume_off" : "volume_up"
        value: root.audio.volume
        onMoved: value => root.audio.setVolume(value)
        onIconClicked: root.audio.toggleMute()
        onOpened: root.settings("kcm_pulseaudio")
    }

    TrayCard {
        id: tray
        width: parent.width
        onUsed: root.dismissed()
    }

    SystemCard {
        visible: !tray.menuOpen && root.prefs.values.monitor && root.prefs.values.monitorControls && !root.prefs.monitorOnBar
        width: parent.width
        stats: root.stats
        onOpened: root.dismissed()
    }

    NotificationList {
        visible: root.prefs.values.notifications && !tray.menuOpen
        width: parent.width
        service: root.notifications
        onReplyRequested: n => root.replyRequested(n)
    }
}
