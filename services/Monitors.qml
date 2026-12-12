import QtQuick
import Quickshell
import Quickshell.Io

// Knows which monitor is the main one. KDE marks it with priority 1 in Display
// Settings. Without kscreen-doctor, or while it answers nothing, the first
// monitor in the list is the main one.
Scope {
    id: root
    // Monitor name from KDE, e.g. "eDP-1"; empty until KDE has answered.
    property string primaryName: ""
    required property var prefs

    // Software dimming of each extra monitor, 0 to 0.8, kept in the settings file.
    readonly property var dims: {
        const out = {}
        for (const part of root.prefs.values.dimLevels.split(",")) {
            const [name, level] = part.split(":")
            if (name && Number(level) > 0) out[name] = Number(level)
        }
        return out
    }
    function setDim(name, level) {
        const next = Object.assign({}, root.dims)
        if (level > 0.01) next[name] = level; else delete next[name]
        root.prefs.values.dimLevels = Object.keys(next).map(k => k + ":" + next[k].toFixed(2)).join(",")
    }

    // Sleep takes the screen away for a moment, leaving only a nameless stand-in.
    readonly property var named: Quickshell.screens.filter(s => s.name !== "")
    readonly property var primary: named.find(s => s.name === primaryName) ?? named[0] ?? null

    // Every other monitor, which gets the slim bar.
    readonly property var others: named.filter(s => s !== primary)

    // The I2C bus of each monitor that takes brightness commands over DDC,
    // by monitor name, e.g. { "HDMI-A-1": 2 }. Empty without ddcutil.
    property var buses: ({})

    function refresh() {
        if (!query.running) query.running = true
        if (!ddc.running) ddc.running = true
    }

    // Plugging a monitor in or out, or changing the main one, changes this list.
    onNamedChanged: refresh()
    Component.onCompleted: refresh()

    Process {
        id: query
        command: ["kscreen-doctor", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const outputs = JSON.parse(text).outputs.filter(o => o.enabled)
                    outputs.sort((a, b) => a.priority - b.priority)
                    if (outputs.length > 0) root.primaryName = outputs[0].name
                } catch (e) {}
            }
        }
    }

    Process {
        id: ddc
        command: ["ddcutil", "detect"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = {}
                let bus = -1
                for (const line of text.split("\n")) {
                    const b = line.match(/I2C bus:\s+\/dev\/i2c-(\d+)/)
                    if (b) bus = Number(b[1])
                    const c = line.match(/DRM_connector:\s+card\d+-(\S+)/)
                    if (c && bus >= 0) found[c[1]] = bus
                }
                root.buses = found
            }
        }
    }
}
