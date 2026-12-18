import QtQuick
import Quickshell
import Quickshell.Io

// The next meeting, read from the calendar link set in Settings.
Item {
    id: root
    property string link: ""
    property var events: []      // { title, start, end, link }, times in seconds
    property string problem: ""
    property bool read: false
    property string dismissed: ""
    property double now: Date.now() / 1000

    // Shown from 10 minutes before it starts until 5 minutes after.
    readonly property var current: events.find(e => now >= e.start - 600 && now < Math.min(e.start + 300, e.end) && key(e) !== dismissed) || null
    readonly property string when: !current ? "" : now >= current.start ? "now" : "in " + Math.ceil((current.start - now) / 60) + " min"

    function key(event) { return event.start + event.title }
    function dismiss() { if (current) dismissed = key(current) }
    // The link came from an invite, so it is only ever handed to the browser.
    function join() {
        if (current && current.link.startsWith("https://")) Quickshell.execDetached(["xdg-open", current.link])
        dismiss()
    }

    onLinkChanged: { events = []; problem = ""; read = false; look.running = false; typing.restart() }
    Timer { id: typing; interval: 1500; onTriggered: look.running = root.link.trim() !== "" }
    Process {
        id: look
        command: ["python3", Quickshell.shellPath("scripts/meetings.py")]
        stdinEnabled: true
        onStarted: write(root.link.trim() + "\n")
        stdout: StdioCollector {
            onStreamFinished: {
                if (text === "") return      // stopped because the link changed
                const answer = JSON.parse(text)
                root.problem = answer.problem || ""
                // A failed refresh keeps what is already known.
                if (answer.events) { root.events = answer.events; root.read = true }
            }
        }
    }
    Timer { interval: 300000; repeat: true; running: root.link.trim() !== ""; onTriggered: look.running = true }
    Timer { interval: 10000; repeat: true; triggeredOnStart: true; running: root.events.length > 0; onTriggered: root.now = Date.now() / 1000 }
}
