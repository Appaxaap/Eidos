import QtQuick
import Quickshell
import Quickshell.Bluetooth
import "../../ui"
import "../../ui/components"

Column {
    id: root
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: !!(adapter && adapter.enabled)
    property int listHeight: 280
    property bool backable: true   // off when opened on its own from the bar
    signal back()
    spacing: theme.spacing.md
    Theme { id: theme }

    // Discover only while this page is open.
    function discover() { if (powered && !adapter.discovering) adapter.discovering = true }
    onPoweredChanged: discover()
    Component.onCompleted: discover()
    Component.onDestruction: if (powered && adapter.discovering) adapter.discovering = false

    function sorted() {
        if (!powered) return []
        // Unnamed devices report their address as the name; hide those.
        return adapter.devices.values.filter(d => d.paired || d.deviceName).sort((a, b) =>
            b.connected - a.connected || b.paired - a.paired || a.name.localeCompare(b.name))
    }
    function glyph(icon) {
        const name = String(icon || "")
        if (name.includes("headset") || name.includes("headphone")) return "headphones"
        if (name.includes("audio")) return "speaker"
        if (name.includes("mouse")) return "mouse"
        if (name.includes("keyboard")) return "keyboard"
        if (name.includes("phone")) return "smartphone"
        if (name.includes("gaming")) return "sports_esports"
        return "bluetooth"
    }

    PageHeader {
        backable: root.backable
        width: parent.width
        title: "Bluetooth"
        checked: root.powered
        onToggled: if (root.adapter) root.adapter.enabled = !root.adapter.enabled
        onBack: root.back()
    }

    ListView {
        id: list
        width: parent.width
        height: root.listHeight
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: root.sorted() }
        delegate: DeviceRow {
            id: row
            required property var modelData
            property bool connectAfterPairing: false
            width: list.width
            code: root.glyph(modelData.icon)
            title: modelData.name
            connected: modelData.connected
            forgettable: modelData.paired
            subtitle: modelData.pairing ? "Pairing…"
                : modelData.state === BluetoothDeviceState.Connecting ? "Connecting…"
                : modelData.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                : modelData.connected ? "Connected" + (modelData.batteryAvailable ? " · " + Math.round(modelData.battery * 100) + "%" : "") + " · click to disconnect"
                : modelData.paired ? "Paired" : "Click to pair"
            onActivated: {
                if (modelData.pairing) modelData.cancelPair()
                else if (modelData.connected) modelData.disconnect()
                else if (modelData.paired) modelData.connect()
                else { connectAfterPairing = true; modelData.pair() }
            }
            onForgetRequested: modelData.forget()
            Connections {
                target: row.modelData
                function onPairedChanged() {
                    if (!row.connectAfterPairing || !row.modelData.paired) return
                    row.connectAfterPairing = false
                    row.modelData.trusted = true
                    row.modelData.connect()
                }
            }
        }
        StyledText {
            anchors.centerIn: parent
            visible: list.count === 0
            text: !root.adapter ? "No Bluetooth adapter" : root.powered ? "Searching…" : "Bluetooth is off"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.body
        }
    }
}
