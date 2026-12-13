import QtQuick

// Split clock around the user's picture, date and password centred below.
// Offers the interface LockScreenUi expects from Plasma's MainBlock.
Item {
    id: panel

    property alias mainPasswordBox: pill.field
    property alias showPassword: pill.showPassword
    property bool expanded: false
    property bool showClock: true
    property bool clock24: false   // set in Panel.qml by install-lockscreen.sh
    property bool passwordInputVisible: true
    property bool noPasswordUnlock: false
    property string userImage
    property string message
    property Component authenticationTypes
    property Component actions

    signal passwordResult(string password)
    signal activity()
    signal dismissed()

    // Everything is drawn on a 1920x1080 canvas and scaled to the screen.
    readonly property real unit: Math.min(width / 1920, height / 1080)

    function startLogin() {
        const password = pill.field.text;
        // Moving focus first works around QTBUG-55460 (quit with a focused TextField).
        pill.focusAway();
        passwordResult(password);
    }
    function shake() { shakeAnimation.restart(); }
    Component.onCompleted: pill.field.forceActiveFocus()

    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: panel.now = new Date() }
    // "hh" is only 12-hour when an am/pm marker is part of the same format.
    readonly property var time: Qt.formatTime(now, panel.clock24 ? "HH:mm" : "hh:mm ap").split(" ")[0].split(":")

    FontLoader { id: clockFont; source: "fonts/GoogleSansFlex.ttf" }

    component Digits: Text {
        color: "#FFFFFF"
        font {
            family: clockFont.name
            pixelSize: 500
            variableAxes: ({ "wdth": 30, "wght": 700 })
        }
        renderType: Text.CurveRendering
    }

    Item {
        id: stage
        width: 1920
        height: 1080
        anchors.centerIn: parent
        scale: panel.unit

        // The picture is the exact centre; hours and minutes mirror each other around it.
        WavyPhoto {
            id: photo
            anchors.horizontalCenter: parent.horizontalCenter
            y: 450 - height / 2
            size: 310
            source: panel.userImage
        }
        Digits {
            anchors { right: photo.left; rightMargin: 64; verticalCenter: photo.verticalCenter }
            text: panel.time[0]
            visible: panel.showClock
        }
        Digits {
            anchors { left: photo.right; leftMargin: 64; verticalCenter: photo.verticalCenter }
            text: panel.time[1]
            visible: panel.showClock
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 700
            visible: panel.showClock
            text: (Qt.formatDate(panel.now, "dddd") + "  •  " + Qt.formatDate(panel.now, "d MMMM")).toUpperCase()
            color: "#99FFFFFF"
            font { family: clockFont.name; pixelSize: 22; letterSpacing: 6 }
        }

        Loader {
            id: media
            anchors.horizontalCenter: parent.horizontalCenter
            y: 44
            source: config.showMediaControls ? "MediaRow.qml" : ""
        }

        // Faded, not hidden, so the password field keeps focus and the first key is typed.
        Item {
            anchors.fill: parent
            opacity: panel.expanded ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 250 } }
            transform: Translate {
                y: panel.expanded ? 0 : 20
                Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
            }

            Item {
                id: entry
                y: 790
                width: parent.width
                height: 60
                transform: Translate { id: offset }
                SequentialAnimation {
                    id: shakeAnimation
                    NumberAnimation { target: offset; property: "x"; to: -14; duration: 50 }
                    NumberAnimation { target: offset; property: "x"; to: 14; duration: 90 }
                    NumberAnimation { target: offset; property: "x"; to: -7; duration: 70 }
                    NumberAnimation { target: offset; property: "x"; to: 0; duration: 50 }
                }

                PasswordPill {
                    id: pill
                    anchors.horizontalCenter: parent.horizontalCenter
                    // Transparent rather than invisible so it can hold focus.
                    opacity: panel.passwordInputVisible && !panel.noPasswordUnlock ? 1 : 0
                    onSubmitted: panel.startLogin()
                    onActivity: panel.activity()
                    onDismissed: panel.dismissed()
                }
                CircleButton {
                    anchors.centerIn: parent
                    size: 56
                    visible: panel.noPasswordUnlock
                    onVisibleChanged: if (visible) forceActiveFocus()
                    code: "lock_open"
                    highlighted: true
                    label: "Unlock"
                    onClicked: Qt.quit()
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 874
                text: panel.message
                textFormat: Text.PlainText
                color: "#FF9AA8"
                font { family: "Noto Sans"; pixelSize: 15 }
            }
            Loader {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 908
                sourceComponent: panel.authenticationTypes
                visible: item ? item.wanted : false
            }
            Loader {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 44 }
                enabled: panel.expanded
                sourceComponent: panel.actions
            }
        }

        BatteryLabel {
            anchors { right: parent.right; rightMargin: 48; bottom: parent.bottom; bottomMargin: 56 }
        }
    }

    // Plasma's clearPassword: empty the field and keep it in step with other screens.
    Binding {
        target: PasswordSync
        property: "password"
        value: pill.field.text
    }

    Connections {
        target: root
        function onClearPassword() {
            pill.field.forceActiveFocus();
            pill.field.text = "";
            pill.field.text = Qt.binding(() => PasswordSync.password);
        }
        function onNotificationRepeated() { panel.shake(); }
    }
}
