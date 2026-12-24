pragma Singleton
import QtQuick
import Quickshell

// One right-click menu on screen at a time. Whoever opens a menu claims it,
// and the others close theirs. dismissAll closes every menu and app launcher.
Singleton {
    signal claimed(var owner)
    signal dismissAll()
    function claim(owner) { claimed(owner) }
}
