import QtQuick
import Quickshell

// Loads the tiling KWin script (scripts/tiling.js). It does nothing until
// Meta+Alt+T is pressed. A script that is already loaded is left alone, so
// restarting the shell does not forget which windows are tiled.
Scope {
    Component.onCompleted: Quickshell.execDetached(["sh", "-c",
        'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@"; }; [ "$(k isScriptLoaded eidos-tiling)" = true ] && exit 0; k loadScript "$1" eidos-tiling >/dev/null && k start >/dev/null',
        "sh", Quickshell.shellPath("scripts/tiling.js")])
}
