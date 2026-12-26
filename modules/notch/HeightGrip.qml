import QtQuick
import "../../ui"
import "../../ui/components"

// Edit mode: a grip under the bar, notch or island, to drag its height.
// A double click puts it back to 100%.
Item {
    id: root
    property real value: 1
    property real unit: 32                  // pixels at 100%
    property real shown: 1
    readonly property alias held: mouse.pressed
    property bool wide: false               // the whole edge can be dragged, not just the grip
    signal started()
    signal dragged(real value)
    signal ended()
    width: 96; height: wide ? 12 : 18
    Theme { id: theme; host: root }
    Rectangle {
        visible: root.wide
        y: 4; width: parent.width; height: 2
        color: theme.colors.accent
        opacity: mouse.containsMouse || mouse.pressed ? 1 : 0.35
        Behavior on opacity { NumberAnimation { duration: theme.animation.hover } }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.wide ? 2 : 5
        width: mouse.containsMouse || mouse.pressed ? 72 : 52; height: 6; radius: 3
        color: mouse.containsMouse || mouse.pressed ? theme.colors.accent : theme.colors.primaryText
        border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.5)
        Behavior on width { NumberAnimation { duration: theme.animation.hover } }
    }
    Rectangle {
        visible: mouse.pressed
        anchors.horizontalCenter: parent.horizontalCenter
        y: 18
        width: label.width + 20; height: 26; radius: 13
        color: Qt.rgba(theme.colors.notchHover.r, theme.colors.notchHover.g, theme.colors.notchHover.b, 1)
        StyledText { id: label; anchors.centerIn: parent; text: Math.round(root.shown * 100) + "%"; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
    }
    MouseArea {
        id: mouse
        property real from: 0
        property real start: 1
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.SizeVerCursor
        onPressed: event => { from = mapToItem(null, 0, event.y).y; start = root.value; root.started() }
        onPositionChanged: event => { if (pressed) root.dragged(Math.max(0.8, Math.min(1.6, Math.round((start + (mapToItem(null, 0, event.y).y - from) / root.unit) * 100) / 100))) }
        onReleased: root.ended()
        onCanceled: root.ended()
        onDoubleClicked: { root.dragged(1); root.ended() }
    }
}
