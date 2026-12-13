import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Effects

// The island design: the wallpaper, a big soft clock, and an island that does the rest.
// The island shows the lock, takes the password and opens it; pointed at, it
// holds the power buttons and battery.
// Offers the interface LockScreenUi expects from Plasma's MainBlock.
Item {
    id: panel

    property alias mainPasswordBox: field
    property bool showPassword: false
    property bool expanded: false
    property bool showClock: true
    property bool clock24: false   // set in Panel.qml by install-lockscreen.sh
    property bool passwordInputVisible: true
    property bool noPasswordUnlock: false
    property string userImage
    property string message
    property Component authenticationTypes
    property Component actions

    // How the wallpaper behind is drawn.
    readonly property bool softBackdrop: false

    signal passwordResult(string password)
    signal activity()
    signal dismissed()

    property bool checking: false
    property bool wrong: false
    property bool opened: false
    readonly property int length: field.text.length

    // Everything is drawn on a 1920x1080 canvas and scaled to the screen.
    readonly property real unit: Math.min(width / 1920, height / 1080)

    function startLogin() {
        const password = field.text;
        // Moving focus first works around QTBUG-55460 (quit with a focused TextField).
        island.forceActiveFocus();
        checking = true;
        passwordResult(password);
    }
    function shake() {
        checking = false;
        wrong = true;
        wrongTimer.restart();
        shakeAnimation.restart();
    }
    // The password was right: play this while LockScreenUi waits a moment to quit.
    function leave() {
        checking = false;
        wrong = false;
        opened = true;
        leaveAnimation.start();
    }
    Component.onCompleted: { field.forceActiveFocus(); arrive.start(); }

    Timer { id: wrongTimer; interval: 1100; onTriggered: panel.wrong = false }

    property date now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: panel.now = new Date() }
    // "hh" is only 12-hour when an am/pm marker is part of the same format.
    readonly property string time: Qt.formatTime(now, panel.clock24 ? "HH:mm" : "hh:mm ap").split(" ")[0]

    FontLoader { id: clockFont; source: "fonts/GoogleSansFlex.ttf" }

    // Only a shade at the very top, so the island reads on a bright sky.
    Rectangle {
        width: parent.width
        height: parent.height * 0.3
        gradient: Gradient {
            GradientStop { position: 0; color: "#40000000" }
            GradientStop { position: 1; color: "#00000000" }
        }
    }

    Item {
        id: stage
        width: 1920
        height: 1080
        anchors.centerIn: parent
        scale: panel.unit

        Item {
            id: face
            anchors.fill: parent
            // Above the middle, so it never covers what the wallpaper shows there.
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 270 - height / 2
                visible: panel.showClock
                text: panel.time
                color: "#F7F7F7"
                font {
                    family: clockFont.name
                    pixelSize: 300
                    letterSpacing: -6
                    features: ({ "case": 1, "tnum": 1 })
                    variableAxes: ({ "wght": 900, "ROND": 100, "opsz": 144 })
                }
                renderType: Text.CurveRendering
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#000000"
                    shadowOpacity: 0.28
                    shadowBlur: 1
                    blurMax: 48
                    shadowVerticalOffset: 8
                }
            }
        }

        Item {
            id: dock
            anchors.horizontalCenter: parent.horizontalCenter
            y: 40
            width: island.width
            height: island.height
            transform: Translate { id: offset }

            RectangularShadow {
                anchors.fill: island
                radius: island.radius
                blur: 40
                offset.y: 10
                color: "#59000000"
                scale: island.scale
            }

            Rectangle {
                id: island
                readonly property bool dots: panel.length > 0 && !panel.opened && !panel.wrong
                // Pointed at while nothing is typed: the power buttons and battery.
                readonly property bool menu: over.hovered && panel.length === 0 && !panel.checking
                    && !panel.wrong && !panel.opened && !panel.noPasswordUnlock
                width: panel.opened ? 56 : menu ? tools.width + 18
                    : dots ? Math.min(460, Math.max(110, panel.length * 22 + 48))
                    : panel.wrong ? 96 : 72
                height: panel.opened ? 56 : menu ? 64 : 46
                radius: height / 2
                color: "#000000"
                border.color: "#2EFFFFFF"    // its edge on a dark wallpaper
                scale: press.pressed ? 0.95 : 1
                Behavior on width { SpringAnimation { spring: 4.2; damping: 0.34; epsilon: 0.2 } }
                Behavior on height { SpringAnimation { spring: 4.2; damping: 0.34; epsilon: 0.2 } }
                Behavior on scale { NumberAnimation { duration: 120 } }
                HoverHandler { id: over }
                Accessible.role: Accessible.Button
                Accessible.name: "Unlock"
                Keys.onReturnPressed: panel.noPasswordUnlock ? Qt.quit() : panel.startLogin()

                MouseArea {
                    id: press
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (panel.noPasswordUnlock) Qt.quit();
                        else if (panel.length > 0) panel.startLogin();
                        else { panel.activity(); field.forceActiveFocus(); }
                    }
                }

                Item {
                    anchors.centerIn: parent
                    opacity: island.dots || island.menu ? 0 : 1
                    scale: island.dots || island.menu ? 0.4 : panel.opened ? 1.25 : 1
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }

                    // Always white: a wrong password only shakes, red looked like a fault.
                    LockMark {
                        anchors.centerIn: parent
                        visible: !finger.visible
                        open: panel.opened || panel.noPasswordUnlock
                    }
                    Glyph {
                        id: finger
                        anchors.centerIn: parent
                        visible: !panel.passwordInputVisible && !panel.opened && !panel.noPasswordUnlock
                        size: 19
                        code: "fingerprint"
                        color: "#FFFFFF"
                    }
                }

                // Only the number of characters is copied here, never the characters.
                ListModel { id: characters }
                // A deleted dot stays, marked "leaving", until it has shrunk away.
                function sync() {
                    // The field itself: panel.length may not have caught up yet.
                    const length = field.text.length;
                    let alive = 0;
                    for (let i = 0; i < characters.count; ++i)
                        if (!characters.get(i).leaving) ++alive;
                    for (; alive < length; ++alive)
                        characters.append({ kind: Math.floor(Math.random() * 10), leaving: false });
                    for (let i = characters.count - 1; alive > length; --i) {
                        if (characters.get(i).leaving) continue;
                        characters.setProperty(i, "leaving", true);
                        --alive;
                    }
                }

                Item {
                    anchors { fill: parent; leftMargin: 20; rightMargin: 20 }
                    clip: true
                    opacity: panel.opened || panel.wrong ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: 140 } }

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
                                property real lift: 0       // the wave while checking
                                width: 22 * presence
                                height: 22

                                ShapeDot {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: character.lift
                                    width: 16
                                    height: 16
                                    kind: character.kind
                                    morph: character.melt
                                    scale: character.pop * (1 - 0.2 * character.melt) * (character.leaving ? character.presence : 1)
                                    opacity: character.presence
                                    rotation: -70 * (1 - character.presence)
                                }

                                SequentialAnimation {
                                    running: panel.checking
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
                                onLeavingChanged: if (leaving) { enter.stop(); exit.start(); }
                            }
                        }
                    }
                }

                Item {
                    anchors.fill: parent
                    clip: true
                    opacity: island.menu ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    Row {
                        id: tools
                        anchors.centerIn: parent
                        spacing: 10
                        Loader {
                            anchors.verticalCenter: parent.verticalCenter
                            sourceComponent: panel.actions
                            // The same buttons as the other design, drawn as discs.
                            onLoaded: {
                                item.spacing = 8;
                                for (const button of item.children)
                                    if ("filled" in button) button.filled = true;
                            }
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: battery.visible
                            width: 1
                            height: 22
                            color: "#33FFFFFF"
                        }
                        BatteryLabel {
                            id: battery
                            anchors.verticalCenter: parent.verticalCenter
                            leftPadding: 6
                            rightPadding: 14
                        }
                    }
                }

                // Takes the keys; draws nothing.
                TextField {
                    id: field
                    width: 1
                    height: 1
                    opacity: 0
                    focus: true
                    text: PasswordSync.password
                    echoMode: TextInput.Password
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                    background: null
                    onTextChanged: {
                        if (text.length > 0) { panel.checking = false; panel.wrong = false; }
                        island.sync();
                    }
                    onAccepted: panel.startLogin()
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Escape) {
                            panel.dismissed();
                            event.accepted = true;
                        } else {
                            panel.activity();
                            event.accepted = false;
                        }
                    }
                }
            }
        }

        Text {
            id: note
            anchors.horizontalCenter: parent.horizontalCenter
            y: 116
            text: panel.opened ? "" : panel.message
            textFormat: Text.PlainText
            color: "#FFFFFF"
            style: Text.Raised
            styleColor: "#80000000"
            font { family: clockFont.name; pixelSize: 17; variableAxes: ({ "wght": 600, "ROND": 100 }) }
        }
        Loader {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 142
            sourceComponent: panel.authenticationTypes
            visible: item ? item.wanted && panel.expanded : false
        }
    }

    ParallelAnimation {
        id: arrive
        NumberAnimation { target: face; property: "scale"; from: 1.08; to: 1; duration: 700; easing.type: Easing.OutQuint }
        NumberAnimation { target: face; property: "opacity"; from: 0; to: 1; duration: 450 }
        NumberAnimation { target: dock; property: "y"; from: -60; to: 40; duration: 650; easing.type: Easing.OutBack }
    }
    SequentialAnimation {
        id: leaveAnimation
        PauseAnimation { duration: 220 }   // let the lock be seen opening
        ParallelAnimation {
            NumberAnimation { target: face; property: "scale"; to: 1.18; duration: 380; easing.type: Easing.InCubic }
            NumberAnimation { target: face; property: "opacity"; to: 0; duration: 380; easing.type: Easing.InCubic }
            NumberAnimation { target: dock; property: "y"; to: -90; duration: 380; easing.type: Easing.InBack }
        }
    }
    SequentialAnimation {
        id: shakeAnimation
        NumberAnimation { target: offset; property: "x"; to: -16; duration: 50 }
        NumberAnimation { target: offset; property: "x"; to: 14; duration: 90 }
        NumberAnimation { target: offset; property: "x"; to: -8; duration: 70 }
        NumberAnimation { target: offset; property: "x"; to: 0; duration: 60 }
    }

    // Plasma's clearPassword: empty the field and keep it in step with other screens.
    Binding {
        target: PasswordSync
        property: "password"
        value: field.text
    }

    Connections {
        target: root
        function onClearPassword() {
            field.forceActiveFocus();
            field.text = "";
            field.text = Qt.binding(() => PasswordSync.password);
        }
        function onNotificationRepeated() { shakeAnimation.restart(); }
    }
}
