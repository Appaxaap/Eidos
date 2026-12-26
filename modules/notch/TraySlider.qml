import QtQuick
import "../../ui"

// A small slider for edit mode: the size of the buttons and the space between them.
Item {
    id: slider
    property real from: 0
    property real to: 1
    property real step: 0.1
    property real now: 0
    property real value: 0                  // while it is dragged
    readonly property alias pressed: slideMouse.pressed
    signal chosen(real value)
    signal reset()
    Theme { id: theme; host: slider }
    readonly property real part: Math.max(0, Math.min(1, ((pressed ? value : now) - from) / (to - from)))
    width: 130; height: 28
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: theme.colors.outlineVariant }
    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: knob.x + 8; height: 4; radius: 2; color: theme.colors.accent }
    Rectangle { id: knob; anchors.verticalCenter: parent.verticalCenter; x: (parent.width - 16) * slider.part; width: 16; height: 16; radius: 8; color: theme.colors.primaryText; border.width: 2; border.color: theme.colors.accent }
    MouseArea {
        id: slideMouse
        property real grab: 0
        property bool moved: false
        function read(x) { slider.value = Math.round((slider.from + (slider.to - slider.from) * Math.max(0, Math.min(1, (x - 8) / (width - 16)))) / slider.step) * slider.step }
        anchors.fill: parent
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        // Taken by its knob it stays where it is; elsewhere it jumps there.
        onPressed: event => { const at = knob.x + 8; grab = Math.abs(event.x - at) < 10 ? event.x - at : 0; moved = grab === 0; slider.value = slider.now; if (moved) read(event.x) }
        onPositionChanged: event => { if (pressed) { moved = true; read(event.x - grab) } }
        onReleased: if (moved) slider.chosen(Math.round(slider.value * 100) / 100)
        onDoubleClicked: { moved = false; slider.reset() }
    }
}
