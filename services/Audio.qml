import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Item {
    id: root
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool ready: !!(sink && sink.ready && sink.audio)
    readonly property real volume: ready ? Math.max(0, Math.min(1, sink.audio.volume)) : 0
    readonly property bool muted: ready ? sink.audio.muted : false
    signal feedback()

    // Without the tracker the node's volume is never bound or updated.
    PwObjectTracker { objects: root.sink ? [root.sink] : [] }

    // Ignore the values that arrive while a sink is first being bound.
    Timer { id: settle; interval: 800; running: true }
    onSinkChanged: settle.restart()
    onReadyChanged: settle.restart()
    onVolumeChanged: if (ready && !settle.running) feedback()
    onMutedChanged: if (ready && !settle.running) feedback()

    // Headphones win when they connect. When they go, the system falls back to the
    // speaker by itself, and the next connect puts them back in charge. Other new
    // nodes (a browser tab, a recorder) leave the user's choice alone.
    function isBluetoothOutput(node) {
        return !!node && node.isSink && !node.isStream && (node.name || "").startsWith("bluez_output.")
    }
    property var knownOutputs: ({})   // names of the headphones already seen
    function preferBluetooth() {
        const outputs = Pipewire.nodes.values.filter(n => isBluetoothOutput(n))
        const fresh = outputs.find(n => !knownOutputs[n.name])
        const seen = {}
        for (const n of outputs) seen[n.name] = true
        knownOutputs = seen
        if (fresh && sink !== fresh) Pipewire.preferredDefaultAudioSink = fresh
    }
    Connections {
        target: Pipewire.nodes
        // The node's name arrives just after it appears, so look a moment later.
        function onObjectInsertedPost() { pick.restart() }
        // Forget headphones that left, so their next connect counts as new.
        function onObjectRemovedPost() { pick.restart() }
    }
    Timer { id: pick; interval: 600; onTriggered: root.preferBluetooth() }
    // Wired headphones are not a second device: they are another port on the same
    // sound card. PipeWire's QML side hides ports, so ask pactl and keep it fresh.
    property var portInfo: ({})   // sink name -> { active, ports: [{ name, description, type, available }] }
    Process {
        id: portQuery
        command: ["pactl", "-f", "json", "list", "sinks"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const info = {}
                    for (const s of JSON.parse(text))
                        info[s.name] = { active: s.active_port || "", ports: (s.ports || []).map(p => ({
                            name: p.name, description: p.description, type: p.type, available: p.availability !== "not available" })) }
                    root.portInfo = info
                } catch (e) {}
            }
        }
    }
    Process {
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "pactl", "subscribe"]
        stdout: SplitParser { onRead: line => { if (/ on (sink|card) #/.test(line)) portTimer.restart() } }
    }
    Timer { id: portTimer; interval: 300; onTriggered: portQuery.running = true }
    // True while the sound goes to headphones, wired or Bluetooth.
    readonly property bool headphones: {
        if (!sink) return false
        if (isBluetoothOutput(sink)) return true
        const info = portInfo[sink.name]
        const port = info ? info.ports.find(p => p.name === info.active) : null
        return !!port && (port.type === "Headphones" || port.type === "Headset")
    }
    readonly property string icon: muted ? "volume_off" : headphones ? "headphones" : "volume_up"
    function setPort(sinkName, port) { Quickshell.execDetached(["pactl", "set-sink-port", sinkName, port]) }
    Component.onCompleted: { pick.start(); portTimer.start() }

    function setVolume(value) {
        if (!ready) return
        sink.audio.muted = false
        sink.audio.volume = Math.max(0, Math.min(1, value))
    }
    function toggleMute() { if (ready) sink.audio.muted = !sink.audio.muted }
}
