import QtQuick
import Quickshell
import Quickshell.Networking
import "../../ui"
import "../../ui/components"
import "../../services"

Column {
    id: root
    readonly property var device: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    // Network of the latest connection attempt, and the one awaiting a password.
    property var target: null
    property var passwordFor: null
    property string error: ""
    readonly property bool typing: passwordFor !== null
    property int listHeight: 280
    property bool backable: true   // off when opened on its own from the bar
    signal back()
    spacing: theme.spacing.md
    Theme { id: theme }

    // Scan only while this page is open.
    Binding { target: root.device; property: "scannerEnabled"; value: Networking.wifiEnabled; when: root.device !== null }
    Component.onDestruction: if (device) device.scannerEnabled = false

    function bucket(network) { return Math.round(network.signalStrength * 4) }
    function sorted() {
        if (!device || !Networking.wifiEnabled) return []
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
    function askPassword(network) {
        passwordFor = network
        password.text = ""
        Qt.callLater(password.forceActiveFocus)
    }
    function submit() {
        if (!passwordFor || password.text.length < 8) { error = "Password needs at least 8 characters"; return }
        error = ""
        target = passwordFor
        passwordFor.connectWithPsk(password.text)
        password.text = ""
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
        checked: Networking.wifiEnabled
        onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
        onBack: root.back()
    }

    Rectangle {
        width: parent.width
        height: 40
        radius: theme.radius.sm
        color: theme.colors.notchRaised
        visible: root.typing
        TextInput {
            font.family: Fonts.text
            font.letterSpacing: -0.3
            id: password
            anchors.left: parent.left; anchors.leftMargin: theme.spacing.md
            anchors.right: join.left; anchors.rightMargin: theme.spacing.sm
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            echoMode: TextInput.Password
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.body
            clip: true
            onAccepted: root.submit()
            StyledText {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: password.text.length === 0
                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: root.passwordFor ? "Password for " + root.passwordFor.name : ""
                color: theme.colors.secondaryText
                font: password.font
            }
        }
        IconButton { id: join; anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter; code: "chevron_right"; onClicked: root.submit() }
    }
    StyledText { width: parent.width; visible: text.length > 0; text: root.error; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }

    ListView {
        id: list
        width: parent.width
        height: root.listHeight
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: root.sorted() }
        delegate: DeviceRow {
            required property var modelData
            width: list.width
            code: ["signal_wifi_0_bar", "network_wifi_1_bar", "network_wifi_2_bar", "network_wifi_3_bar", "signal_wifi_4_bar"][root.bucket(modelData)]
            title: modelData.name
            connected: modelData.connected
            forgettable: modelData.known
            subtitle: modelData.state === ConnectionState.Connecting ? "Connecting…"
                : modelData.state === ConnectionState.Disconnecting ? "Disconnecting…"
                : modelData.connected ? "Connected · click to disconnect"
                : modelData.known ? "Saved"
                : root.isOpen(modelData) ? "Open" : "Secured"
            onActivated: root.choose(modelData)
            onForgetRequested: modelData.forget()
        }
        StyledText {
            anchors.centerIn: parent
            visible: list.count === 0
            text: !root.device ? "No Wi-Fi adapter" : Networking.wifiEnabled ? "Searching…" : "Wi-Fi is off"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.body
        }
    }
}
