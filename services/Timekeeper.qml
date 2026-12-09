import QtQuick
import Quickshell

// A countdown timer and a stopwatch. Both keep going while the panel is shut,
// because they count from the clock, not from the screen.
Scope {
    id: root
    signal finished()

    property real now: Date.now()   // moves only while something runs

    // Timer
    property int timerSet: 300000          // what a fresh start counts down from, in ms
    property bool timerRunning: false
    property real timerEnd: 0
    property real timerPaused: 0           // what was left when it was paused; 0 = untouched
    property bool timerDone: false
    readonly property real timerLeft: timerRunning ? Math.max(0, timerEnd - now) : timerDone ? 0 : timerPaused > 0 ? timerPaused : timerSet
    readonly property bool timerStarted: timerRunning || timerPaused > 0 || timerDone

    // Stopwatch
    property bool watchRunning: false
    property real watchStart: 0
    property real watchBefore: 0
    readonly property real watchElapsed: watchRunning ? watchBefore + now - watchStart : watchBefore

    readonly property bool busy: timerRunning || watchRunning

    function timerToggle() {
        if (timerRunning) {
            timerPaused = Math.max(1, timerEnd - Date.now())
            timerRunning = false
            return
        }
        now = Date.now()
        timerDone = false
        timerEnd = now + (timerPaused > 0 ? timerPaused : timerSet)
        timerRunning = true
    }
    function timerReset() { timerRunning = false; timerPaused = 0; timerDone = false }
    function timerAdjust(ms) {
        if (timerStarted) return
        timerDone = false
        timerSet = Math.max(60000, Math.min(99 * 3600000, timerSet + ms))
    }
    function timerPick(ms) { if (!timerStarted) { timerDone = false; timerSet = ms } }

    function watchToggle() {
        if (watchRunning) {
            watchBefore += Date.now() - watchStart
            watchRunning = false
            return
        }
        now = Date.now()
        watchStart = now
        watchRunning = true
    }
    function watchReset() { watchRunning = false; watchBefore = 0 }

    // 1:05:09, or 04:32 when under an hour. Rounded up, so it ends on 00:00.
    function clock(ms, roundUp) {
        const total = Math.max(0, roundUp ? Math.ceil(ms / 1000) : Math.floor(ms / 1000))
        const h = Math.floor(total / 3600), m = Math.floor(total / 60) % 60, s = total % 60
        const two = n => (n < 10 ? "0" : "") + n
        return h > 0 ? h + ":" + two(m) + ":" + two(s) : two(m) + ":" + two(s)
    }

    Timer {
        interval: 100
        running: root.busy
        repeat: true
        onTriggered: {
            root.now = Date.now()
            if (root.timerRunning && root.now >= root.timerEnd) {
                root.timerRunning = false
                root.timerPaused = 0
                root.timerDone = true
                Quickshell.execDetached(["timeout", "5", "pw-play", Quickshell.shellPath("sounds/chime.wav")])
                Quickshell.execDetached(["notify-send", "-a", "Eidos", "-i", "alarm-symbolic", "Timer finished", root.clock(root.timerSet, true) + " is up"])
                root.finished()
            }
        }
    }
}
