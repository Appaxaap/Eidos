pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Networking
import "../../ui"
import "../../ui/components"
import "../../services"

Column {
    id: root
    readonly property var devices: Networking.devices.values
    readonly property var device: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var cables: devices.filter(d => d.type === DeviceType.Wired && (d.connected || d.state === ConnectionState.Connecting))
    // Network of the latest connection attempt, and the one awaiting a password.
    property var target: null
    property var passwordFor: null
    property string error: ""
    property string entered: ""   // kept here, so scrolling does not lose it
    readonly property bool typing: passwordFor !== null
    readonly property var entries: sorted()
    onEntriesChanged: if (passwordFor && !entries.includes(passwordFor)) passwordFor = null
    readonly property var plasmaHotspot: Hotspot.handler
    readonly property bool sharing: device !== null && device.mode === WifiDeviceMode.AccessPoint
    property int listHeight: 280
    property bool backable: true   // off when opened on its own from the bar
    signal back()
    signal dismissed()   // the page is done and the panel can close
    spacing: theme.spacing.md
    Theme { id: theme; host: root }

    // Scan only while this page is open.
    Binding { target: root.device; property: "scannerEnabled"; value: Networking.wifiEnabled; when: root.device !== null }
    Component.onDestruction: if (device) device.scannerEnabled = false

    function bucket(network) { return Math.round(network.signalStrength * 4) }
    function sorted() {
        if (!device || !Networking.wifiEnabled || sharing) return []
        return device.networks.values.filter(n => n.name).sort((a, b) =>
            b.connected - a.connected || b.known - a.known
            || bucket(b) - bucket(a) || a.name.localeCompare(b.name))
    }
    function isOpen(network) { return network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe }
    function usesPassword(network) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security)
    }
    function choose(network) {
        error = ""
        passwordFor = null
        if (network.connected) { network.disconnect(); return }
        target = network
        if (network.known || isOpen(network)) network.connect()
        else if (usesPassword(network)) askPassword(network)
        else {
            // Enterprise and other logins need Plasma's full editor.
            Launch.run(["kcmshell6", "kcm_networkmanagement"])
            root.back()
        }
    }
    function toggleHotspot() {
        error = ""
        passwordFor = null
        if (plasmaHotspot.hotspotActive) plasmaHotspot.stopHotspot()
        else if (sharing) device.disconnect()   // started by something other than Eidos
        else if (!Networking.wifiEnabled) error = "Turn on Wi-Fi to start a hotspot."
        else if (!plasmaHotspot.hotspotSupported) error = "Wi-Fi is in use. Disconnect from the network to start a hotspot."
        else plasmaHotspot.createHotspot()
    }
    function openSettings() {
        Launch.run(["kcmshell6", "kcm_networkmanagement"])
        root.dismissed()
    }
    function askPassword(network) {
        entered = ""
        passwordFor = network
    }
    function submit() {
        if (!passwordFor) return
        if (entered.length < 8) { error = "A Wi-Fi password has at least 8 characters."; return }
        error = ""
        target = passwordFor
        passwordFor.connectWithPsk(entered)
        entered = ""
        passwordFor = null
    }

    Connections {
        target: root.target
        function onConnectionFailed(reason) {
            if (root.usesPassword(root.target)) {
                root.askPassword(root.target)
                root.error = "Couldn't connect. Check the password."
            } else {
                root.error = "Couldn't connect to " + root.target.name
            }
        }
    }

    PageHeader {
        backable: root.backable
        width: parent.width
        title: "Wi-Fi"
        settable: true
        onSettingsRequested: root.openSettings()
        extraCode: root.device && root.plasmaHotspot ? "wifi_tethering" : ""
        extraActive: root.sharing
        onExtraClicked: root.toggleHotspot()
        checked: Networking.wifiEnabled
        onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
        onBack: root.back()
    }

    Repeater {
        model: root.cables
        DeviceRow {
            required property var modelData
            width: root.width
            code: "lan"
            title: "Ethernet"
            connected: modelData.connected
            subtitle: (modelData.connected ? "Connected · " : "Connecting… · ") + modelData.name
            onActivated: root.openSettings()
        }
    }

    Column {
        id: hotspot
        width: parent.width
        visible: root.sharing
        spacing: 4
        StyledText {
            leftPadding: theme.spacing.md
            text: "Your hotspot"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.label
            font.weight: Font.Bold
        }
        DeviceRow {
            width: parent.width
            code: "wifi_tethering"
            title: root.plasmaHotspot?.ssid || "Hotspot"
            connected: true
            subtitle: "On"
            onActivated: root.openSettings()
        }
    }

    // Problems that are not about the password being typed.
    StyledText { width: parent.width; visible: !root.typing && text.length > 0; text: root.error; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }

    ListView {
        id: list
        width: parent.width
        height: root.listHeight - (root.sharing ? hotspot.height + root.spacing : 0)
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: root.entries }
        delegate: Column {
            id: entry
            required property var modelData
            required property int index
            Rise { target: entry; order: entry.index }
            readonly property bool asking: root.passwordFor === modelData
            function group(network) { return network && (network.known || network.connected) ? "Your networks" : "Other networks" }
            width: list.width
            spacing: 4
            // Keep the whole question in view, also once it has taken its height.
            function reveal() { if (asking) Qt.callLater(() => list.positionViewAtIndex(index, ListView.Contain)) }
            onAskingChanged: reveal()
            onHeightChanged: reveal()

            StyledText {
                visible: entry.index === 0 || entry.group(root.entries[entry.index - 1]) !== text
                leftPadding: theme.spacing.md
                topPadding: entry.index === 0 ? 0 : theme.spacing.sm
                text: entry.group(entry.modelData)
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.label
                font.weight: Font.Bold
            }
            DeviceRow {
                width: parent.width
                code: ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"][root.bucket(entry.modelData)]
                title: entry.modelData.name
                connected: entry.modelData.connected
                forgettable: entry.modelData.known
                subtitle: entry.modelData.state === ConnectionState.Connecting ? "Connecting…"
                    : entry.modelData.state === ConnectionState.Disconnecting ? "Disconnecting…"
                    : entry.modelData.connected ? "Connected · click to disconnect"
                    : entry.modelData.known ? "Saved"
                    : root.isOpen(entry.modelData) ? "Open · click to connect" : "Needs a password"
                onActivated: root.choose(entry.modelData)
                onForgetRequested: entry.modelData.forget()
            }
            Loader {
                width: parent.width
                active: entry.asking
                visible: active
                sourceComponent: PromptCard {
                    message: root.error || "Enter the password for this network."
                    input: true
                    secret: true
                    placeholder: "Password"
                    accept: "Connect"
                    text: root.entered
                    onTextChanged: root.entered = text
                    onAccepted: root.submit()
                    onCancelled: { root.passwordFor = null; root.error = "" }
                }
            }
        }
        StyledText {
            anchors.centerIn: parent
            visible: list.count === 0 && !root.sharing
            text: !root.device ? "No Wi-Fi adapter" : Networking.wifiEnabled ? "Searching…" : "Wi-Fi is off"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.body
        }
    }
}
