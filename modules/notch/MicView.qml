pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import "../../ui"
import "../../ui/components"
import "../../services"

// The microphone: its volume, which one is used, and the apps listening.
// Built like the Sound page.
Column {
    id: root
    property bool backable: true
    signal back()
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool ready: !!(source && source.audio)
    readonly property bool muted: ready && source.audio.muted
    // Every microphone; a speaker's "monitor" (what it plays) is left out.
    readonly property var sources: Pipewire.nodes.values.filter(n => n.audio && !n.isSink && !n.isStream && !/\.monitor$/.test(n.name))
    // Apps recording. Streams of one app share one slider.
    readonly property var allStreams: Pipewire.nodes.values.filter(n => n.isStream)
    readonly property var streams: allStreams.filter(n => n.audio && n.properties["media.class"] === "Stream/Input/Audio"
        // Not what listens to another app's sound, like the music player's bars.
        && !allStreams.some(o => o !== n && o.properties["media.class"] === "Stream/Output/Audio" && String(o.properties["object.serial"] ?? "-") === String(n.properties["target.object"] ?? "")))
    readonly property var apps: {
        const byName = {}
        for (const n of streams) {
            const name = n.properties["application.name"] || n.properties["application.process.binary"] || n.description || n.name
            if (!byName[name]) byName[name] = { name: name, nodes: [] }
            byName[name].nodes.push(n)
        }
        return Object.values(byName)
    }
    spacing: theme.spacing.md
    // Without the tracker a node's volume is never bound.
    PwObjectTracker { objects: root.allStreams.concat(root.source ? [root.source] : []) }
    Theme { id: theme; host: root }

    PageHeader {
        width: parent.width
        title: "Microphone"
        backable: root.backable
        switchable: false
        onBack: root.back()
    }
    LevelBar {
        width: parent.width - theme.spacing.sm * 2
        x: theme.spacing.sm
        code: root.muted ? "mic_off" : "mic"
        value: root.ready ? Math.max(0, Math.min(1, root.source.audio.volume)) : 0
        interactive: root.ready
        onMoved: value => { if (root.ready) { root.source.audio.muted = false; root.source.audio.volume = Math.max(0, Math.min(1, value)) } }
        onIconClicked: if (root.ready) root.source.audio.muted = !root.source.audio.muted
    }
    Column {
        width: parent.width
        spacing: 2
        Repeater {
            model: ScriptModel { values: root.sources }
            DeviceRow {
                id: dev
                required property var modelData
                required property int index
                Rise { target: dev; order: dev.index }
                width: parent.width
                code: /head(set|phone)|bluez/i.test(modelData.name) ? "headphones" : "mic"
                title: modelData.description || modelData.nickname || modelData.name
                connected: modelData === root.source
                subtitle: connected ? (root.muted ? "Muted" : "Listening here") : ""
                onActivated: Pipewire.preferredDefaultAudioSource = modelData
            }
        }
        StyledText {
            visible: root.sources.length === 0
            x: theme.spacing.sm
            text: "No microphone found"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.caption
        }
    }
    Column {
        visible: root.apps.length > 0
        width: parent.width - theme.spacing.sm * 2
        x: theme.spacing.sm
        spacing: theme.spacing.sm
        StyledText {
            text: "Apps listening"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.caption
        }
        Repeater {
            model: ScriptModel { values: root.apps }
            Column {
                id: app
                required property var modelData
                required property int index
                Rise { target: app; order: app.index + 2 }
                readonly property var live: modelData.nodes.filter(n => n.audio)
                readonly property real level: live.length ? Math.max(...live.map(n => n.audio.volume)) : 0
                readonly property bool allMuted: live.length > 0 && live.every(n => n.audio.muted)
                width: parent.width
                spacing: 0
                StyledText {
                    width: parent.width
                    text: app.modelData.name
                    elide: Text.ElideRight
                    color: theme.colors.primaryText
                    font.pixelSize: theme.typography.caption
                }
                LevelBar {
                    width: parent.width
                    code: app.allMuted ? "mic_off" : "mic"
                    value: Math.max(0, Math.min(1, app.level))
                    onMoved: value => { for (const n of app.live) { n.audio.muted = false; n.audio.volume = Math.max(0, Math.min(1, value)) } }
                    onIconClicked: { const mute = !app.allMuted; for (const n of app.live) n.audio.muted = mute }
                }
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
