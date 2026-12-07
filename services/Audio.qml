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

    function setVolume(value) {
        if (!ready) return
        sink.audio.muted = false
        sink.audio.volume = Math.max(0, Math.min(1, value))
    }
    function toggleMute() { if (ready) sink.audio.muted = !sink.audio.muted }
}
