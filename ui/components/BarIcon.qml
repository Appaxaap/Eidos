import QtQuick
import ".."

// An icon on the bar or the pill. Drawings fill their square differently, so
// each is sized to the same drawn height, and the item is only as wide as what
// is drawn: a row of these with one spacing has the same gap between them all.
// Nothing lights up behind it, under the pointer or while its panel is open.
Item {
    id: root
    required property string code
    property real zoom: 1
    readonly property alias hovered: mouse.containsMouse
    signal clicked()
    Theme { id: theme; host: root; zoom: root.zoom }

    // How much of its 24 x 24 square each drawing fills: width, height.
    readonly property var drawn: ({ terminal: [20, 16], notifications: [16, 20], notifications_off: [19, 20.2], network_wired: [22.6, 19.4],
        wifi: [22.8, 17], wifi_off: [22.8, 19], bluetooth: [11.8, 19.2], bluetooth_disabled: [18.9, 19.8],
        headphones: [18, 18], volume_up: [18, 16.6], volume_off: [19.2, 18.9] })[code] ?? [20, 20]
    // Even sizes all round, so the icon lands on whole pixels.
    function even(size: real): int { return Math.round(size / 2) * 2 }
    readonly property real tall: 14.4 * zoom
    readonly property int box: even(Math.min(24 * tall / drawn[1], 24 * tall * 1.28 / drawn[0]))
    implicitWidth: even(box * drawn[0] / 24)
    implicitHeight: even(28 * zoom)

    Glyph {
        anchors.centerIn: parent
        width: root.box; height: root.box
        code: root.code
        color: theme.colors.primaryText
        scale: mouse.pressed ? theme.animation.pressScale : 1
        Behavior on scale { NumberAnimation { duration: theme.animation.press } }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        anchors.leftMargin: -theme.z(7); anchors.rightMargin: -theme.z(7)   // about half the gap
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
