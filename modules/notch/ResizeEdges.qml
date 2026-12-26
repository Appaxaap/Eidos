pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"

// The edges of a panel that can be dragged to size: the console, the music player.
Item {
    id: root
    property int strip: 34                  // the top, which is not an edge
    property int edge: 16
    property int wall: 0                    // against the screen's left (-1) or right (1) edge: that side stays put
    property bool tall: true                // the height can be dragged too
    signal dragStarted()
    signal dragged(real dw, real dh)        // since the start
    signal dragEnded()
    signal bigAsked()
    Theme { id: theme; host: root }

    component Grip: MouseArea {
        property int sx: 0
        property int sy: 0
        property point start
        property bool moving: false
        hoverEnabled: true
        preventStealing: true
        cursorShape: sx && sy ? (sx > 0 ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor) : sx ? Qt.SizeHorCursor : Qt.SizeVerCursor
        onPressed: mouse => { start = mapToItem(null, mouse.x, mouse.y); moving = false }
        onPositionChanged: mouse => {
            if (!pressed) return
            const p = mapToItem(null, mouse.x, mouse.y)
            if (!moving && Math.abs(p.x - start.x) + Math.abs(p.y - start.y) < 4) return
            if (!moving) { moving = true; root.dragStarted() }
            // Both sides move, to stay in the middle: twice as wide for each step.
            // Against a screen edge only the other side does.
            root.dragged(sx * (root.wall ? 1 : 2) * (p.x - start.x), sy * (p.y - start.y))
        }
        onReleased: { if (moving) root.dragEnded(); moving = false }
        onCanceled: { if (moving) root.dragEnded(); moving = false }
    }
    Grip { sx: -1; enabled: root.wall !== -1; y: root.strip; width: root.edge; height: parent.height - root.strip - 28 }
    Grip { sx: 1; enabled: root.wall !== 1; x: parent.width - width; y: root.strip; width: root.edge; height: parent.height - root.strip - 28 }
    Grip {
        id: bottomGrip
        sy: 1
        visible: root.tall
        x: 28; y: parent.height - root.edge; width: parent.width - 56; height: root.edge
        onDoubleClicked: root.bigAsked()
        Rectangle {
            readonly property bool lit: bottomGrip.containsMouse || bottomGrip.pressed
            anchors.centerIn: parent
            width: lit ? 76 : 56; height: 5; radius: 3
            color: theme.colors.primaryText
            opacity: lit ? 0.9 : 0.25
            Behavior on opacity { NumberAnimation { duration: theme.animation.hover } }
            Behavior on width { NumberAnimation { duration: theme.animation.hover } }
        }
    }
    // The corners are drawn over nothing, so what is inside keeps its own area.
    Grip { sx: root.wall === -1 ? 0 : -1; sy: root.tall ? 1 : 0; enabled: sx !== 0 || sy !== 0; y: parent.height - 28; width: root.edge; height: 28 }
    Grip { sx: root.wall === 1 ? 0 : 1; sy: root.tall ? 1 : 0; enabled: sx !== 0 || sy !== 0; x: parent.width - root.edge; y: parent.height - 28; width: root.edge; height: 28 }
    Grip { sx: root.wall === -1 ? 0 : -1; sy: 1; visible: root.tall; y: parent.height - root.edge; width: 28; height: root.edge }
    Grip { sx: root.wall === 1 ? 0 : 1; sy: 1; visible: root.tall; x: parent.width - 28; y: parent.height - root.edge; width: 28; height: root.edge }
}
