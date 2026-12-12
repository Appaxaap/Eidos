pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../../ui"
import "../../ui/components"
import "../../lockscreen" as Lock

// The box that asks for your password when a program needs more rights.
// `flow` is one request from the polkit agent (see Polkit.qml). It moves like
// the lock screen: it grows out of a small pill, typed characters pop in as
// shapes and melt into dots, they hop while the password is checked, a wrong
// one shakes the box, and the padlock opens before it goes.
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
    property bool expanded: false   // the pill has grown into the box
    property bool leaving: false
    property bool unlocked: false   // the padlock is open
    property string shownMessage: ""
    readonly property bool waiting: !leaving && !(flow && flow.isResponseRequired)
    readonly property bool plain: !!(flow && flow.responseVisible)   // a name, not a password
    readonly property string problem: flow && flow.supplementaryIsError && flow.supplementaryMessage !== "" ? flow.supplementaryMessage
        : failed ? "That password did not work. Try again." : ""
    // "Password: " becomes "Password".
    readonly property string prompt: flow && flow.inputPrompt !== "" ? flow.inputPrompt.replace(/:\s*$/, "") : "Password"

    function submit() {
        if (waiting || leaving || field.text === "") return
        failed = false
        flow.submit(field.text)   // the dots stay while it is checked
    }
    function cancel() { if (flow && !leaving) flow.cancelAuthenticationRequest() }
    function leave(ok) {
        if (leaving) return
        leaving = true
        unlocked = ok
        goAway.restart()
    }
    function wrong() {
        failed = true
        field.text = ""
        shake.restart()
        field.forceActiveFocus()
    }

    onFlowChanged: {
        if (flow) {
            shownMessage = flow.message
            if (leaving) { leaving = false; unlocked = false; goAway.stop(); face.opacity = 1; face.scale = 1; dock.y = 0 }
        } else leave(false)   // the request is over
    }
    Connections {
        target: window.flow
        function onAuthenticationFailed() { window.wrong() }
        function onAuthenticationSucceeded() { window.leave(true) }
        function onAuthenticationRequestCancelled() { window.leave(false) }
        function onIsResponseRequiredChanged() {
            if (window.flow.isResponseRequired) {
                if (field.text !== "") field.text = ""   // a new question
                field.forceActiveFocus()
            }
        }
    }
    Component.onCompleted: {
        if (flow) shownMessage = flow.message
        arrive.start()
        Qt.callLater(() => field.forceActiveFocus())
    }

    // Dims the screen so it is clear that nothing else will take keys.
    Rectangle {
        anchors.fill: parent
        color: "#99000000"
        opacity: window.leaving ? 0 : window.expanded || arrive.running ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 450 } }
    }

    Item {
        id: face
        anchors.fill: parent

        Item {
            id: dock
            width: card.width
            height: card.height
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            transform: Translate { id: offset }

            RectangularShadow {
                anchors.fill: card
                radius: card.radius
                blur: 40
                offset.y: 10
                color: "#59000000"
            }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: window.expanded ? 400 : 72
                height: window.expanded ? content.implicitHeight + 56 : 46
                radius: window.expanded ? 28 : height / 2
                color: theme.colors.notch
                border.width: 1
                border.color: "#2EFFFFFF"   // its edge on a dark wallpaper
                clip: true
                Behavior on width { SpringAnimation { spring: 3.4; damping: 0.42; epsilon: 0.2 } }
                Behavior on height { SpringAnimation { spring: 3.4; damping: 0.42; epsilon: 0.2 } }
                Behavior on radius { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

                // The pill, before it opens.
                Lock.LockMark {
                    color: theme.colors.primaryText
                    anchors.centerIn: parent
                    opacity: window.expanded ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                }

                Column {
                    id: content
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 28
                    width: 344
                    spacing: theme.spacing.md
                    // It appears once the box is wide enough to hold it.
                    opacity: card.width > 300 && !(window.leaving && !window.unlocked) ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 220 } }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 56; height: 56; radius: 28
                        color: theme.colors.notchRaised
                        Lock.LockMark {
                            color: theme.colors.primaryText
                            anchors.centerIn: parent
                            scale: 1.3
                            open: window.unlocked
                        }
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
                        text: window.shownMessage
                        color: theme.colors.secondaryText
                        font.pixelSize: theme.typography.body
                    }

                    // The field: the real input is hidden, only its length is drawn.
                    Rectangle {
                        id: pill
                        width: parent.width
                        height: 46
                        radius: 23
                        color: theme.colors.notchRaised
                        border.width: field.activeFocus ? 1 : 0
                        border.color: Accent.color

                        ListModel { id: characters }
                        // A deleted dot stays, marked "leaving", until it has shrunk away.
                        function sync() {
                            const length = field.text.length
                            let alive = 0
                            for (let i = 0; i < characters.count; ++i)
                                if (!characters.get(i).leaving) ++alive
                            for (; alive < length; ++alive)
                                characters.append({ kind: Math.floor(Math.random() * 10), leaving: false })
                            for (let i = characters.count - 1; alive > length; --i) {
                                if (characters.get(i).leaving) continue
                                characters.setProperty(i, "leaving", true)
                                --alive
                            }
                        }

                        TextInput {
                            id: field
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            anchors.rightMargin: 20
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            readOnly: window.waiting
                            echoMode: window.plain ? TextInput.Normal : TextInput.Password
                            // Passwords are shown as shapes below; a name is shown as typed.
                            opacity: window.plain ? 1 : 0
                            color: theme.colors.primaryText
                            font.family: Fonts.text
                            font.pixelSize: theme.typography.bodyLarge
                            onTextChanged: { window.failed = false; pill.sync() }
                            Keys.onReturnPressed: window.submit()
                            Keys.onEnterPressed: window.submit()
                            Keys.onEscapePressed: window.cancel()
                        }
                        StyledText {
                            anchors.centerIn: parent
                            text: window.prompt
                            color: theme.colors.secondaryText
                            font.pixelSize: theme.typography.bodyLarge
                            opacity: field.text.length === 0 ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 140 } }
                        }

                        Item {
                            anchors { fill: parent; leftMargin: 20; rightMargin: 20 }
                            clip: true
                            visible: !window.plain
                            // Centred; once too long, the newest end stays in view.
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                x: width <= parent.width ? (parent.width - width) / 2 : parent.width - width
                                Repeater {
                                    model: characters
                                    delegate: Item {
                                        id: character
                                        required property int index
                                        required property int kind
                                        required property bool leaving
                                        property real presence: 0   // room taken in the row
                                        property real pop: 0        // size, with a gentle bounce
                                        property real melt: 0       // shape to circle
                                        property real lift: 0       // the hop while checking
                                        width: 22 * presence
                                        height: 22

                                        Lock.ShapeDot {
                                            anchors.centerIn: parent
                                            anchors.verticalCenterOffset: character.lift
                                            width: 16
                                            height: 16
                                            fillColor: theme.colors.primaryText
                                            kind: character.kind
                                            morph: character.melt
                                            scale: character.pop * (1 - 0.2 * character.melt) * (character.leaving ? character.presence : 1)
                                            opacity: character.presence
                                            rotation: -70 * (1 - character.presence)
                                        }
                                        SequentialAnimation {
                                            running: window.waiting
                                            onRunningChanged: if (!running) character.lift = 0
                                            PauseAnimation { duration: Math.max(0, character.index % 12) * 60 }   // -1 once removed
                                            SequentialAnimation {
                                                loops: Animation.Infinite
                                                NumberAnimation { target: character; property: "lift"; to: -6; duration: 220; easing.type: Easing.OutSine }
                                                NumberAnimation { target: character; property: "lift"; to: 0; duration: 260; easing.type: Easing.InSine }
                                                PauseAnimation { duration: 240 }
                                            }
                                        }
                                        ParallelAnimation {
                                            id: enter
                                            running: true
                                            NumberAnimation { target: character; property: "presence"; to: 1; duration: 380; easing.type: Easing.OutQuint }
                                            NumberAnimation { target: character; property: "pop"; to: 1; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.7 }
                                            SequentialAnimation {
                                                PauseAnimation { duration: 280 }
                                                NumberAnimation { target: character; property: "melt"; to: 1; duration: 450; easing.type: Easing.InOutSine }
                                            }
                                        }
                                        NumberAnimation {
                                            id: exit
                                            target: character; property: "presence"; to: 0; duration: 300; easing.type: Easing.InOutCubic
                                            onFinished: characters.remove(character.index)
                                        }
                                        onLeavingChanged: if (leaving) { enter.stop(); exit.start() }
                                    }
                                }
                            }
                        }
                    }
                    // Never red: like the lock screen, a wrong password only shakes.
                    StyledText {
                        width: parent.width
                        height: window.problem !== "" ? contentHeight : 0
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: window.problem
                        color: theme.colors.primaryText
                        font.pixelSize: theme.typography.status
                        opacity: window.problem !== "" ? 0.8 : 0
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                    }

                    Row {
                        width: parent.width
                        spacing: theme.spacing.sm
                        Rectangle {
                            width: (parent.width - parent.spacing) / 2
                            height: 44; radius: 22
                            color: cancelMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                            scale: cancelMouse.pressed ? 0.95 : 1
                            Behavior on scale { NumberAnimation { duration: 120 } }
                            Behavior on color { ColorAnimation { duration: 150 } }
                            StyledText { anchors.centerIn: parent; text: "Cancel"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.Medium }
                            MouseArea { id: cancelMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.cancel() }
                        }
                        Rectangle {
                            width: (parent.width - parent.spacing) / 2
                            height: 44; radius: 22
                            color: okMouse.containsMouse ? Qt.lighter(Accent.color, 1.15) : Accent.color
                            opacity: window.waiting || field.text === "" ? 0.5 : 1
                            scale: okMouse.pressed ? 0.95 : 1
                            Behavior on scale { NumberAnimation { duration: 120 } }
                            Behavior on opacity { NumberAnimation { duration: 150 } }
                            StyledText { anchors.centerIn: parent; text: "Authenticate"; color: "black"; font.pixelSize: theme.typography.body; font.weight: Font.Medium }
                            MouseArea { id: okMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.submit() }
                        }
                    }
                }
            }
        }
    }

    ParallelAnimation {
        id: arrive
        NumberAnimation { target: face; property: "scale"; from: 1.08; to: 1; duration: 700; easing.type: Easing.OutQuint }
        NumberAnimation { target: face; property: "opacity"; from: 0; to: 1; duration: 450 }
        NumberAnimation { target: dock; property: "y"; from: -60; to: 0; duration: 650; easing.type: Easing.OutBack }
        SequentialAnimation {
            PauseAnimation { duration: 180 }   // the pill is seen first
            ScriptAction { script: window.expanded = true }
        }
    }
    SequentialAnimation {
        id: goAway
        PauseAnimation { duration: window.unlocked ? 320 : 0 }   // let the padlock be seen opening
        ParallelAnimation {
            NumberAnimation { target: face; property: "scale"; to: 1.18; duration: 380; easing.type: Easing.InCubic }
            NumberAnimation { target: face; property: "opacity"; to: 0; duration: 380; easing.type: Easing.InCubic }
            NumberAnimation { target: dock; property: "y"; to: -90; duration: 380; easing.type: Easing.InBack }
        }
    }
    SequentialAnimation {
        id: shake
        NumberAnimation { target: offset; property: "x"; to: -16; duration: 50 }
        NumberAnimation { target: offset; property: "x"; to: 14; duration: 90 }
        NumberAnimation { target: offset; property: "x"; to: -8; duration: 70 }
        NumberAnimation { target: offset; property: "x"; to: 0; duration: 60 }
    }
}
