import QtQuick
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

    // Headphones win as soon as they connect. When they go, the system falls back
    // to the speaker by itself, and the next connect puts them back in charge.
    function isBluetoothOutput(node) {
        return !!node && node.isSink && !node.isStream && (node.name || "").startsWith("bluez_output.")
    }
    function preferBluetooth() {
        if (isBluetoothOutput(sink)) return
        const found = Pipewire.nodes.values.find(n => isBluetoothOutput(n))
        if (found) Pipewire.preferredDefaultAudioSink = found
    }
    Connections {
        target: Pipewire.nodes
        // The node's name arrives just after it appears, so look a moment later.
        function onObjectInsertedPost() { pick.restart() }
    }
    Timer { id: pick; interval: 600; onTriggered: root.preferBluetooth() }
    Component.onCompleted: pick.start()

    function setVolume(value) {
        if (!ready) return
        sink.audio.muted = false
        sink.audio.volume = Math.max(0, Math.min(1, value))
    }
    function toggleMute() { if (ready) sink.audio.muted = !sink.audio.muted }
}
