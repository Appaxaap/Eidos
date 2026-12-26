pragma Singleton
import QtQuick
import Quickshell

// The windows that are open, as the dock's window list sees them:
// { id, appId, title, active, minimized }. Shared so a notification can tell
// whether its app has a window to bring forward or needs starting.
Singleton {
    property var list: []
    property bool ready: false
}
