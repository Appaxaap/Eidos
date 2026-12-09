import QtQuick
import Quickshell
import Quickshell.Io

// What apps are busy with, for the notch, island and bar to show. Apps that
// already show progress on a dock (the Unity launcher API) appear by themselves;
// any other program can add to it, with the command `scripts/eidos-progress` or by writing one
// line of JSON to the socket in the runtime folder (see docs/PROGRESS.md).
Scope {
    id: root
    // Each: { id, title, detail, value, icon, done, stamp }. value is 0 to 1,
    // or below 0 when the total is not known. Replaced whole on every change,
    // so anything bound to it updates.
    property var tasks: []
    readonly property int count: tasks.length
    // Everything together, for one ring or bar when several are running.
    readonly property real average: {
        const known = tasks.filter(t => t.value >= 0)
        return known.length ? known.reduce((sum, t) => sum + t.value, 0) / known.length : -1
    }
    readonly property string socketPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/eidos-progress.sock"
    // How long a finished task stays, and how long one may stay silent.
    readonly property int doneMs: 2500
    readonly property int staleMs: 120000

    function clean(text, limit) { return String(text ?? "").replace(/[\u0000-\u001f]/g, " ").slice(0, limit) }

    // Adds a task, or changes the one with the same id. Anything left empty
    // (or a value of -2) stays as it was.
    function set(id, title, detail, value, icon) {
        id = clean(id, 80)
        if (id === "") return
        const old = tasks.find(t => t.id === id)
        const task = {
            id: id,
            title: title !== "" ? clean(title, 80) : old ? old.title : id,
            detail: detail !== "" ? clean(detail, 120) : old ? old.detail : "",
            value: value === -2 ? (old ? old.value : -1) : value < 0 ? -1 : Math.min(1, value),
            icon: icon !== "" ? clean(icon, 40) : old ? old.icon : "download",
            done: false,
            stamp: Date.now()
        }
        tasks = old ? tasks.map(t => t.id === id ? task : t) : tasks.concat([task])
    }
    function finish(id) {
        const old = tasks.find(t => t.id === id)
        if (!old) return
        tasks = tasks.map(t => t.id === id ? Object.assign({}, t, { value: 1, done: true, stamp: Date.now() }) : t)
    }
    function remove(id) { tasks = tasks.filter(t => t.id !== id) }

    // Finished ones go after a moment; silent ones were left behind by a crash.
    Timer {
        interval: 1000
        repeat: true
        running: root.count > 0
        onTriggered: {
            const now = Date.now()
            const keep = root.tasks.filter(t => now - t.stamp < (t.done ? root.doneMs : root.staleMs))
            if (keep.length !== root.tasks.length) root.tasks = keep
        }
    }

    // One line of JSON for each change:
    // {"id":"copy","title":"Sending photos","detail":"Pixel 8","value":0.4,"icon":"download"}
    // {"id":"copy","done":true}   or   {"id":"copy","remove":true}
    function handle(line) {
        let data
        try { data = JSON.parse(line) } catch (e) { return }
        if (!data || typeof data !== "object" || typeof data.id !== "string") return
        if (data.remove) { remove(data.id); return }
        const value = typeof data.value === "number" ? data.value : data.value === null ? -1 : -2
        if (data.done) { finish(data.id); return }
        set(data.id, typeof data.title === "string" ? data.title : "", typeof data.detail === "string" ? data.detail : "", value,
            typeof data.icon === "string" ? data.icon : "")
    }
    // The standard way apps already show progress on a dock or taskbar (the Unity
    // launcher API, used by browsers, file managers and many others). The signal
    // carries an app and its fields; progress-visible false means it is finished.
    function handleUnity(line) {
        let data
        try { data = JSON.parse(line).payload.data } catch (e) { return }
        if (!Array.isArray(data) || typeof data[0] !== "string" || !data[1]) return
        const app = clean(data[0], 100).replace(/^application:\/\//, "")
        const visible = data[1]["progress-visible"], progress = data[1]["progress"]
        const id = "unity:" + app
        if (visible && visible.data === false) { finish(id); return }
        if (!progress || typeof progress.data !== "number") {
            if (visible && visible.data === true) {
                if (!tasks.find(t => t.id === id)) set(id, name(app), "", -1, "")
                else set(id, "", "", -2, "")
            }
            return
        }
        const first = !tasks.find(t => t.id === id)
        set(id, first ? name(app) : "", "", progress.data, first ? "download" : "")
    }
    function name(app) {
        const entry = DesktopEntries.heuristicLookup(app.replace(/\.desktop$/, ""))
        return entry ? entry.name : app.replace(/\.desktop$/, "")
    }
    Process {
        running: true
        command: ["busctl", "--user", "monitor", "--json=short", "--match", "type='signal',interface='com.canonical.Unity.LauncherEntry'"]
        stdout: SplitParser { onRead: line => root.handleUnity(line) }
    }

    SocketServer {
        active: true
        path: root.socketPath
        handler: Socket {
            parser: SplitParser { onRead: line => root.handle(line) }
        }
    }

    IpcHandler {
        target: "progress"
        // value 0 to 1, or -1 when the total is not known; -2 keeps the old one.
        function set(id: string, title: string, detail: string, value: real, icon: string): void { root.set(id, title, detail, value, icon) }
        function done(id: string): void { root.finish(id) }
        function remove(id: string): void { root.remove(id) }
        function clear(): void { root.tasks = [] }
        // Two fake transfers, to see how it looks.
        function demo(): void { demoRun.start() }
    }

    QtObject {
        id: demoRun
        property real a: 0
        property real b: 0
        function start() {
            a = 0; b = 0
            root.set("demo-photos", "Sending photos", "Pixel 8", 0, "download")
            root.set("demo-backup", "Backing up", "Documents", 0, "arrow_upward")
            demoTimer.restart()
        }
        readonly property Timer timer: Timer {
            id: demoTimer
            interval: 250
            repeat: true
            onTriggered: {
                demoRun.a = Math.min(1, demoRun.a + 0.012)
                demoRun.b = Math.min(1, demoRun.b + 0.02)
                const speed = (3 + 2 * Math.sin(demoRun.a * 9)).toFixed(1)
                root.set("demo-photos", "", "Pixel 8 · " + speed + " MB/s", demoRun.a, "")
                root.set("demo-backup", "", Math.round(demoRun.b * 480) + " of 480 files", demoRun.b, "")
                if (demoRun.a >= 1) { root.finish("demo-photos"); }
                if (demoRun.b >= 1) { root.finish("demo-backup"); }
                if (demoRun.a >= 1 && demoRun.b >= 1) running = false
            }
        }
    }
}
