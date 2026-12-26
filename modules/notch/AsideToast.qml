// qmllint disable uncreatable-type
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../../ui"
import "../../ui/components"

// A notification that came while a panel is open: a card of its own beside the
// panel, on the side with room, or under it. It stays where it appeared, also
// when the panel closes. A window above the others, so that it can be clicked
// without the panel taking that for a click elsewhere.
//
// The window is always there, as large as the screen, and only the card in it
// moves: KWin animates every window that appears, and moving one is not smooth.
PanelWindow {
    id: root
    required property var service
    required property bool on
    property bool open: false               // a panel is open
    property var home: null                 // the screen that panel is on
    property string side: "auto"            // or "left" or "right", where it fits
    property Item panel: null               // the open panel, in a window as large as the screen
    property int inset: 0                   // from the top of the screen to that window
    property int roof: 0                    // the bar, or the gap above the island
    property bool hangs: false              // from the top like a notch; else it floats like an island
    property int edge: 0                    // what it then hangs from: the bar, or the top of the screen
    readonly property bool hovered: hover.hovered
    readonly property int wide: 400
    readonly property int gap: 12
    Theme { id: theme }

    // Where it is. Set when it appears.
    property bool shown: false              // until it has gone again
    property int atX: 0
    property int atY: 0
    property int from: 0                    // hanging, what it slides out from behind
    property bool hanging: false
    property bool fromLeft: false
    function place() {
        if (!panel) return
        const start = panel.x, end = panel.x + panel.width
        // Hanging, both flare: they need that much more room.
        const off = gap + (hangs ? theme.notch.flare : 0)
        const left = start - off - wide - gap, right = root.width - end - off - wide - gap
        let where = side
        if (where === "auto") where = left > right + 40 ? "left" : "right"
        if (where === "left" && left < 0 && right >= 0) where = "right"
        else if (where === "right" && right < 0 && left >= 0) where = "left"
        fromLeft = where === "left"
        if (Math.max(left, right) >= 0) {
            hanging = hangs
            from = edge
            atX = fromLeft ? start - off - wide : end + off
            atY = hanging ? edge : roof + gap
            return
        }
        // Too wide a panel: under it, or at the bottom of the screen over it.
        hanging = false
        atX = fromLeft ? gap : root.width - wide - gap
        atY = Math.min(inset + panel.y + panel.height + gap, root.height - card.height - gap)
    }
    readonly property bool covered: !!panel && atX < panel.x + panel.width && atX + wide > panel.x
        && atY < inset + panel.y + panel.height && atY + card.height > inset + panel.y
    onOnChanged: {
        if (!on) { away = 1; return }
        if (!shown) { screen = home; place(); shown = true }
        away = 0
        settle.restart()
    }
    onHomeChanged: if (!shown) screen = home
    Component.onCompleted: screen = home
    // Another panel, or one that grew, may need its spot. Looked at once that has settled.
    onCoveredChanged: settle.restart()
    Timer { id: settle; interval: 60; onTriggered: if (root.on && root.open && root.covered) root.place() }
    Connections {
        target: root.on && root.open ? root.panel : null
        function onWidthChanged() { settle.restart() }
        function onHeightChanged() { settle.restart() }
        function onXChanged() { settle.restart() }
    }

    // 1 is out of sight.
    property real away: 1
    onAwayChanged: if (away === 1 && !on) shown = false
    Behavior on away { enabled: !Motion.reduced; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

    visible: home !== null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region { item: root.on ? card : null }
    // Out of the way of full-screen apps while there is nothing to show.
    WlrLayershell.layer: shown ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.namespace: "eidos-toast"
    // The keyboard stays with the panel, unless there is something to answer.
    WlrLayershell.keyboardFocus: on && page.canReply ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Item {
        id: sight
        // Hanging, nothing shows above what it hangs from.
        y: root.hanging ? root.from : 0
        width: root.width
        height: root.height - y
        clip: root.hanging
        visible: root.shown
        RectangularShadow { visible: !root.hanging; anchors.fill: card; opacity: card.opacity; radius: card.radius; blur: 24; offset.y: 6; color: "#66000000" }
        Rectangle {
            id: card
            x: root.atX + (root.hanging || Motion.reduced ? 0 : root.away * (root.fromLeft ? -16 : 16))
            y: root.atY - sight.y - (root.hanging ? root.away * height : 0)
            // Making room for a panel it glides.
            Behavior on x { enabled: root.shown && root.away === 0 && !Motion.reduced; NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            width: root.wide
            height: page.implicitHeight + theme.spacing.lg * 2
            radius: 28
            color: root.hanging ? "transparent" : theme.colors.notch
            border.width: root.hanging ? 0 : 1
            border.color: Qt.alpha(theme.colors.primaryText, 0.1)
            opacity: root.hanging ? 1 : 1 - root.away
            HoverHandler { id: hover }
            NotchShape {
                visible: root.hanging
                anchors { fill: parent; leftMargin: -flare; rightMargin: -flare }
                inverted: false
                fillColor: theme.colors.notch
                flare: theme.notch.flare
                bottomRadius: card.radius
            }
            ToastView {
                id: page
                x: theme.spacing.lg; y: theme.spacing.lg
                width: parent.width - x * 2
                service: root.service
                enabled: root.on
            }
        }    }
}
