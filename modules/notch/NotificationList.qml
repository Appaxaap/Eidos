pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// Pending notifications, newest first, each on its own card.
Item {
    id: root
    required property var service
    property bool fill: false   // a column of its own: use all the height given
    signal replyRequested(var notification)
    implicitHeight: service.count === 0 ? 56 : heading.height + view.anchors.topMargin + view.height
    Theme { id: theme }

    Rectangle {
        anchors.fill: parent
        visible: root.service.count === 0
        radius: theme.radius.lg
        color: root.fill ? "transparent" : theme.colors.notchRaised
        Row {
            anchors.centerIn: parent
            spacing: theme.spacing.sm
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: "notifications"; size: 16; color: theme.colors.secondaryText }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "All caught up"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
        }
    }

    Item {
        id: heading
        visible: root.service.count > 0
        x: theme.spacing.sm
        width: parent.width - x * 2
        height: 24
        StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Notifications · " + root.service.count; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.Bold }
        StyledText {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "Clear all"
            color: clearMouse.containsMouse ? theme.colors.primaryText : theme.colors.secondaryText
            font.pixelSize: theme.typography.caption
            MouseArea { id: clearMouse; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.service.clear() }
        }
    }

    ListView {
        id: view
        visible: root.service.count > 0
        anchors.top: heading.bottom
        anchors.topMargin: theme.spacing.sm
        width: parent.width
        // Under the buttons, three fit before it scrolls.
        height: root.fill ? root.height - heading.height - anchors.topMargin : Math.min(contentHeight, 196)
        spacing: theme.spacing.sm
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.service.list
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            Rise { target: row; order: row.index }
            width: view.width
            height: 60
            radius: theme.radius.md
            color: hover.hovered ? theme.colors.notchHover : theme.colors.notchRaised
            HoverHandler { id: hover }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: row.modelData.hasInlineReply ? root.replyRequested(row.modelData) : root.service.open(row.modelData) }

            NotificationIcon {
                id: icon
                x: theme.spacing.md
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 36; implicitHeight: 36
                color: theme.colors.notchHover
                notification: row.modelData
            }
            Column {
                anchors.left: icon.right; anchors.leftMargin: theme.spacing.md
                anchors.right: side.left; anchors.rightMargin: theme.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                StyledText { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.service.plain(row.modelData.summary || root.service.appName(row.modelData)); color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
                StyledText { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.service.plain(row.modelData.body) || root.service.appName(row.modelData); color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
            }
            Item {
                id: side
                anchors.right: parent.right; anchors.rightMargin: theme.spacing.md
                anchors.verticalCenter: parent.verticalCenter
                width: 34; height: 24
                StyledText { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; visible: !hover.hovered; text: root.service.time(row.modelData); color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                IconButton { anchors.right: parent.right; visible: hover.hovered; implicitWidth: 24; implicitHeight: 24; iconSize: 13; code: "close"; onClicked: root.service.dismiss(row.modelData) }
            }
        }
    }
}
