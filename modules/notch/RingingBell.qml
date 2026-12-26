import QtQuick
import "../../ui"
import "../../ui/components"

// A bell that swings while an alarm rings.
Glyph {
    id: root
    property bool ringing: false
    code: "notifications_active"
    transformOrigin: Item.Top
    SequentialAnimation on rotation {
        running: root.ringing && !Motion.reduced
        loops: Animation.Infinite
        alwaysRunToEnd: true
        NumberAnimation { to: 18; duration: 90; easing.type: Easing.OutQuad }
        NumberAnimation { to: -16; duration: 130 }
        NumberAnimation { to: 11; duration: 120 }
        NumberAnimation { to: -6; duration: 110 }
        NumberAnimation { to: 0; duration: 100 }
        PauseAnimation { duration: 420 }
    }
}
