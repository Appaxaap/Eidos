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

    // Sleep takes the screen away for a moment, leaving only a nameless stand-in.
    readonly property var named: Quickshell.screens.filter(s => s.name !== "")
    readonly property var primary: named.find(s => s.name === primaryName) ?? named[0] ?? null

    // Every other monitor, which gets the slim bar.
    readonly property var others: named.filter(s => s !== primary)

    function refresh() { if (!query.running) query.running = true }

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
}
