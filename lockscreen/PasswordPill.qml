import QtQuick
import QtQuick.Controls.Basic

// Password pill that widens as you type; each character pops in as a shape.
Rectangle {
    id: pill

    property alias field: field
    property bool showPassword: false
    readonly property bool typing: field.text.length > 0

    signal submitted()
    signal activity()
    signal dismissed()

    implicitWidth: typing ? 380 : 300
    implicitHeight: 60
    radius: height / 2
    color: "#1AFFFFFF"
    border.color: field.activeFocus ? "#38FFFFFF" : "#1AFFFFFF"
    Behavior on implicitWidth { NumberAnimation { duration: 450; easing.type: Easing.OutQuint } }

    function focusAway() { unlock.forceActiveFocus() }

    // Only the number of characters is copied here, never the characters.
    ListModel { id: characters }
    // A deleted dot stays, marked "leaving", until it has shrunk away.
    function sync() {
        let alive = 0;
        for (let i = 0; i < characters.count; ++i)
            if (!characters.get(i).leaving) ++alive;
        for (; alive < field.text.length; ++alive)
            characters.append({ kind: Math.floor(Math.random() * 10), leaving: false });
        for (let i = characters.count - 1; alive > field.text.length; --i) {
            if (characters.get(i).leaving) continue;
            characters.setProperty(i, "leaving", true);
            --alive;
        }
        if (!typing) showPassword = false;
    }

    CircleButton {
        id: reveal
        anchors { left: parent.left; leftMargin: 9; verticalCenter: parent.verticalCenter }
        size: 42
        code: pill.showPassword ? "visibility" : "lock"
        label: "Show password"
        onClicked: { pill.showPassword = !pill.showPassword; field.forceActiveFocus(); }
    }

    // Takes the keys. Its own text is invisible unless "show password" is on.
    TextField {
        id: field
        anchors { left: reveal.right; right: unlock.left; top: parent.top; bottom: parent.bottom; margins: 6 }
        focus: true
        text: PasswordSync.password
        echoMode: pill.showPassword ? TextInput.Normal : TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
        color: pill.showPassword ? "#FFFFFF" : "transparent"
        selectionColor: pill.showPassword ? "#66FFFFFF" : "transparent"
        selectedTextColor: color
        horizontalAlignment: TextInput.AlignHCenter
        verticalAlignment: TextInput.AlignVCenter
        font { family: "Noto Sans"; pixelSize: 17 }
        cursorDelegate: Item {}
        background: null
        onTextChanged: pill.sync()
        onAccepted: pill.submitted()
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                pill.dismissed();
                event.accepted = true;
            } else {
                pill.activity();
                event.accepted = false;
            }
        }
    }

    Text {
        anchors.centerIn: parent
        text: "Enter your password"
        color: "#80FFFFFF"
        font { family: "Noto Sans"; pixelSize: 15 }
        opacity: pill.typing ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }

    Item {
        anchors.fill: field
        clip: true
        opacity: pill.showPassword ? 0 : 1

        // Centred; once too long, the newest end stays in view. Slot widths
        // animate, so the row glides instead of jumping.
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
                    width: 20 * presence
                    height: 20

                    ShapeDot {
                        anchors.centerIn: parent
                        width: 17
                        height: 17
                        kind: character.kind
                        morph: character.melt
                        scale: character.pop * (1 - 0.22 * character.melt) * (character.leaving ? character.presence : 1)
                        opacity: character.presence
                        rotation: -70 * (1 - character.presence)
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

    Rectangle {
        id: unlock
        anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
        width: 42
        height: 42
        radius: 21
        color: pill.typing ? "#FFFFFF" : "#1AFFFFFF"
        scale: press.pressed ? 0.9 : (press.containsMouse && pill.typing ? 1.08 : 1)
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: "Unlock"
        Keys.onReturnPressed: pill.submitted()
        Keys.onEnterPressed: pill.submitted()
        Behavior on color { ColorAnimation { duration: 200 } }
        Behavior on scale { NumberAnimation { duration: 150 } }

        Glyph {
            anchors.centerIn: parent
            code: "arrow_forward"
            size: 20
            color: pill.typing ? "#000000" : "#FFFFFF"
        }
        MouseArea {
            id: press
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.submitted()
        }
    }
}
