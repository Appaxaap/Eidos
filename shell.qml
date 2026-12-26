import QtQuick
import Quickshell
import "services"
import "modules/notch"
import "modules/dockv2"
import "modules/launcher"

ShellRoot {
    Prefs { id: appPrefs }
    Notch { prefs: appPrefs }

    // The one dock: V2 promoted, V1 retired.
    DockV2 {
        id: dock
        prefs: appPrefs
    }

    LauncherWindow {
        id: launcher
        prefs: appPrefs
        toplevels: dock.toplevels
        dockRect: dock.plateRect
    }
}
