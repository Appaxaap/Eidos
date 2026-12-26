import QtQuick
import QtQuick.Effects
import "../../ui"

// What edit mode has picked up, in the air under the pointer. It is a picture
// of it, in a window as large as the screen, so it can be carried anywhere.
Item {
    id: root
    property real zoom: 1
    property real offsetY: 0                // from the screen's top to this window's
    property bool good: true                // it would stay where it is now
    property bool busy: false
    property var done: null
    Theme { id: theme; host: root; zoom: root.zoom }
    visible: busy
    z: 200

    function lift(slot, atX, atY) {
        flight.stop()
        busy = true; good = true
        width = slot.width; height = slot.height
        x = atX; y = atY + offsetY
        tilt = 0
        picture.source = ""
        slot.body.grabToImage(result => { shot = result; picture.source = result.url },
            Qt.size(Math.ceil(slot.body.width * Screen.devicePixelRatio), Math.ceil(slot.body.height * Screen.devicePixelRatio)))
        picture.width = slot.body.width; picture.height = slot.body.height
        up = 1
    }
    property var shot: null                 // keeps the picture alive
    function move(toX, toY) {
        // It leans the way it is carried.
        tilt = Math.max(-11, Math.min(11, tilt * 0.75 + (toX - x) * 0.45))
        x = toX; y = toY + offsetY
        still.restart()
    }
    function land(toX, toY, then) {
        done = then
        still.stop(); tilt = 0; up = 0; good = true
        flyX.to = toX; flyY.to = toY + offsetY
        flight.restart()
    }
    property real tilt: 0
    property real up: 0
    Behavior on tilt { enabled: !Motion.reduced; NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
    Behavior on up { enabled: !Motion.reduced; NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 2.4 } }
    Timer { id: still; interval: 60; onTriggered: root.tilt = 0 }
    SequentialAnimation {
        id: flight
        ParallelAnimation {
            NumberAnimation { id: flyX; target: root; property: "x"; duration: Motion.reduced ? 1 : 300; easing.type: Easing.OutCubic }
            NumberAnimation { id: flyY; target: root; property: "y"; duration: Motion.reduced ? 1 : 300; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
        }
        ScriptAction { script: { root.busy = false; picture.source = ""; root.shot = null; const then = root.done; root.done = null; if (then) then() } }
    }

    Item {
        anchors.fill: parent
        rotation: Motion.reduced ? 0 : root.tilt
        scale: 1 + 0.22 * root.up
        opacity: root.good ? 1 : 0.75
        Behavior on opacity { NumberAnimation { duration: theme.animation.fast } }
        RectangularShadow { anchors.fill: tile; radius: tile.radius; blur: 26 * root.up; offset.y: 9 * root.up; color: Qt.rgba(0, 0, 0, 0.5 * root.up) }
        Rectangle {
            id: tile
            readonly property int pad: theme.z(8)
            anchors.centerIn: parent
            width: picture.width + pad * 2
            height: Math.min(root.height, theme.z(32))
            radius: theme.z(10)
            color: Qt.rgba(theme.colors.notchHover.r, theme.colors.notchHover.g, theme.colors.notchHover.b, 1)
            border.width: 1.5
            border.color: root.good ? theme.colors.accent : Qt.alpha(theme.colors.primaryText, 0.25)
        }
        Image { id: picture; anchors.centerIn: parent; cache: false; smooth: true }
    }
}
