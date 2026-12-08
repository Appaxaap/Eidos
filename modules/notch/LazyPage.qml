import QtQuick
import "../../ui"

// A panel that is built when first needed, to save memory. It stays for a while
// after closing, so opening it again is instant.
Loader {
    id: page
    property bool open: false
    property bool warm: false
    anchors.horizontalCenter: parent.horizontalCenter
    y: theme.spacing.lg
    visible: opacity > 0
    enabled: open
    opacity: open ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
    active: open || warm || opacity > 0
    onOpenChanged: {
        if (open) { warm = true; cool.stop() }
        else cool.restart()
    }
    Theme { id: theme }
    Timer { id: cool; interval: 30000; onTriggered: page.warm = false }
}
