pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Keep awake: while on, the screen does not dim, lock or sleep. KDE is asked
// through kde-inhibit, which holds the request for as long as it runs; it is
// let go when this is switched off or Eidos stops. Lives here, not in the
// quick settings panel, so it stays on after the panel closes.
Singleton {
    id: root
    property bool active: false
    function toggle() { active = !active }
    Process {
        running: root.active
        command: ["kde-inhibit", "--power", "--screenSaver", "sleep", "infinity"]
        // Stopped from outside: show it as off.
        onExited: if (root.active) root.active = false
    }
}
