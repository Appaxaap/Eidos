pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"
import "../../services"

// The front app's icon, hovered or right-clicked: its windows, and what a
// panel's task menu would offer.
Column {
    id: root
    required property var apps   // services/ActiveApp
    readonly property var target: apps.target
    readonly property var actions: target.actions
    // Apps that name their own "New Window" are opened that way.
    readonly property var ownNew: actions.find(a => /^new window$/i.test(a.name)) ?? null
    // Empty once another app is in front.
    readonly property var windows: apps.app === target.app ? apps.windows : []
    signal dismissed()
    spacing: 2
    Theme { id: theme; host: root }

    StyledText {
        x: theme.spacing.sm
        width: parent.width - x * 2
        bottomPadding: theme.spacing.xs
        text: root.windows.length > 1 ? root.target.name + " · " + root.windows.length + " windows" : root.target.name
        elide: Text.ElideRight
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.caption
    }
    Repeater {
        model: root.windows.slice(0, 8)
        MenuRow {
            required property var modelData
            label: modelData.title || root.target.name
            marked: modelData.id === root.apps.window
            closable: true
            onClicked: { root.apps.activate(modelData.id); root.dismissed() }
            onCloseClicked: { root.apps.close(modelData.id); root.dismissed() }
        }
    }
    StyledText {
        visible: root.windows.length > 8
        x: 32
        text: "and " + (root.windows.length - 8) + " more"
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.caption
    }
    Item {
        visible: root.windows.length > 0
        width: parent.width
        height: 9
        Rectangle { anchors.centerIn: parent; width: parent.width - theme.spacing.md; height: 1; color: theme.colors.notchHover }
    }
    MenuRow {
        visible: root.target.command.length > 0
        code: "window"
        label: "New window"
        onClicked: {
            Launch.run(root.ownNew ? root.ownNew.command : root.target.command, root.target.directory)
            root.dismissed()
        }
    }
    Repeater {
        model: root.actions.filter(a => a !== root.ownNew).slice(0, 6)
        MenuRow {
            required property var modelData
            label: modelData.name
            onClicked: { Launch.run(modelData.command, root.target.directory); root.dismissed() }
        }
    }
    MenuRow {
        code: "close"
        label: "Close window"
        onClicked: { root.apps.close(root.target.window); root.dismissed() }
    }

    component MenuRow: Rectangle {
        id: row
        property string label
        property string code: ""
        property bool marked: false      // the window in front
        property bool closable: false
        signal clicked()
        signal closeClicked()
        width: parent ? parent.width : 0
        height: 32
        radius: theme.radius.sm
        color: hover.hovered ? theme.colors.notchHover : "transparent"
        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
        scale: press.pressed && !Motion.reduced ? 0.97 : 1
        Behavior on scale { NumberAnimation { duration: theme.animation.press; easing.type: Easing.OutCubic } }
        Rise { target: row; order: Positioner.index; distance: 6 }
        HoverHandler { id: hover }
        Rectangle {
            visible: row.marked
            x: 13
            anchors.verticalCenter: parent.verticalCenter
            width: 6; height: 6; radius: 3
            color: theme.colors.accent
        }
        Glyph {
            x: theme.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            visible: row.code !== ""
            code: row.code
            size: 13
            color: theme.colors.primaryText
        }
        StyledText {
            x: 32
            width: parent.width - x - (row.closable ? 32 : theme.spacing.sm)
            anchors.verticalCenter: parent.verticalCenter
            text: row.label
            elide: Text.ElideRight
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.status
        }
        MouseArea {
            id: press
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: row.clicked()
        }
        IconButton {
            visible: row.closable && hover.hovered
            anchors.right: parent.right
            anchors.rightMargin: theme.spacing.xs
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: 24; implicitHeight: 24
            iconSize: 11
            code: "close"
            color: hovered ? theme.colors.notchRaised : "transparent"
            onClicked: row.closeClicked()
        }
    }
}
