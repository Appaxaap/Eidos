import QtQuick
import "../../ui"

// Edit mode on and off. Off it is only a dot; a click grows it into a switch,
// and then the knob slides over. Off again it all goes back into the dot.
Item {
    id: root
    property bool on: false
    property real lean: 0            // how far to the right it is once open
    signal toggled()
    implicitWidth: 30
    implicitHeight: 16
    Theme { id: theme; host: root }
    property real t: on ? 1 : 0
    Behavior on t { enabled: !Motion.reduced; NumberAnimation { duration: 460; easing.type: Easing.InOutQuad } }
    readonly property real grown: Math.min(1, t / 0.5)
    readonly property real slid: Math.max(0, (t - 0.5) / 0.5)
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: (root.width - width) / 2 + root.lean * root.grown
        width: 10 + (root.width - 10) * root.grown; height: 10 + (root.height - 10) * root.grown
        radius: height / 2
        color: Qt.tint(theme.colors.notchHover, Qt.alpha(theme.colors.accent, root.slid))
        opacity: root.grown
    }
    Rectangle {
        readonly property real size: (mouse.containsMouse && root.t === 0 ? 10 : 8) + 2 * root.grown
        readonly property real from: (root.width - width) / 2 - (root.width / 2 - 8) * root.grown
        anchors.verticalCenter: parent.verticalCenter
        x: from + root.lean * root.grown + (root.width - 16) * root.slid
        width: size; height: size; radius: size / 2
        scale: mouse.pressed ? 0.8 : 1
        Behavior on scale { NumberAnimation { duration: theme.animation.press } }
        color: root.slid > 0.5 ? theme.colors.background : theme.colors.primaryText
        opacity: root.t > 0 || mouse.containsMouse ? 1 : 0.55
        Behavior on opacity { NumberAnimation { duration: theme.animation.fast } }
    }
    MouseArea { id: mouse; anchors.fill: parent; anchors.margins: -3; anchors.leftMargin: root.lean * root.grown - 3; anchors.rightMargin: -root.lean * root.grown - 3; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.toggled() }
}
