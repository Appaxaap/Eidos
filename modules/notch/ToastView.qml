pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// A new notification, popping out of the notch: where it is from, who and
// what, then a reply box or buttons.
Item {
    id: root
    required property var service
    // Held on to while fading out, so the card doesn't go blank.
    property var shown: null
    readonly property var current: service.toast
    onCurrentChanged: {
        if (current) shown = current
        input.text = ""
    }
    // It may be built for a notification that is already waiting.
    Component.onCompleted: if (current) shown = current
    readonly property bool canReply: !!shown && shown.hasInlineReply
    readonly property var buttons: {
        if (!shown) return []
        const all = shown.actions
        const list = all.filter(a => a.identifier !== "default" && a.identifier !== "inline-reply" && a.text).slice(0, 2)
            .map(a => ({ label: a.text, run: () => { a.invoke(); root.service.hideToast() } }))
        const notification = shown
        if (!canReply && all.some(a => a.identifier === "default"))
            list.unshift({ label: "Open in " + service.appName(notification), main: true, run: () => root.service.open(notification) })
        // Saved screenshots and recordings put Dismiss first: Dismiss, Open file, Open folder.
        const savedFile = notification.appName === "Eidos" && all.some(a => a.identifier === "folder")
        const dismiss = { label: "Dismiss", run: () => root.service.dismiss(notification) }
        if (savedFile)
            list.unshift(dismiss)
        else if (!canReply)
            list.push(dismiss)
        return list
    }
    implicitHeight: column.implicitHeight
    Theme { id: theme; host: root }

    function send() {
        if (!current || !input.text.trim()) return
        const notification = current
        notification.sendInlineReply(input.text.trim())
        input.text = ""
        service.dismiss(notification)
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.current) root.service.open(root.current)
    }

    Column {
        id: column
        width: parent.width
        spacing: theme.spacing.md

        // App icon, app name and time; close on the right.
        Item {
            width: parent.width
            height: 24
            Image {
                id: appIcon
                anchors.verticalCenter: parent.verticalCenter
                width: 16; height: 16
                sourceSize: Qt.size(32, 32)
                visible: status === Image.Ready
                source: root.shown ? root.service.appIcon(root.shown) : ""
            }
            StyledText {
                anchors.left: appIcon.visible ? appIcon.right : parent.left
                anchors.leftMargin: appIcon.visible ? theme.spacing.sm : 0
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: root.shown ? root.service.appName(root.shown) + "  ·  " + root.service.time(root.shown) : ""
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
            IconButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 24; implicitHeight: 24
                iconSize: 13
                code: "close"
                onClicked: if (root.current) root.service.dismiss(root.current)
            }
        }

        Item {
            width: parent.width
            height: Math.max(picture.height, texts.height)
            NotificationIcon {
                id: picture
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 48; implicitHeight: 48
                radius: width / 2
                notification: root.shown
            }
            Column {
                id: texts
                anchors.left: picture.right; anchors.leftMargin: theme.spacing.md
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.shown ? root.service.plain(root.shown.summary) : ""; color: theme.colors.primaryText; font.pixelSize: theme.typography.bodyLarge; font.weight: Font.DemiBold }
                StyledText { width: parent.width; visible: text !== ""; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.shown ? root.service.plain(root.shown.body) : ""; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
            }
        }

        // Only for apps that accept a reply from the notification.
        Rectangle {
            visible: root.canReply
            width: parent.width
            height: 40
            radius: 20
            color: theme.colors.notchRaised
            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: input.forceActiveFocus() }
            TextInput {
                id: input
                anchors.left: parent.left; anchors.leftMargin: theme.spacing.lg
                anchors.right: sendButton.left; anchors.rightMargin: theme.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                color: theme.colors.primaryText
                font.family: Fonts.text
                font.pixelSize: theme.typography.status
                onActiveFocusChanged: if (activeFocus) root.service.replying = true
                onAccepted: root.send()
                Keys.onEscapePressed: { focus = false; root.service.hideToast() }
            }
            StyledText {
                anchors.left: input.left
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text === ""
                textFormat: Text.PlainText
                text: root.shown && root.shown.inlineReplyPlaceholder ? root.shown.inlineReplyPlaceholder : "Reply…"
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.status
            }
            IconButton {
                id: sendButton
                anchors.right: parent.right; anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                code: "arrow_upward"
                active: input.text.trim() !== ""
                onClicked: root.send()
            }
        }

        // Buttons share the width equally.
        Row {
            id: row
            visible: root.buttons.length > 0
            width: parent.width
            spacing: theme.spacing.sm
            Repeater {
                model: root.buttons
                Rectangle {
                    id: button
                    required property var modelData
                    width: (row.width - row.spacing * (root.buttons.length - 1)) / root.buttons.length
                    height: 34
                    radius: 17
                    color: modelData.main ? theme.colors.accent : mouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                    opacity: modelData.main && mouse.containsMouse ? 0.85 : 1
                    StyledText { anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - theme.spacing.lg); elide: Text.ElideRight; textFormat: Text.PlainText; text: button.modelData.label; color: button.modelData.main ? theme.colors.background : theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: button.modelData.run() }
                }
            }
        }
    }
}
