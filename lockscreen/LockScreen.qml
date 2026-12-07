/*
    Eidos lock screen, based on the Plasma lock screen.
    SPDX-FileCopyrightText: 2014 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
    SPDX-License-Identifier: GPL-2.0-or-later
*/
import QtQuick

Item {
    id: root
    property bool debug: false
    // scripts/lockscreen-preview.sh turns this on: power buttons do nothing, Esc closes.
    readonly property bool preview: false
    property string notification
    signal clearPassword()
    signal notificationRepeated()

    // kscreenlocker looks for this property
    property bool viewVisible: false

    LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    implicitWidth: 800
    implicitHeight: 600

    LockScreenUi {
        anchors.fill: parent
    }
}
