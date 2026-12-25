pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import "../../ui"
import "../../ui/components"
import "../../services"

Column {
    id: root
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool powered: !!(adapter && adapter.enabled)
    property int listHeight: 280
    property bool backable: true   // off when opened on its own from the bar
    signal back()
    signal dismissed()   // the page is done and the panel can close
    readonly property var entries: sorted()
    // The device being paired and what it is asking: "wait", "confirm", "show",
    // "pin", "passkey" or "failed".
    property var pairing: null
    property string step: ""
    property string code: ""
    property string entered: ""
    readonly property bool typing: step === "pin" || step === "passkey"
    readonly property bool holding: step !== "" && step !== "failed"   // do not close by itself
    spacing: theme.spacing.md
    Theme { id: theme; host: root }

    // Discover only while this page is open, and stop only a scan this page started,
    // never one another program (KDE's Bluetooth settings) is running.
    property bool scanning: false
    function discover() {
        if (!powered) { scanning = false; return }
        if (scanning || adapter.discovering) return
        scanning = true
        adapter.discovering = true
    }
    onPoweredChanged: discover()
    Component.onCompleted: discover()
    Component.onDestruction: if (scanning && powered && adapter.discovering) adapter.discovering = false

    function sorted() {
        if (!powered) return []
        // Unnamed devices report their address as the name; hide those.
        return adapter.devices.values.filter(d => d.paired || d.deviceName).sort((a, b) =>
            b.connected - a.connected || b.paired - a.paired || a.name.localeCompare(b.name))
    }
    function pairWith(device) {
        if (agent.running) return
        pairing = device
        step = "wait"
        code = entered = ""
        agent.command = ["python3", Quickshell.shellPath("scripts/bt-pair.py"), device.dbusPath]
        agent.running = true
    }
    function endPairing() {
        step = ""
        pairing = null
        agent.running = false
    }
    function answer(text) {
        agent.write(text + "\n")
        step = "wait"
    }
    function hear(message) {
        if (message.type === "done") {
            const device = pairing
            endPairing()
            device.trusted = true
            device.connect()
            return
        }
        code = message.code ?? ""
        step = message.type
    }
    Process {
        id: agent
        stdinEnabled: true
        stdout: SplitParser { onRead: line => root.hear(JSON.parse(line)) }
        // It stopped without saying how it went.
        onExited: if (root.step !== "" && root.step !== "failed") root.step = "failed"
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
        settable: true
        onSettingsRequested: { Launch.run(["kcmshell6", "kcm_bluetooth"]); root.dismissed() }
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
        model: ScriptModel { values: root.entries }
        delegate: Column {
            id: entry
            required property var modelData
            required property int index
            Rise { target: entry; order: entry.index }
            readonly property bool asking: root.pairing === modelData
            function group(device) { return device && device.paired ? "Your devices" : "New devices" }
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
                code: root.glyph(entry.modelData.icon)
                title: entry.modelData.name
                connected: entry.modelData.connected
                forgettable: entry.modelData.paired
                subtitle: entry.asking && root.step !== "failed" ? "Pairing…"
                    : entry.modelData.state === BluetoothDeviceState.Connecting ? "Connecting…"
                    : entry.modelData.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                    : entry.modelData.connected ? "Connected" + (entry.modelData.batteryAvailable ? " · " + Math.round(entry.modelData.battery * 100) + "%" : "") + " · click to disconnect"
                    : entry.modelData.paired ? "Paired · click to connect" : "Click to pair"
                onActivated: {
                    if (entry.modelData.connected) entry.modelData.disconnect()
                    else if (entry.modelData.paired) entry.modelData.connect()
                    else root.pairWith(entry.modelData)
                }
                onForgetRequested: entry.modelData.forget()
            }
            Loader {
                width: parent.width
                active: entry.asking
                visible: active
                sourceComponent: PromptCard {
                    message: ({ wait: "Pairing… Check the other device if it asks.",
                        confirm: "Does the other device show this code?",
                        show: "Type this code on the device, then press Enter on it.",
                        pin: "Enter the PIN for this device. Often 0000 or 1234.",
                        passkey: "Enter the number shown on the other device.",
                        failed: "Couldn't pair. Make sure the device is in pairing mode and try again." })[root.step] ?? ""
                    code: root.step === "confirm" || root.step === "show" ? root.code : ""
                    input: root.typing
                    placeholder: root.step === "pin" ? "PIN" : "Number"
                    accept: root.step === "confirm" ? "Yes, pair" : root.typing ? "Pair" : root.step === "failed" ? "Try again" : ""
                    cancel: root.step === "confirm" ? "No" : root.step === "failed" ? "Close" : "Cancel"
                    text: root.entered
                    onTextChanged: root.entered = text
                    // The box is built before the question arrives.
                    onInputChanged: if (input) Qt.callLater(focusInput)
                    onAccepted: {
                        if (root.step === "confirm") root.answer("yes")
                        else if (root.typing) root.answer(root.entered)
                        else if (root.step === "failed") { const device = entry.modelData; root.endPairing(); root.pairWith(device) }
                    }
                    onCancelled: root.endPairing()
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
