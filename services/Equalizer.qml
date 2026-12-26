import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// The equalizer: ten bands on everything you hear, through scripts/equalizer.sh.
Scope {
    id: root
    required property var prefs
    readonly property var bands: [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    readonly property real most: 12          // dB, up and down
    readonly property bool on: prefs.values.equalizer
    readonly property var node: Pipewire.nodes.values.find(n => n.name === "eidos_equalizer") ?? null
    readonly property bool running: node !== null
    property string problem: ""

    readonly property var builtIn: [
        { name: "Flat", gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] },
        { name: "Bass boost", gains: [6, 5, 4, 2, 0, 0, 0, 0, 0, 0] },
        { name: "Deep bass", gains: [8, 6, 2, 0, -1, -1, 0, 0, 0, 0] },
        { name: "Treble boost", gains: [0, 0, 0, 0, 0, 1, 2, 4, 5, 6] },
        { name: "Vocal", gains: [-3, -2, -1, 1, 3, 4, 4, 2, 0, -1] },
        { name: "Podcast", gains: [-4, -3, -2, 0, 2, 4, 3, 1, -1, -2] },
        { name: "Electronic", gains: [5, 4, 2, 0, -1, 0, 2, 3, 3, 2] },
        { name: "Rock", gains: [4, 3, 2, 0, -1, -1, 1, 3, 4, 4] },
        { name: "Classical", gains: [3, 2, 1, 0, 0, 0, -1, 0, 2, 3] },
        { name: "Gaming", gains: [3, 2, 0, -1, 0, 2, 4, 4, 2, 1] },
        { name: "Night", gains: [-6, -4, -2, 0, 2, 3, 2, 0, -2, -4] }
    ]
    // What is set. Held here and saved as one setting a moment after the last
    // change: settings written together can lose one.
    property var gains: tidy([])
    property string picked: "Flat"
    property var own: []                 // the user's own presets: [{ name, gains }]
    readonly property string stored: prefs.values.equalizerSet
    onStoredChanged: load()
    function load() {
        if (keeper.running || stored === "") return      // a newer one is about to be saved
        let kept = null
        try { kept = JSON.parse(stored) } catch (e) { return }
        if (!kept) return
        gains = tidy(Array.isArray(kept.gains) ? kept.gains : [])
        picked = String(kept.preset || "")
        own = (Array.isArray(kept.own) ? kept.own : []).filter(p => p && p.name && Array.isArray(p.gains)).map(p => ({ name: String(p.name), gains: tidy(p.gains) }))
    }
    Timer { id: keeper; interval: 300; onTriggered: root.prefs.values.equalizerSet = JSON.stringify({ gains: root.gains, preset: root.picked, own: root.own }) }

    readonly property var presets: builtIn.concat(own)
    // The preset these gains are, or "" for ones set by hand.
    readonly property string preset: {
        const same = p => p.gains.every((g, i) => Math.abs(g - gains[i]) < 0.05)
        const last = presets.find(p => p.name === picked)
        return last && same(last) ? last.name : presets.find(same)?.name ?? ""
    }

    function tidy(list) {
        return bands.map((b, i) => { const g = Number(list[i]); return isFinite(g) ? Math.round(Math.max(-most, Math.min(most, g)) * 10) / 10 : 0 })
    }
    function setGains(list) { gains = tidy(list); keeper.restart() }
    function setBand(index, gain) { const next = gains.slice(); next[index] = gain; setGains(next) }
    function choose(name) {
        const p = presets.find(x => x.name === name)
        if (!p) return
        picked = name
        setGains(p.gains)
    }
    // Keeps the sliders as they are under a name; one of the user's own with
    // that name is replaced. False when the name can't be used.
    // list: the music player's own sliders, to be kept instead of these.
    function keep(name, list = null) {
        const clean = String(name).trim().slice(0, 24)
        if (clean === "" || builtIn.some(p => p.name.toLowerCase() === clean.toLowerCase())) return false
        own = own.filter(p => p.name.toLowerCase() !== clean.toLowerCase()).concat([{ name: clean, gains: tidy(list ?? gains) }])
        if (!list) picked = clean
        keeper.restart()
        return true
    }
    function forget(name) { own = own.filter(p => p.name !== name); keeper.restart() }

    // How much all bands together change a frequency, in dB: the same filters
    // as the sound goes through (peaking, Q 1.4, at 48 kHz).
    function response(list, frequency) {
        const w = 2 * Math.PI * frequency / 48000, c1 = Math.cos(w), c2 = Math.cos(2 * w), s1 = Math.sin(w), s2 = Math.sin(2 * w)
        let total = 0
        for (let i = 0; i < bands.length; i++) {
            if (!list[i]) continue
            const a = Math.pow(10, list[i] / 40), w0 = 2 * Math.PI * bands[i] / 48000
            const alpha = Math.sin(w0) / 2.8, mid = -2 * Math.cos(w0)
            const size = (x, z) => { const re = x + mid * c1 + z * c2, im = mid * s1 + z * s2; return re * re + im * im }
            total += 10 * Math.log10(size(1 + alpha * a, 1 - alpha * a) / size(1 + alpha / a, 1 - alpha / a))
        }
        return total
    }
    // Boosting can push loud music past the limit, which crackles: everything
    // is turned down by as much as the highest point goes up.
    function volumeFor(list) {
        let peak = 0
        for (let i = 0; i <= 120; i++) peak = Math.max(peak, response(list, 20 * Math.pow(1000, i / 120)))
        return Math.pow(10, -peak / 20)
    }
    function numbers() { return [volumeFor(gains).toFixed(4)].concat(gains.map(g => g.toFixed(1))) }

    // ---- the sound filter ----
    onOnChanged: settle.restart()
    onGainsChanged: if (on && running) send()
    // Fresh from a restart it has the numbers it was started with.
    onRunningChanged: { if (running) { problem = ""; send() } }
    Component.onCompleted: { load(); settle.start() }
    // A moment for the settings and the list of nodes to arrive.
    Timer { id: settle; interval: 700; onTriggered: root.follow() }
    function follow() {
        if (switcher.running) return      // looked at again when it is done
        if (on && !running) {
            switcher.command = [Quickshell.shellPath("scripts/equalizer.sh"), "start"].concat(numbers())
            switcher.running = true
            late.restart()
        } else if (!on) {
            problem = ""
            late.stop()
            if (!running) return
            switcher.command = [Quickshell.shellPath("scripts/equalizer.sh"), "stop"]
            switcher.running = true
        }
    }
    Process { id: switcher; onExited: again.restart() }
    // Switched back while it was busy.
    Timer { id: again; interval: 500; onTriggered: if (root.on !== root.running && !late.running) root.follow() }
    Timer { id: late; interval: 6000; onTriggered: if (root.on && !root.running) root.problem = "The equalizer could not start. It needs PipeWire with WirePlumber 0.5 or newer." }

    // One change at a time; the newest numbers go when the last are in.
    property bool waiting: false
    function send() {
        if (sender.running) { waiting = true; return }
        waiting = false
        sender.command = [Quickshell.shellPath("scripts/equalizer.sh"), "set"].concat(numbers())
        sender.running = true
    }
    Process { id: sender; onExited: if (root.waiting && root.on && root.running) root.send() }
}
