import QtQuick
import ".."

// One network or Bluetooth device. Forgetting needs a second click.
Rectangle {
    id: root
    required property string code
    required property string title
    property string subtitle: ""
    property bool connected: false
    property bool forgettable: false
    property bool confirming: false
    property string action: ""   // label of the button on the right, such as "Connect"
    signal activated()
    signal forgetRequested()
    signal actionRequested()
    Theme { id: theme; host: root }
    implicitHeight: 46
    radius: theme.radius.sm
    color: hover.hovered ? theme.colors.notchHover : connected ? theme.colors.notchRaised : "transparent"

    Behavior on color { ColorAnimation { duration: theme.animation.fast } }
    HoverHandler { id: hover; onHoveredChanged: if (!hovered) root.confirming = false }
    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.activated() }

    Glyph {
        id: icon
        anchors.left: parent.left; anchors.leftMargin: theme.spacing.md
        anchors.verticalCenter: parent.verticalCenter
        width: 20
        code: root.code
        size: 18
    }
    Column {
        anchors.left: icon.right; anchors.leftMargin: theme.spacing.md
        anchors.right: trailing.left; anchors.rightMargin: theme.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        StyledText { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: root.connected ? Font.DemiBold : Font.Normal }
        StyledText { width: parent.width; elide: Text.ElideRight; text: root.subtitle; visible: text.length > 0; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
    }
    Row {
        id: trailing
        anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        spacing: theme.spacing.xs
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.action.length > 0
            width: visible ? actionText.implicitWidth + 24 : 0
            height: 28
            radius: 14
            color: actionHover.hovered ? theme.colors.notchHover : theme.colors.notchRaised
            Behavior on color { ColorAnimation { duration: theme.animation.fast } }
            HoverHandler { id: actionHover }
            StyledText {
                id: actionText
                anchors.centerIn: parent
                text: root.action
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.label
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.actionRequested()
            }
        }
        Rectangle {
            id: forget
            anchors.verticalCenter: parent.verticalCenter
            visible: root.forgettable && hover.hovered
            width: visible ? (root.confirming ? 64 : 28) : 0
            height: 28
            radius: 14
            color: theme.colors.notchRaised
            Glyph { anchors.centerIn: parent; visible: !root.confirming; code: "delete"; size: 14 }
            StyledText { anchors.centerIn: parent; visible: root.confirming; text: "Forget?"; color: theme.colors.primaryText; font.pixelSize: theme.typography.label }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.confirming) root.forgetRequested()
                    root.confirming = !root.confirming
                }
            }
        }
    }
}
