import QtQuick
import Quickshell
import "../ui"

// Loads the tiling KWin script (scripts/tiling/). It does nothing until
// Meta+Alt+T is pressed. A script that is already loaded is left alone, so
// restarting the shell does not forget which windows are tiled.
Scope {
    id: root
    // The script reads "Reduce motion" from kwinrc, so keep it in step.
    function sync() {
        Quickshell.execDetached(["sh", "-c",
            'kwriteconfig6 --file kwinrc --group Script-eidos-tiling --key reduceMotion "$1" && qdbus6 org.kde.KWin /KWin reconfigure',
            "sh", Motion.reduced ? "true" : "false"])
    }
    Connections { target: Motion; function onReducedChanged() { root.sync() } }
    Component.onCompleted: { root.sync(); Quickshell.execDetached(["sh", "-c",
        'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@"; }; [ "$(k isScriptLoaded eidos-tiling)" = true ] && exit 0; k loadDeclarativeScript "$1" eidos-tiling >/dev/null && k start >/dev/null',
        "sh", Quickshell.shellPath("scripts/tiling/main.qml")]) }
}
