import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// One pinned app in the menu. Left click opens it, right click removes it, dragging moves it.
Rectangle {
    id: root
    required property var launcher
    required property int index
    property int size: 34
    property bool vertical: false   // how the pins are lined up
    property real offset: 0         // how far it is dragged along that line
    required property int gap       // between the pins
    readonly property real step: size + gap
    readonly property var app: launcher.appFor(index)
    Theme { id: theme; host: root }

    width: size
    height: size
    radius: theme.radius.sm
    color: mouse.containsMouse && app ? theme.colors.notchHover : theme.colors.card
    z: offset !== 0 ? 1 : 0
    Behavior on color { ColorAnimation { duration: theme.animation.fast } }
    scale: mouse.pressed ? theme.animation.pressScale : mouse.containsMouse && app && offset === 0 ? theme.animation.hoverScale : 1
    Behavior on scale { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutBack } }
    transform: Translate { x: root.vertical ? 0 : root.offset; y: root.vertical ? root.offset : 0 }
    border.width: launcher.full || launcher.dropSlot === index ? 1 : 0
    border.color: theme.colors.accent

    IconImage {
        anchors.centerIn: parent
        visible: !!root.app
        width: root.size - 14
        height: width
        source: !root.app ? "" : String(root.app.icon).startsWith("/") ? "file://" + root.app.icon
            : Quickshell.iconPath(root.app.icon, "application-x-executable")
    }
    Glyph { anchors.centerIn: parent; visible: !root.app; code: "keep"; rotation: 45; size: 14; color: theme.colors.secondaryText }
    StyledText {
        anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.rightMargin: 3
        text: root.index + 1
        color: theme.colors.secondaryText
        font.pixelSize: 9
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: !!root.app
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property real start: 0
        property bool dragging: false
        function along(event) {
            const point = mapToItem(root.parent, event.x, event.y)
            return root.vertical ? point.y : point.x
        }
        function settle() { root.offset = 0; root.launcher.dropSlot = -1 }
        onPressed: event => { start = along(event); dragging = false }
        onPositionChanged: event => {
            if (!(pressedButtons & Qt.LeftButton)) return
            const moved = along(event) - start
            if (!dragging && Math.abs(moved) < 8) return
            dragging = true
            root.offset = Math.max(-root.index * root.step, Math.min((root.launcher.pinPlaces - 1 - root.index) * root.step, moved))
            root.launcher.dropSlot = root.index + Math.round(root.offset / root.step)
        }
        onReleased: {
            if (!dragging) return
            const slot = root.launcher.dropSlot
            settle()
            root.launcher.movePin(root.index, slot)
        }
        onCanceled: settle()
        onClicked: event => {
            if (dragging) return
            if (event.button === Qt.RightButton) root.launcher.unpin(root.index)
            else root.launcher.launch(root.index)
        }
    }
}
