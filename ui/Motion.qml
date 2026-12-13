pragma Singleton
import QtQuick
import Quickshell

// Reduce motion: when on, panels and buttons move the way they did before the
// extra animation was added. Set from the user's options.
Singleton {
    property bool reduced: false
}
