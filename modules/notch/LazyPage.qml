import QtQuick
import "../../ui"

// A panel that is built when first needed, to save memory. It stays for a while
// after closing, so opening it again is instant. It rises and swells into place
// when the frame has opened, and sinks away quickly on close.
Loader {
    id: page
    property bool open: false
    property bool warm: false
    property bool prewarm: false
    property bool cache: true       // false frees it as soon as it has faded
    property bool holdOpen: false   // the frame fades it out instead of the page sinking
    property real settle: 0         // 0 away, 1 in place
    anchors.horizontalCenter: parent.horizontalCenter
    y: theme.spacing.lg
    visible: settle > 0
    enabled: open
    opacity: Motion.reduced ? settle : Math.min(1, settle * 1.4)
    active: open || (cache && warm) || prewarm || settle > 0
    transform: [
        Scale { origin.x: page.width / 2; origin.y: 0; xScale: Motion.reduced ? 1 : 0.92 + 0.08 * page.settle; yScale: xScale },
        Translate { y: Motion.reduced ? 0 : (1 - page.settle) * 22 }
    ]
    onOpenChanged: {
        if (open) { warm = true; cool.stop(); closing.stop(); settle = 0; opening.restart() }
        else { opening.stop(); if (!holdOpen) closing.restart(); cool.restart() }
    }
    SequentialAnimation {
        id: opening
        PauseAnimation { duration: Motion.reduced ? 0 : 70 }
        NumberAnimation { target: page; property: "settle"; to: 1; duration: Motion.reduced ? theme.animation.normal : theme.animation.emphasized + 60; easing.type: Motion.reduced ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 0.8 }
    }
    NumberAnimation { id: closing; target: page; property: "settle"; to: 0; duration: Motion.reduced ? theme.animation.normal : theme.animation.fast; easing.type: Easing.InCubic }
    Theme { id: theme }
    Timer { id: cool; interval: 30000; onTriggered: page.warm = false }
}
