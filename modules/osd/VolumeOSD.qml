import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import "../../ui"
import "../../ui/components"

PanelWindow {
    id: root
    property bool showing: false
    property real displayedVolume: 0
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real volume: sink && sink.audio ? Math.max(0, Math.min(1, sink.audio.volume)) : 0
    readonly property bool muted: sink && sink.audio ? sink.audio.muted : false
    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    // Keep the layer surface alive so it can react immediately to volume events.
    // Only the floating content is shown/hidden.
    visible: true
    color: "transparent"
    implicitWidth: 360
    implicitHeight: 52
    exclusionMode: ExclusionMode.Ignore
    aboveWindows: true
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    anchors.top: true
    anchors.left: true
    margins.top: theme.spacing.xxl + 52
    margins.left: screen ? Math.max(0, (screen.width - width) / 2) : 0

    Theme { id: theme }
    Timer { id: hideTimer; interval: 900; repeat: false; onTriggered: root.showing = false }

    Connections {
        target: root.sink && root.sink.audio ? root.sink.audio : null
        function onVolumesChanged() { root.showForVolumeChange() }
        function onMutedChanged() { root.showForVolumeChange() }
    }

    Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() {
            if (root.sink && root.sink.audio)
                root.showForVolumeChange()
        }
    }

    // Some desktop mixers change the PulseAudio compatibility layer without
    // emitting the node signal exposed by Quickshell. pw-cli subscribe keeps
    // the OSD responsive to those changes without polling the volume.
    Process {
        id: audioEvents
        command: ["pw-cli", "subscribe"]
        running: true
        stdout: StdioCollector {
            waitForEnd: false
            onDataChanged: root.showForVolumeChange()
        }
    }

    function showForVolumeChange() {
        displayedVolume = volume
        showing = true
        hideTimer.restart()
    }

    FloatingSurface {
        id: surface
        anchors.fill: parent
        visible: root.showing
        opacity: root.showing ? 1 : 0
        scale: root.showing ? 1 : 0.94
        Behavior on opacity { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
        cornerRadius: theme.radius.pill
        elevationColor: theme.elevation.e2

        Row {
            anchors.fill: parent
            anchors.leftMargin: theme.spacing.lg
            anchors.rightMargin: theme.spacing.lg
            spacing: theme.spacing.md

            Text {
                width: 20
                anchors.verticalCenter: parent.verticalCenter
                text: root.muted || root.volume === 0 ? "🔇" : root.volume < 0.4 ? "🔉" : "🔊"
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.bodyLarge
            }

            Rectangle {
                id: track
                width: parent.width - 20 - theme.spacing.md - percentage.width - theme.spacing.md
                height: 6
                anchors.verticalCenter: parent.verticalCenter
                radius: height / 2
                color: theme.colors.background
                clip: true
                Rectangle {
                    width: track.width * root.displayedVolume
                    height: parent.height
                    radius: parent.radius
                    color: theme.colors.accent
                    Behavior on width { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
                }
            }

            Text {
                id: percentage
                width: 42
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(root.displayedVolume * 100) + "%"
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.status
                font.weight: Font.Medium
                horizontalAlignment: Text.AlignRight
            }
        }
    }
}
