pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../ui"
import "../../ui/components"

// Modern settings: a panel that opens out of the notch. Search on top, then a
// tile for each section; a tile opens that section. The sections themselves
// are SettingsBody, the same as in the Settings window, so both always offer
// exactly the same settings.
FocusScope {
    id: root
    required property var prefs
    required property var notifications
    property var weather: null
    property var meetings: null
    property bool panelOpen: false
    signal dismissed()
    property int category: -1
    property string query: ""
    readonly property bool searching: query.trim() !== ""
    readonly property var v: prefs.values
    readonly property var pages: body.pages
    readonly property bool homeShown: !searching && category < 0
    readonly property int columns: 4
    // The panel grows and shrinks with what it shows; a long section scrolls.
    readonly property int maxBody: 600
    readonly property int bodyHeight: Math.max(120, Math.min(body.contentHeight, maxBody))
    readonly property int homeHeight: bar.height + theme.spacing.md + Math.ceil(pages.length / columns) * 92 - 8
    readonly property int pageHeight: bar.height + theme.spacing.md + (searching ? 0 : 40) + bodyHeight
    implicitHeight: homeShown ? homeHeight : pageHeight
    Theme { id: theme; host: root }

    function reset() { category = -1; field.text = ""; field.forceActiveFocus(); prefs.checkLockScreen(); const i = body.takeWanted(); if (i >= 0) open(i) }
    // Where it was, and back there: see stepAside in Notch.
    function spot() { return { category: category, y: body.scrolled } }
    function goTo(place) { if (place.category >= 0) { open(place.category); body.scrollTo(place.y) } }
    function open(index) {
        category = index
        body.page = index
        body.toTop()
    }
    onSearchingChanged: body.toTop()

    function status(title) { return body.tileStatus(title) }

    // ---- search ----
    Rectangle {
        id: bar
        width: parent.width; height: 42; radius: 21
        color: theme.colors.card
        Glyph { x: 14; anchors.verticalCenter: parent.verticalCenter; code: "search"; size: 17; color: theme.colors.secondaryText }
        TextInput {
            id: field
            x: 42; width: parent.width - 60
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.status
            font.family: Fonts.text
            selectionColor: theme.colors.accent
            onTextChanged: root.query = text
            Keys.onEscapePressed: { if (text !== "") text = ""; else if (root.category >= 0) root.category = -1; else root.dismissed() }
            StyledText { visible: field.text === "" && !field.activeFocus; text: "Search settings"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
        }
    }

    // ---- section tiles ----
    Grid {
        visible: opacity > 0
        opacity: root.homeShown ? 1 : 0
        x: root.homeShown ? 0 : -36
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        y: bar.height + theme.spacing.md
        width: parent.width
        columns: root.columns
        spacing: 8
        Repeater {
            model: root.pages
            Rectangle {
                id: tile
                required property var modelData
                required property int index
                width: (root.width - 8 * (root.columns - 1)) / root.columns; height: 84; radius: 18
                color: tileMouse.containsMouse ? theme.colors.notchHover : theme.colors.card
                scale: tileMouse.pressed ? 0.95 : tileMouse.containsMouse ? 1.04 : 1
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: 140 } }
                opacity: 0
                function enter() { tileIn.restart() }
                SequentialAnimation {
                    id: tileIn
                    running: true
                    PropertyAction { target: tile; property: "opacity"; value: 0 }
                    PauseAnimation { duration: 30 + tile.index * 22 }
                    NumberAnimation { target: tile; property: "opacity"; to: 1; duration: 240; easing.type: Easing.OutCubic }
                }
                Connections { target: root; function onHomeShownChanged() { if (root.homeShown) tile.enter() } }
                Column {
                    anchors.centerIn: parent
                    spacing: 4
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; code: tile.modelData.icon; size: 20; color: theme.colors.accent; scale: tileMouse.containsMouse ? 1.15 : 1; Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } } }
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; width: tile.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: tile.modelData.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                    StyledText { visible: text !== ""; anchors.horizontalCenter: parent.horizontalCenter; width: tile.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.status(tile.modelData.title); color: theme.colors.secondaryText; font.pixelSize: 10 }
                }
                MouseArea { id: tileMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.open(tile.index) }
            }
        }
    }

    // ---- a section, or search results: the same as the Settings window ----
    Item {
        visible: opacity > 0
        opacity: root.homeShown ? 0 : 1
        x: root.homeShown ? 36 : 0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        y: bar.height + theme.spacing.md
        width: parent.width
        height: parent.height - y

        Row {
            id: head
            visible: !root.searching
            height: 30
            spacing: 8
            Rectangle {
                width: 30; height: 30; radius: 15
                color: backMouse.containsMouse ? theme.colors.notchHover : theme.colors.card
                Glyph { anchors.centerIn: parent; code: "arrow_back"; size: 16; color: theme.colors.primaryText }
                MouseArea { id: backMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.category = -1 }
            }
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                code: root.category >= 0 ? root.pages[root.category].icon : "settings"
                size: 18
                color: theme.colors.accent
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.category >= 0 ? root.pages[root.category].title : ""
                color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.DemiBold
            }
        }

        SettingsBody {
            id: body
            embedded: true
            y: root.searching ? 0 : head.height + 10
            width: parent.width
            height: root.bodyHeight
            prefs: root.prefs
            notifications: root.notifications
            weather: root.weather
            meetings: root.meetings
            query: root.query
            onDismissed: root.dismissed()
        }
    }
}
