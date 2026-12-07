import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import "../../ui"
import "../../ui/components"

Column {
    id: root
    required property var audio
    required property var brightness
    property date now: new Date()
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var network: wifi ? wifi.networks.values.find(n => n.connected) ?? null : null
    readonly property var connectedDevice: adapter ? adapter.devices.values.find(d => d.connected) ?? null : null
    signal searchRequested()
    signal pageRequested(string page)
    signal dismissed()
    spacing: theme.spacing.md
    Theme { id: theme }

    function run(command) {
        Quickshell.execDetached(command)
        root.dismissed()
    }

    Item {
        width: parent.width
        height: 36
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Text { text: Qt.formatTime(root.now, "h:mm AP"); color: theme.colors.primaryText; font.pixelSize: theme.typography.heading2; font.weight: Font.DemiBold }
            Text { text: Qt.formatDate(root.now, "dddd, MMMM d"); color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
        }
        IconButton {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            code: 0xF0349
            onClicked: root.searchRequested()
        }
    }

    LevelBar {
        width: parent.width
        code: root.audio.muted ? 0xF075F : 0xF057E
        value: root.audio.volume
        onMoved: value => root.audio.setVolume(value)
        onIconClicked: root.audio.toggleMute()
    }
    LevelBar {
        width: parent.width
        visible: root.brightness.available
        code: 0xF00DF
        value: root.brightness.value
        onMoved: value => root.brightness.setBrightness(value)
    }

    Row {
        width: parent.width
        spacing: theme.spacing.sm
        ToggleTile {
            width: (parent.width - parent.spacing) / 2
            active: Networking.wifiEnabled
            code: Networking.wifiEnabled ? 0xF05A9 : 0xF05AA
            title: "Wi-Fi"
            subtitle: !Networking.wifiEnabled ? "Off" : root.network ? root.network.name : "Not connected"
            onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
            onOpened: root.pageRequested("wifi")
        }
        ToggleTile {
            width: (parent.width - parent.spacing) / 2
            active: !!(root.adapter && root.adapter.enabled)
            code: active ? 0xF00AF : 0xF00B2
            title: "Bluetooth"
            subtitle: !active ? "Off" : root.connectedDevice ? root.connectedDevice.name : "Not connected"
            onToggled: if (root.adapter) root.adapter.enabled = !root.adapter.enabled
            onOpened: root.pageRequested("bluetooth")
        }
    }

    Item {
        width: parent.width
        height: 36
        Row {
            anchors.right: parent.right
            spacing: theme.spacing.sm
            IconButton { implicitWidth: 36; implicitHeight: 36; code: 0xF033E; onClicked: root.run(["loginctl", "lock-session"]) }
            IconButton { implicitWidth: 36; implicitHeight: 36; code: 0xF0904; onClicked: root.run(["systemctl", "suspend"]) }
            // Opens Plasma's own prompt, which asks before doing anything.
            IconButton { implicitWidth: 36; implicitHeight: 36; code: 0xF0425; onClicked: root.run(["qdbus6", "org.kde.LogoutPrompt", "/LogoutPrompt", "promptAll"]) }
        }
    }
}
