import QtQuick
import ".."

// A settings row: an icon, a name with a hint, and a switch at its end.
Rectangle {
    id: optionRow
    Theme { id: theme; host: optionRow }
    property string icon: ""
    property string label: ""
    property string hint: ""
    property bool checked: false
    // More than on and off: a switch with a place for each of these.
    property var choices: []
    property string value: ""
    signal toggled()
    signal picked(string value)
    width: parent.width
    // Long words wrap before the switch, and the row grows to fit them.
    height: Math.max(64, optionText.implicitHeight + 20)
    radius: 16
    color: rowMouse.containsMouse ? theme.colors.notchRaised : "transparent"
    MouseArea {
        id: rowMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: optionRow.toggled()
    }
    Rectangle {
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 42; height: 42; radius: 14
        color: theme.colors.notchRaised
        Glyph { anchors.centerIn: parent; code: optionRow.icon; size: 21; color: theme.colors.accent }
    }
    Column {
        id: optionText
        anchors.left: parent.left; anchors.leftMargin: 68
        anchors.right: optionRow.choices.length ? optionChoice.left : optionToggle.left; anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        StyledText {
            width: parent.width
            wrapMode: Text.Wrap
            text: optionRow.label
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.body
        }
        StyledText {
            width: parent.width
            wrapMode: Text.Wrap
            visible: optionRow.hint.length > 0
            text: optionRow.hint
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.caption
        }
    }
    Toggle {
        id: optionToggle
        visible: !optionRow.choices.length
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        checked: optionRow.checked
        onToggled: optionRow.toggled()
    }
    ChoiceToggle {
        id: optionChoice
        visible: optionRow.choices.length > 0
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: parent.verticalCenter
        choices: optionRow.choices
        value: optionRow.value
        onPicked: value => optionRow.picked(value)
    }
}
