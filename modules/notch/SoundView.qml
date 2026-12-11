pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../../ui"
import "../../ui/components"
import "../../services"

// Volume, and where the sound plays. Opened by the speaker on the bar.
Column {
    id: root
    required property var audio
    readonly property var outputs: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    signal back()
    spacing: theme.spacing.md
    Theme { id: theme }

    PageHeader {
        width: parent.width
        title: "Sound"
        backable: false
        switchable: false
    }
    LevelBar {
        width: parent.width - theme.spacing.sm * 2
        x: theme.spacing.sm
        code: root.audio.muted ? "volume_off" : "volume_up"
        value: root.audio.volume
        onMoved: value => root.audio.setVolume(value)
        onIconClicked: root.audio.toggleMute()
    }
    Column {
        width: parent.width
        spacing: 2
        Repeater {
            model: ScriptModel { values: root.outputs }
            DeviceRow {
                required property var modelData
                width: parent.width
                code: /head(set|phone)|bluez/i.test(modelData.name) ? "headphones" : "speaker"
                title: modelData.description || modelData.name
                connected: modelData === root.audio.sink
                subtitle: connected ? "Playing here" : ""
                onActivated: Pipewire.preferredDefaultAudioSink = modelData
            }
        }
    }
    StyledText {
        x: theme.spacing.sm
        text: "Sound settings"
        color: more.containsMouse ? theme.colors.primaryText : theme.colors.secondaryText
        font.pixelSize: theme.typography.caption
        MouseArea { id: more; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Launch.run(["kcmshell6", "kcm_pulseaudio"]); root.back() } }
    }
}
