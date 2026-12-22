pragma Singleton
import QtQuick
import Quickshell

// Plasma's own hotspot, kept alive here because it is still working after the panel closes.
Singleton {
    // Null when Plasma's network widget (plasma-nm) is not installed.
    readonly property var handler: loader.item
    Loader { id: loader; source: "PlasmaHotspot.qml" }
}
