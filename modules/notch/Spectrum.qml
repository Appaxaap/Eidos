pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../../ui"

// The music player's spectrum analyzer: columns of squares, low notes on the
// left, each with a square on top that hangs for a moment and drops. It hears
// only the player's own sound, and nothing runs while it is out of sight.
Item {
    id: root
    property bool playing: false
    property bool shown: true               // the panel is open
    property int columns: 20
    property int rows: 8
    readonly property int cell: 5
    readonly property int gap: 2
    property bool usable: true              // cava is there
    property var heard: []                  // 0 to 1, as it comes in
    property var levels: []                 // as drawn: up at once, down evenly
    property var peaks: []
    property var hang: []
    implicitWidth: columns * (cell + gap) - gap
    implicitHeight: rows * (cell + gap) - gap
    Theme { id: theme; host: root }

    readonly property var stream: Pipewire.nodes.values.find(n => n.isStream && n.name === "Eidos player") ?? null
    PwObjectTracker { objects: root.stream ? [root.stream] : [] }
    readonly property string serial: stream && stream.ready ? String(stream.properties["object.serial"] ?? "") : ""
    readonly property bool wanted: playing && shown && usable && serial !== ""
    onWantedChanged: again.restart()
    onSerialChanged: again.restart()
    // A moment to settle: between two songs the stream can come and go.
    Timer {
        id: again
        interval: 60
        onTriggered: {
            if (listener.running) { listener.running = false; if (root.wanted) restart(); return }
            if (!root.wanted) return
            listener.command = [Quickshell.shellPath("scripts/spectrum.sh"), root.serial, String(root.columns)]
            listener.running = true
        }
    }
    Process {
        id: listener
        onExited: code => { root.heard = []; if (code === 3) root.usable = false }
        stdout: SplitParser { onRead: line => root.heard = line.split(";", root.columns).map(v => Math.min(1, Number(v) / 100 || 0)) }
    }

    Timer {
        interval: 33
        repeat: true
        running: root.shown && (root.wanted || root.peaks.some(p => p > 0))
        onTriggered: {
            const l = [], p = [], h = []
            for (let i = 0; i < root.columns; i++) {
                l.push(Math.max(root.heard[i] || 0, (root.levels[i] || 0) - 0.09))
                const was = root.peaks[i] || 0
                if (l[i] >= was) { p.push(l[i]); h.push(12) }
                else if ((root.hang[i] || 0) > 0) { p.push(was); h.push(root.hang[i] - 1) }
                else { p.push(Math.max(l[i], was - 0.045)); h.push(0) }
            }
            root.levels = l; root.peaks = p; root.hang = h
        }
    }

    Repeater {
        model: root.columns
        Item {
            id: column
            required property int index
            readonly property int lit: Math.round((root.levels[index] || 0) * root.rows)
            readonly property int crest: Math.round((root.peaks[index] || 0) * root.rows)
            x: index * (root.cell + root.gap)
            Repeater {
                model: root.rows
                Rectangle {
                    required property int index
                    readonly property int step: root.rows - index       // 1 at the bottom
                    y: index * (root.cell + root.gap)
                    width: root.cell; height: root.cell; radius: 1
                    readonly property bool peak: column.crest > 0 && step === column.crest && step > column.lit
                    color: peak ? theme.colors.primaryText : step <= column.lit ? theme.colors.accent : theme.colors.outlineVariant
                    opacity: peak || step <= column.lit ? 1 : 0.25
                }
            }
        }
    }
}
