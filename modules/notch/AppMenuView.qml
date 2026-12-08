import QtQuick
import "../../ui"
import "../../ui/components"
import "../../services"

// Right-click on the front app's icon: what a panel's task menu would offer.
Column {
    id: root
    required property var apps   // services/ActiveApp
    readonly property var target: apps.target
    readonly property var actions: target.actions
    // Apps that name their own "New Window" are opened that way.
    readonly property var ownNew: actions.find(a => /^new window$/i.test(a.name)) ?? null
    signal dismissed()
    spacing: 2
    Theme { id: theme }

    StyledText {
        x: theme.spacing.sm
        width: parent.width - x * 2
        bottomPadding: theme.spacing.xs
        text: root.target.name
        elide: Text.ElideRight
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.caption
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
        signal clicked()
        width: parent ? parent.width : 0
        height: 32
        radius: theme.radius.sm
        color: mouse.containsMouse ? theme.colors.notchHover : "transparent"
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
            width: parent.width - x - theme.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            text: row.label
            elide: Text.ElideRight
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.status
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.clicked()
        }
    }
}
