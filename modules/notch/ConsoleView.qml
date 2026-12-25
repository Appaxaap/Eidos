pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// The console's frame: tabs, pin and close along the top, and edges to drag.
// The terminal itself is another process drawing over the middle.
Item {
    id: root
    required property var terminal          // services/Terminal.qml
    required property var prefs
    property int strip: 34
    property int edge: 16
    property int wall: 0                    // against the screen's left (-1) or right (1) edge: that side stays put
    readonly property bool pinned: prefs.values.consoleKeepOpen
    signal hideAsked()
    signal dragStarted()
    signal dragged(real dw, real dh)        // since the start
    signal dragEnded()
    signal bigAsked()
    Theme { id: theme; host: root }

    component Pill: Rectangle {
        id: pill
        property string code: ""
        property string label: ""
        property bool on: false
        signal hit()
        width: label !== "" ? words.implicitWidth + 24 : 28
        height: 26; radius: 13
        color: on ? theme.colors.accent : pillMouse.containsMouse ? theme.colors.outlineVariant : "transparent"
        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
        Glyph { visible: pill.label === ""; anchors.centerIn: parent; code: pill.code; size: 13; color: pill.on ? theme.colors.background : theme.colors.primaryText }
        StyledText { id: words; visible: pill.label !== ""; anchors.centerIn: parent; text: pill.label; color: pill.on ? theme.colors.background : theme.colors.primaryText; font.pixelSize: theme.typography.caption }
        MouseArea { id: pillMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pill.hit() }
    }

    // The strip itself: a middle click hides the console.
    MouseArea { width: parent.width; height: root.strip; acceptedButtons: Qt.MiddleButton; onClicked: root.hideAsked() }

    Row {
        id: tabRow
        x: root.edge; y: 5
        spacing: theme.spacing.xs
        readonly property real room: root.width - x * 2 - ends.width - 48
        Repeater {
            model: root.terminal.tabs
            Rectangle {
                id: chip
                required property var modelData
                readonly property bool asking: root.terminal.armed === modelData.id
                width: Math.max(56, Math.min(200, tabRow.room / Math.max(1, root.terminal.tabs.length) - tabRow.spacing))
                height: 26; radius: 13
                // Not the card colours: those can be set fully see-through.
                color: asking ? "#B3434A" : modelData.id === root.terminal.current ? theme.colors.outlineVariant : theme.colors.border
                MouseArea { id: chipMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.terminal.send({ type: "pick", id: chip.modelData.id }) }
                Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 6; height: 6; radius: 3; color: chip.modelData.busy ? "#7FD08A" : theme.colors.secondaryText }
                StyledText {
                    x: 22; width: parent.width - 48
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: chip.asking ? "Stop it?" : chip.modelData.title
                    color: chip.asking ? "white" : theme.colors.primaryText
                    font.pixelSize: theme.typography.caption
                }
                Pill { anchors.right: parent.right; anchors.rightMargin: 2; anchors.verticalCenter: parent.verticalCenter; width: 22; height: 22; code: "close"; onHit: root.terminal.closeTab(chip.modelData.id) }
            }
        }
        Pill { code: "add"; onHit: root.terminal.send({ type: "newTab" }) }
    }
    Row {
        id: ends
        anchors.right: parent.right; anchors.rightMargin: root.edge
        y: 5
        spacing: theme.spacing.xs
        Pill { code: "keep"; on: root.pinned; onHit: root.prefs.values.consoleKeepOpen = !root.pinned }
        Pill {
            readonly property bool asking: root.terminal.armed === -1
            code: "close"
            label: asking ? "Stop " + root.terminal.busy + " running?" : ""
            on: asking
            onHit: root.terminal.quit()
        }
    }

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
    // The corners leave the terminal's own area alone.
    Grip { sx: root.wall === -1 ? 0 : -1; sy: 1; y: parent.height - 28; width: 28; height: 28 }
    Grip { sx: root.wall === 1 ? 0 : 1; sy: 1; x: parent.width - 28; y: parent.height - 28; width: 28; height: 28 }
}
