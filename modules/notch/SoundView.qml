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
    // (The equalizer is no place of its own: it sits before whichever is chosen.)
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio && n.name !== "eidos_equalizer")
    // One row per place the sound can go. A sound card with a speaker port and a
    // headphone port gets a row for each port, so you can always switch between them.
    readonly property var outputs: {
        const rows = []
        for (const n of sinks) {
            const info = audio.portInfo[n.name]
            const ports = info && info.ports.length > 1 ? info.ports : []
            if (ports.length === 0) rows.push({ node: n, port: null, active: true })
            else for (const p of ports) rows.push({ node: n, port: p, active: p.name === info.active })
        }
        return rows
    }
    // Apps that are playing sound. Streams of one app (several browser tabs) share one slider.
    // Node properties are empty until the node is tracked, so every stream is tracked first and the
    // playing ones are picked once they are bound. (Playback streams report isSink as true.)
    readonly property var allStreams: Pipewire.nodes.values.filter(n => n.isStream)
    readonly property var streams: allStreams.filter(n => n.audio && n.properties["media.class"] === "Stream/Output/Audio")
    readonly property var apps: {
        const byName = {}
        for (const n of streams) {
            const name = n.properties["application.name"] || n.properties["application.process.binary"] || n.description || n.name
            if (!byName[name]) byName[name] = { name: name, nodes: [] }
            byName[name].nodes.push(n)
        }
        return Object.values(byName)
    }
    property bool backable: false   // on in quick settings, to return to the tiles
    signal back()
    signal pageRequested(string page)
    spacing: theme.spacing.md
    // Without the tracker a stream's volume is never bound.
    PwObjectTracker { objects: root.allStreams }
    Theme { id: theme; host: root }

    PageHeader {
        width: parent.width
        title: "Sound"
        backable: root.backable
        switchable: false
        onBack: root.back()
    }
    LevelBar {
        width: parent.width - theme.spacing.sm * 2
        x: theme.spacing.sm
        code: root.audio.icon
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
                id: dev
                required property var modelData
                required property int index
                Rise { target: dev; order: dev.index }
                width: parent.width
                code: (modelData.port ? modelData.port.type === "Headphones" || modelData.port.type === "Headset"
                    : /head(set|phone)|bluez/i.test(modelData.node.name)) ? "headphones" : "speaker"
                title: modelData.port ? modelData.port.description : modelData.node.description || modelData.node.name
                connected: modelData.node === root.audio.sink && modelData.active
                subtitle: connected ? "Playing here" : modelData.port ? modelData.node.description : ""
                onActivated: {
                    Pipewire.preferredDefaultAudioSink = modelData.node
                    if (modelData.port) root.audio.setPort(modelData.node.name, modelData.port.name)
                }
            }
        }
    }
    Column {
        visible: root.apps.length > 0
        width: parent.width - theme.spacing.sm * 2
        x: theme.spacing.sm
        spacing: theme.spacing.sm
        StyledText {
            text: "Apps"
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
                    code: app.allMuted ? "volume_off" : "volume_up"
                    value: app.level
                    onMoved: value => { for (const n of app.live) { n.audio.muted = false; n.audio.volume = Math.max(0, Math.min(1, value)) } }
                    onIconClicked: { const mute = !app.allMuted; for (const n of app.live) n.audio.muted = mute }
                }
            }
        }
    }
    Row {
        x: theme.spacing.sm
        spacing: theme.spacing.lg
        TextLink { text: "Equalizer"; onClicked: root.pageRequested("equalizer") }
        TextLink { text: "Sound settings"; onClicked: { Launch.run(["kcmshell6", "kcm_pulseaudio"]); root.back() } }
    }
}
