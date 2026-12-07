import QtQuick
import "../../ui"
import "../../ui/components"

// Pending notifications, newest first.
Rectangle {
    id: root
    required property var service
    signal replyRequested(var notification)
    implicitHeight: service.count === 0 ? 100 : header.height + view.height + theme.spacing.sm * 2
    radius: theme.radius.lg
    color: theme.colors.card
    border.width: 1
    border.color: theme.colors.border
    Theme { id: theme }

    Column {
        anchors.centerIn: parent
        visible: root.service.count === 0
        spacing: theme.spacing.sm
        Glyph { anchors.horizontalCenter: parent.horizontalCenter; code: "notifications"; size: 22; color: theme.colors.secondaryText }
        StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: "All caught up"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
    }

    Item {
        id: header
        visible: root.service.count > 0
        x: theme.spacing.md
        y: theme.spacing.sm
        width: parent.width - theme.spacing.md * 2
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
        anchors.top: header.bottom
        x: theme.spacing.xs
        width: parent.width - theme.spacing.xs * 2
        height: Math.min(contentHeight, 168)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: root.service.list
        delegate: Rectangle {
            id: row
            required property var modelData
            width: view.width
            height: 56
            radius: theme.radius.sm
            color: hover.hovered ? theme.colors.notchRaised : "transparent"
            HoverHandler { id: hover }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: row.modelData.hasInlineReply ? root.replyRequested(row.modelData) : root.service.open(row.modelData) }

            NotificationIcon {
                id: icon
                x: theme.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 36; implicitHeight: 36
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
                anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                width: 34; height: 24
                StyledText { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; visible: !hover.hovered; text: root.service.time(row.modelData); color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                IconButton { anchors.right: parent.right; visible: hover.hovered; implicitWidth: 24; implicitHeight: 24; iconSize: 13; code: "close"; onClicked: root.service.dismiss(row.modelData) }
            }
        }
    }
}
