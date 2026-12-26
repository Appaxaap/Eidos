pragma ComponentBehavior: Bound

import QtQuick
import ".."

// A settings row: an icon, a name with a hint, and a switch at its end, or a
// box that drops down a list to pick from.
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
    // Many choices: [value, name, icon] each, in a list that drops down.
    property var menu: []
    property bool unfolded: false
    readonly property var chosen: menu.find(m => m[0] === value)
    signal toggled()
    signal picked(string value)
    width: parent.width
    // Long words wrap before the switch, and the row grows to fit them.
    readonly property real head: Math.max(64, optionText.implicitHeight + 20)
    height: head + (unfolded ? drop.height + 10 : 0)
    radius: 16
    color: rowMouse.containsMouse ? theme.colors.notchRaised : "transparent"
    MouseArea {
        id: rowMouse
        width: parent.width; height: optionRow.head
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { if (optionRow.menu.length) optionRow.unfolded = !optionRow.unfolded; else optionRow.toggled() }
    }
    Rectangle {
        x: 12
        y: (optionRow.head - height) / 2
        width: 42; height: 42; radius: 14
        color: theme.colors.notchRaised
        Glyph { anchors.centerIn: parent; code: optionRow.icon; size: 21; color: theme.colors.accent }
    }
    Column {
        id: optionText
        anchors.left: parent.left; anchors.leftMargin: 68
        anchors.right: optionRow.menu.length ? box.left : optionRow.choices.length ? optionChoice.left : optionToggle.left; anchors.rightMargin: 14
        y: (optionRow.head - height) / 2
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
        visible: !optionRow.choices.length && !optionRow.menu.length
        anchors.right: parent.right
        anchors.rightMargin: 16
        y: (optionRow.head - height) / 2
        checked: optionRow.checked
        onToggled: optionRow.toggled()
    }
    ChoiceToggle {
        id: optionChoice
        visible: optionRow.choices.length > 0
        anchors.right: parent.right
        anchors.rightMargin: 16
        y: (optionRow.head - height) / 2
        choices: optionRow.choices
        value: optionRow.value
        onPicked: value => optionRow.picked(value)
    }
    Rectangle {
        id: box
        visible: optionRow.menu.length > 0
        anchors.right: parent.right; anchors.rightMargin: 16
        y: (optionRow.head - height) / 2
        width: inBox.width + 26; height: 34; radius: 17
        color: theme.colors.notchRaised
        border.width: 1
        border.color: optionRow.unfolded ? theme.colors.accent : theme.colors.outlineVariant
        Row {
            id: inBox
            anchors.centerIn: parent
            spacing: 7
            Glyph { visible: code !== ""; anchors.verticalCenter: parent.verticalCenter; code: optionRow.chosen?.[2] ?? ""; size: 14; color: theme.colors.accent }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: optionRow.chosen?.[1] ?? ""; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: "expand_more"; size: 14; rotation: optionRow.unfolded ? 180 : 0; color: theme.colors.secondaryText; Behavior on rotation { NumberAnimation { duration: theme.animation.fast } } }
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: optionRow.unfolded = !optionRow.unfolded }
    }
    Rectangle {
        id: drop
        visible: optionRow.unfolded
        anchors.right: parent.right; anchors.rightMargin: 16
        y: optionRow.head
        width: Math.min(300, parent.width - 32)
        height: Math.min(optionRow.menu.length, 7.5) * 34 + 10
        radius: 16
        color: theme.colors.notchRaised
        border.width: 1; border.color: theme.colors.outlineVariant
        ListView {
            id: menuList
            anchors.fill: parent; anchors.margins: 5
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: optionRow.unfolded ? optionRow.menu : []
            FastWheel { flickable: menuList; step: 102 }
            Component.onCompleted: positionViewAtIndex(0, ListView.Beginning)
            onVisibleChanged: if (visible) positionViewAtIndex(Math.max(0, optionRow.menu.findIndex(m => m[0] === optionRow.value)), ListView.Center)
            delegate: Rectangle {
                id: line
                required property var modelData
                readonly property bool on: modelData[0] === optionRow.value
                width: menuList.width; height: 34; radius: 11
                color: on ? theme.colors.accent : lineMouse.containsMouse ? theme.colors.notchHover : "transparent"
                Glyph { visible: code !== ""; x: 11; anchors.verticalCenter: parent.verticalCenter; code: line.modelData[2] ?? ""; size: 15; color: line.on ? theme.colors.background : theme.colors.accent }
                StyledText { x: 36; width: parent.width - 46; elide: Text.ElideRight; anchors.verticalCenter: parent.verticalCenter; text: line.modelData[1]; color: line.on ? theme.colors.background : theme.colors.primaryText; font.pixelSize: theme.typography.status }
                MouseArea { id: lineMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { optionRow.picked(line.modelData[0]); optionRow.unfolded = false } }
            }
        }
    }
}
