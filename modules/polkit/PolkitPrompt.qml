import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../ui"
import "../../ui/components"

// The box that asks for your password when a program needs more rights.
// `flow` is one request from the polkit agent (see Polkit.qml).
PanelWindow {
    id: window
    required property var flow
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eidos-polkit"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    color: "transparent"

    Theme { id: theme }

    property bool failed: false
    readonly property bool waiting: !(flow && flow.isResponseRequired)
    readonly property string problem: flow && flow.supplementaryIsError && flow.supplementaryMessage !== "" ? flow.supplementaryMessage
        : failed ? "That password did not work. Try again." : ""
    // "Password: " becomes "Password".
    readonly property string prompt: flow && flow.inputPrompt !== "" ? flow.inputPrompt.replace(/:\s*$/, "") : "Password"

    function submit() {
        if (waiting || field.text === "") return
        failed = false
        flow.submit(field.text)
        field.text = ""
    }
    function cancel() { if (flow) flow.cancelAuthenticationRequest() }

    Connections {
        target: window.flow
        function onAuthenticationFailed() { window.failed = true; shake.restart() }
        function onIsResponseRequiredChanged() { if (window.flow.isResponseRequired) field.forceActiveFocus() }
    }
    Component.onCompleted: Qt.callLater(() => field.forceActiveFocus())

    // Dims the screen so it is clear that nothing else will take keys.
    Rectangle {
        anchors.fill: parent
        color: "#99000000"
        opacity: 0
        Component.onCompleted: opacity = 1
        Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 400
        height: content.implicitHeight + 56
        radius: 28
        color: theme.colors.notch
        border.width: 1
        border.color: theme.colors.border
        opacity: 0
        scale: 0.96
        Component.onCompleted: { opacity = 1; scale = 1 }
        Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
        Behavior on scale { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }

        SequentialAnimation {
            id: shake
            PropertyAnimation { target: card; property: "anchors.horizontalCenterOffset"; to: -10; duration: 50 }
            PropertyAnimation { target: card; property: "anchors.horizontalCenterOffset"; to: 10; duration: 80 }
            PropertyAnimation { target: card; property: "anchors.horizontalCenterOffset"; to: -6; duration: 70 }
            PropertyAnimation { target: card; property: "anchors.horizontalCenterOffset"; to: 0; duration: 50 }
        }

        Column {
            id: content
            x: 28; y: 28
            width: parent.width - 56
            spacing: theme.spacing.md

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 56; height: 56; radius: 28
                color: theme.colors.notchRaised
                Glyph { anchors.centerIn: parent; code: "lock"; size: 26; color: Accent.color }
            }
            StyledText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: "Authentication required"
                color: theme.colors.primaryText
                font.pixelSize: 18
                font.weight: Font.Bold
            }
            StyledText {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 4
                elide: Text.ElideRight
                text: window.flow ? window.flow.message : ""
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.body
            }

            Rectangle {
                width: parent.width
                height: 46
                radius: 23
                color: theme.colors.notchRaised
                border.width: field.activeFocus ? 1 : 0
                border.color: Accent.color
                opacity: window.waiting ? 0.5 : 1
                TextInput {
                    id: field
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    enabled: !window.waiting
                    echoMode: window.flow && window.flow.responseVisible ? TextInput.Normal : TextInput.Password
                    passwordCharacter: "•"
                    color: theme.colors.primaryText
                    font.family: Fonts.text
                    font.pixelSize: theme.typography.bodyLarge
                    onTextChanged: window.failed = false
                    Keys.onReturnPressed: window.submit()
                    Keys.onEnterPressed: window.submit()
                    Keys.onEscapePressed: window.cancel()
                    StyledText {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: field.text.length === 0
                        text: window.waiting ? "Checking…" : window.prompt
                        color: theme.colors.secondaryText
                        font: field.font
                    }
                }
            }
            StyledText {
                width: parent.width
                height: visible ? implicitHeight : 0
                visible: window.problem !== ""
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: window.problem
                color: "#E5736A"
                font.pixelSize: theme.typography.status
            }

            Row {
                width: parent.width
                spacing: theme.spacing.sm
                Rectangle {
                    width: (parent.width - parent.spacing) / 2
                    height: 44; radius: 22
                    color: cancelMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                    StyledText { anchors.centerIn: parent; text: "Cancel"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.Medium }
                    MouseArea { id: cancelMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.cancel() }
                }
                Rectangle {
                    width: (parent.width - parent.spacing) / 2
                    height: 44; radius: 22
                    color: okMouse.containsMouse ? Qt.lighter(Accent.color, 1.15) : Accent.color
                    opacity: window.waiting || field.text === "" ? 0.5 : 1
                    StyledText { anchors.centerIn: parent; text: "Authenticate"; color: "black"; font.pixelSize: theme.typography.body; font.weight: Font.Medium }
                    MouseArea { id: okMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.submit() }
                }
            }
        }
    }
}
