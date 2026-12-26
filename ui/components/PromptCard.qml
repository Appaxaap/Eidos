pragma ComponentBehavior: Bound

import QtQuick
import ".."

// A question under a network or device: a password, a code to compare, a PIN.
Rectangle {
    id: root
    property string message: ""
    property string code: ""       // shown large
    property bool input: false
    property bool secret: false    // hides what is typed, with an eye to show it
    property string placeholder: ""
    property string accept: ""     // button labels; empty hides the button
    property string cancel: "Cancel"
    property alias text: field.text
    property bool shown: false
    signal accepted()
    signal cancelled()
    function focusInput() { field.forceActiveFocus() }
    Theme { id: theme; host: root }
    implicitHeight: body.implicitHeight + theme.spacing.md * 2
    radius: theme.radius.md
    color: theme.colors.notchRaised

    opacity: 0
    Component.onCompleted: { opacity = 1; if (input) Qt.callLater(field.forceActiveFocus) }
    Behavior on opacity { NumberAnimation { duration: theme.animation.slow } }

    component Choice: Rectangle {
        id: choice
        property string label
        property bool main: false
        signal clicked()
        visible: label !== ""
        width: caption.implicitWidth + theme.spacing.xl * 2
        height: 30
        radius: 15
        color: main ? theme.colors.accent : choiceMouse.containsMouse ? theme.colors.outlineVariant : theme.colors.notchHover
        StyledText { id: caption; anchors.centerIn: parent; text: choice.label; color: choice.main ? theme.colors.background : theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
        MouseArea { id: choiceMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: choice.clicked() }
    }

    Column {
        id: body
        x: theme.spacing.md; y: theme.spacing.md
        width: parent.width - x * 2
        spacing: theme.spacing.sm
        StyledText { width: parent.width; visible: text !== ""; text: root.message; textFormat: Text.PlainText; wrapMode: Text.Wrap; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
        StyledText { width: parent.width; visible: text !== ""; text: root.code; textFormat: Text.PlainText; horizontalAlignment: Text.AlignHCenter; color: theme.colors.primaryText; font.pixelSize: 28; font.weight: Font.Black; font.letterSpacing: 4 }
        Rectangle {
            visible: root.input
            width: parent.width
            height: 36
            radius: theme.radius.sm
            color: theme.colors.notch
            TextInput {
                id: field
                x: theme.spacing.md
                width: parent.width - x - (eye.visible ? eye.width + theme.spacing.sm : theme.spacing.md)
                height: parent.height
                verticalAlignment: TextInput.AlignVCenter
                echoMode: root.secret && !root.shown ? TextInput.Password : TextInput.Normal
                font.family: Fonts.text
                font.pixelSize: theme.typography.body
                color: theme.colors.primaryText
                clip: true
                onAccepted: root.accepted()
                StyledText { anchors.fill: parent; verticalAlignment: Text.AlignVCenter; visible: field.text.length === 0; text: root.placeholder; color: theme.colors.secondaryText; font: field.font }
            }
            IconButton {
                id: eye
                visible: root.secret
                anchors.right: parent.right; anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 28; implicitHeight: 28
                iconSize: 13
                code: "visibility"
                active: root.shown
                onClicked: root.shown = !root.shown
            }
        }
        Row {
            anchors.right: parent.right
            spacing: theme.spacing.sm
            Choice { label: root.cancel; onClicked: root.cancelled() }
            Choice { label: root.accept; main: true; onClicked: root.accepted() }
        }
    }
}
