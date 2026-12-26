import QtQuick
import "../../ui"

// One thing on the bar, notch or island, at the place its Arranger gives it.
// In edit mode it shivers until it is picked up (ArrangeLayer).
Item {
    id: root
    required property Arranger places
    required property string key
    property string group: key              // things of one group are closer together
    property bool shown: true
    property bool absent: false             // not really there now: only shown to be moved
    property real spot: 0                   // where it goes
    property real before: 0                 // room inside it that is not drawn on
    property real after: 0
    property bool glides: false             // moves there smoothly, also outside edit mode
    property real zoom: 1
    readonly property bool on: shown && width > 0
    readonly property Item body: inner.children.length ? inner.children[0] : null
    default property alias content: inner.data
    Theme { id: theme; host: root; zoom: root.zoom }

    visible: shown
    width: body ? body.width : 0
    height: parent ? parent.height : 0
    x: spot
    // What has just come does not fly in from where it was once.
    property bool here: false
    onShownChanged: if (shown) Qt.callLater(() => root.here = root.shown); else here = false
    Component.onCompleted: if (shown) Qt.callLater(() => root.here = root.shown)
    Behavior on x {
        enabled: root.here && !Motion.reduced && (root.places.editing || (root.glides && root.places.settled))
        NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
    }

    readonly property bool flying: places.lifted === key
    opacity: flying ? 0 : places.editing && absent ? 0.5 : 1
    readonly property real sway: Math.max(0.5, Math.min(3.2, 110 / Math.max(1, width)))
    SequentialAnimation on rotation {
        running: root.places.editing && root.visible && !root.flying && !Motion.reduced
        loops: Animation.Infinite
        onRunningChanged: if (!running) root.rotation = 0
        NumberAnimation { to: root.sway; duration: 105 + root.key.length * 6; easing.type: Easing.InOutSine }
        NumberAnimation { to: -root.sway; duration: 105 + root.key.length * 6; easing.type: Easing.InOutSine }
    }
    Rectangle {
        visible: opacity > 0
        opacity: root.places.editing ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
        x: root.before - theme.z(5); width: root.width - root.before - root.after + theme.z(10)
        height: Math.min(root.height - 4, theme.z(28))
        anchors.verticalCenter: parent.verticalCenter
        radius: theme.z(9)
        color: Qt.alpha(theme.colors.primaryText, 0.09)
    }
    Item { id: inner; width: root.width; height: root.height }
}
