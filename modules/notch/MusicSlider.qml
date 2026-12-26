import QtQuick
import "../../ui"

// A thin slider that lies down: seek, volume, balance. 0 to 1; `middle` fills
// from the centre and catches there.
Item {
    id: root
    property real value: 0
    property bool middle: false
    property bool late: false               // tells only when let go (seeking)
    property real step: 0.05                // a turn of the wheel
    readonly property bool pressed: mouse.pressed
    readonly property real shown: mouse.pressed ? at : Math.max(0, Math.min(1, value))
    property real at: 0
    signal moved(real to)
    implicitHeight: 20
    opacity: enabled ? 1 : 0.4
    Theme { id: theme; host: root }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: mouse.containsMouse || mouse.pressed ? 6 : 4; radius: height / 2
        color: Qt.alpha(theme.colors.primaryText, 0.18)
        Behavior on height { NumberAnimation { duration: theme.animation.fast } }
        Rectangle {
            readonly property real from: root.middle ? Math.min(0.5, root.shown) : 0
            x: parent.width * from
            width: parent.width * ((root.middle ? Math.max(0.5, root.shown) : root.shown) - from)
            height: parent.height; radius: height / 2
            color: theme.colors.accent
        }
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: (parent.width - width) * root.shown
        width: 12; height: 12; radius: 6
        color: theme.colors.primaryText
        // Out of the way until it is needed; the balance needs it to be read at all.
        scale: mouse.pressed ? 1.15 : mouse.containsMouse ? 1 : root.middle ? 0.75 : 0
        Behavior on scale { NumberAnimation { duration: theme.animation.fast } }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function follow(x: real) {
            const v = Math.max(0, Math.min(1, (x - 6) / (width - 12)))
            root.at = root.middle && Math.abs(v - 0.5) < 0.04 ? 0.5 : v
            if (!root.late) root.moved(root.at)
        }
        onPressed: event => follow(event.x)
        onPositionChanged: event => { if (pressed) follow(event.x) }
        onReleased: if (root.late) root.moved(root.at)
        onDoubleClicked: if (root.middle) root.moved(0.5)
        onWheel: event => root.moved(Math.max(0, Math.min(1, root.value + (event.angleDelta.y > 0 ? root.step : -root.step))))
    }
}
