pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit

// Answers password requests from other programs with Eidos's own box.
// Off by default; the setting hands the job back to KDE's box.
Scope {
    id: root
    required property var prefs
    property var screen: null
    readonly property string script: Quickshell.shellPath("scripts/polkit.sh")
    readonly property bool wanted: prefs.values.polkitBox
    // KDE's box has stepped aside, so Eidos may register.
    property bool ready: false

    function sync() {
        if (wanted) {
            turnOff.running = false
            if (!turnOn.running) turnOn.running = true
        } else {
            ready = false
            turnOn.running = false
            turnOff.running = true
        }
    }
    onWantedChanged: sync()
    Component.onCompleted: sync()

    Process {
        id: turnOn
        command: ["bash", root.script, "on"]
        onExited: code => root.ready = code === 0 && root.wanted
    }
    Process {
        id: turnOff
        command: ["bash", root.script, "off"]
    }

    Loader {
        active: root.ready
        sourceComponent: Scope {
            id: session
            PolkitAgent { id: agent }
            // The box is kept a moment after the request ends, so it can leave.
            // Decided here, not by a binding, so it is never torn down and rebuilt empty.
            property bool shown: false
            readonly property bool asking: agent.isActive && agent.flow !== null
            onAskingChanged: {
                if (asking) { hide.stop(); shown = true }
                else hide.restart()
            }
            Timer { id: hide; interval: 900; onTriggered: session.shown = false }
            LazyLoader {
                active: session.shown
                PolkitPrompt { flow: agent.flow; screen: root.screen }
            }
        }
    }
}
