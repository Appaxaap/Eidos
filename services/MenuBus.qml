pragma Singleton
import QtQuick
import Quickshell

// One right-click menu on screen at a time, across the top bar and the dock.
// Whoever opens a menu claims it, and the others close theirs. dismissAll
// closes every menu and app launcher (Peek at desktop sends it).
Singleton {
    signal claimed(var owner)
    signal dismissAll()
    // Something asks for one of the top panels, by name.
    signal panelAsked(string page)
    // A dock icon was clicked: panels opened from the top bar close.
    signal dockPressed()
    // Where the dock sits, so the top bar's click-outside cover leaves a hole
    // there and a click on the dock reaches the dock the first time.
    property rect dockRect: Qt.rect(0, 0, 0, 0)
    property var dockScreen: null
    function claim(owner) { claimed(owner) }
}
