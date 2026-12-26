pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// A menu inside the music player. Items: { text, icon, key (its shortcut),
// off, ticked, run (what it does) or sub (more items, shown in its place) }.
// It looks like the launcher's menu (LauncherMenu).
Item {
    id: root
    property bool open: false
    property var items: []
    property var trail: []                  // the menus it came through
    property real wantX: 0
    property real wantY: 0
    property bool upwards: false
    anchors.fill: parent
    visible: card.opacity > 0
    Theme { id: theme; host: root }

    function show(list, x, y, up) { trail = []; items = list; wantX = x; wantY = y; upwards = up; scroll.contentY = 0; open = true }
    function beside(item, list, up) {
        const p = item.mapToItem(root, 0, up ? -6 : item.height + 6)
        show(list, p.x, p.y, up)
    }
    function pick(entry) {
        if (entry.off) return
        if (entry.sub) { trail = trail.concat([items]); items = entry.sub; scroll.contentY = 0; return }
        open = false
        entry.run()
    }
    function back() { items = trail[trail.length - 1]; trail = trail.slice(0, -1) }

    MouseArea { anchors.fill: parent; enabled: root.open; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onPressed: root.open = false; onWheel: event => event.accepted = true }
    Rectangle {
        id: card
        enabled: root.open
        width: 232
        height: Math.min(column.implicitHeight + theme.spacing.xs * 2, root.height - 16)
        x: Math.max(8, Math.min(root.width - width - 8, root.wantX))
        y: Math.max(8, Math.min(root.height - height - 8, root.upwards ? root.wantY - height : root.wantY))
        radius: theme.radius.lg
        // The panel's own colour, but solid: words lie under it.
        color: Qt.rgba(theme.colors.notch.r, theme.colors.notch.g, theme.colors.notch.b, 1)
        border.width: 1
        border.color: theme.colors.outlineVariant
        opacity: root.open ? 1 : 0
        scale: root.open ? 1 : 0.94
        transformOrigin: root.upwards ? Item.BottomLeft : Item.TopLeft
        Behavior on opacity { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        Flickable {
            id: scroll
            anchors.fill: parent
            anchors.margins: theme.spacing.xs
            clip: true
            contentHeight: column.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            FastWheel { flickable: scroll; step: 90 }
            Column {
                id: column
                width: scroll.width
                MenuRow { visible: root.trail.length > 0; entry: ({ text: "Back", icon: "arrow_back" }); onHit: root.back() }
                Repeater {
                    model: root.items
                    MenuRow { id: line; required property var modelData; entry: modelData; onHit: root.pick(line.modelData) }
                }
            }
        }
    }
    component MenuRow: Rectangle {
        id: row
        property var entry: ({})
        signal hit()
        width: column.width; height: 30; radius: theme.radius.sm
        color: rowMouse.containsMouse && !entry.off ? theme.colors.notchRaised : "transparent"
        Behavior on color { ColorAnimation { duration: theme.animation.hover } }
        opacity: entry.off ? 0.45 : 1
        Glyph { x: theme.spacing.sm; anchors.verticalCenter: parent.verticalCenter; code: row.entry.icon || ""; visible: code !== ""; size: 13; color: theme.colors.primaryText }
        StyledText {
            x: 32; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - (hint.visible ? hint.width + 18 : 28)
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: row.entry.text || ""
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.caption
        }
        StyledText { id: hint; visible: text !== ""; anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm; anchors.verticalCenter: parent.verticalCenter; text: row.entry.key || ""; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
        Glyph { visible: !!row.entry.ticked; anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm; anchors.verticalCenter: parent.verticalCenter; code: "check"; size: 13; color: theme.colors.accent }
        Glyph { visible: !!row.entry.sub; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; code: "chevron_right"; size: 12; color: theme.colors.secondaryText }
        MouseArea { id: rowMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: row.entry.off ? Qt.ArrowCursor : Qt.PointingHandCursor; onClicked: row.hit() }
    }
}
