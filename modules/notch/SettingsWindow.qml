pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../ui"

// Settings as an ordinary window. What is in it is SettingsBody, which the
// Modern settings panel shows too.
FloatingWindow {
    id: shell
    required property var prefs
    required property var notifications
    property var weather: null
    property var meetings: null
    signal dismissed()
    readonly property bool focused: body.focused
    property alias page: body.page
    Theme { id: theme }

    title: "Eidos Settings"
    implicitWidth: 880
    implicitHeight: 640
    // One fixed size: with the smallest and largest the same, KDE offers no
    // resizing and no maximize button.
    minimumSize: Qt.size(880, 640)
    maximumSize: Qt.size(880, 640)
    color: theme.colors.notch
    onVisibleChanged: visible ? prefs.checkLockScreen() : dismissed()

    SettingsBody {
        id: body
        anchors.fill: parent
        prefs: shell.prefs
        notifications: shell.notifications
        weather: shell.weather
        meetings: shell.meetings
        onDismissed: shell.dismissed()
        Component.onCompleted: { const i = takeWanted(); if (i >= 0) page = i }
    }
}
