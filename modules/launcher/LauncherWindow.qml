pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../notch"
import "../../services"
import "../../ui"

// The app menu as a window of its own, floating above the dock.
Scope {
    id: root
    required property var prefs
    // The open windows, from the dock's window list. Spectacle's region picker
    // is an ordinary window, so it lands under this overlay: the menu has to
    // step aside the moment another app takes the focus, or it stays painted
    // over the frozen screen and eats the first click.
    property var toplevels: []
    // The window that had the focus when the menu opened: not a takeover.
    property string activeAtOpen: ""
    property bool open: false
    // No second animation clock: the panel's own width/height Behaviours are
    // the morph (Notch.qml:579-584), so the window only has to stay up while
    // the panel still has height.
    readonly property bool shown: open || panel.height > 0.5

    Theme { id: theme }
    Monitors { id: monitors; prefs: root.prefs }
    SystemStats {
        id: systemStats
        prefs: root.prefs
        active: root.open && root.prefs.values.monitor && root.prefs.anyMeter
            && root.prefs.values.monitorLauncher && !root.prefs.monitorOnBar
    }

    // The same screen the dock lives on.
    readonly property var targetScreen: {
        const want = String(prefs.values.dockMonitor || "")
        if (want.length > 0) {
            const found = Quickshell.screens.find(s => s.name === want)
            if (found) return found
        }
        // Never the nameless stand-in sleep leaves for a moment: with no real
        // screen the dock waits hidden, and comes back on the real one.
        return monitors.primary
    }
    // The dock's plate height, so the panel clears it. The dock hands us its
    // live plate rect; the formula is only the fallback for the first frame.
    property var dockRect: null
    readonly property int dockPlate: (dockRect && dockRect.height > 0)
        ? Math.round(dockRect.height) : (prefs.values.dockIconSize || 48) + 32
    // "island" floats above the dock, "notch" grows out of it.
    readonly property bool notchStyle: (prefs.values.dockLauncherStyle || "island") === "notch"
    // Notch style: the panel's bottom edge lands exactly on the dock plate's
    // top edge, the way the top notch's flat edge lands on the bar. No gap, so
    // the two shapes read as one continuous silhouette. Island style keeps its
    // floating gap.
    readonly property int notchGap: notchStyle ? 0 : theme.spacing.md
    readonly property int bottomMargin: dockPlate + notchGap
    // The dock plate's width. The notch panel grows out of the plate, so its
    // rest width is the plate's own width. Zero until the dock reports its live
    // plate rect.
    readonly property int plateWidth: (dockRect && dockRect.width > 0)
        ? Math.round(dockRect.width) : 0
    // The dock plate's top edge, in the plate's own frame. The plate is a
    // NotchShape, so its top edge is inset by the flare plus the corner radius
    // on each side. The launcher's bottom edge is drawn at exactly that span, so
    // the two shapes meet with no overhang at any column/row count.
    readonly property real plateSpan: plateWidth > 0
        ? Math.max(0, plateWidth - 2 * (theme.notch.flare + theme.radius.lg))
        : 0

    function activeId() {
        const list = root.toplevels || []
        for (let i = 0; i < list.length; i++) {
            if (list[i].active) return String(list[i].id)
        }
        return ""
    }
    // Another app came to the front while the menu was up: get out of its way.
    onToplevelsChanged: {
        if (!root.open) return
        const now = root.activeId()
        if (now.length === 0 || now === root.activeAtOpen) return
        root.close()
    }

    function show() {
        if (open) return
        root.activeAtOpen = root.activeId()
        open = true
        Qt.callLater(() => (view.item as LauncherView)?.reset())
    }
    function close() {
        if (!open) return
        open = false
        giveBack.restart()
    }
    function toggle() { if (open) close(); else show() }

    // The panel held the keyboard: hand it back to the window behind.
    Timer {
        id: giveBack
        interval: 150
        onTriggered: Quickshell.execDetached(["sh", "-c",
            'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@" >/dev/null; }; k unloadScript eidos-restore-focus; k loadScript "$1" eidos-restore-focus && k start',
            "sh", Quickshell.shellPath("scripts/restore-focus.js")])
    }

    IpcHandler {
        target: "launcher"
        function toggle() { root.toggle() }
    }

    // Mirrors Notch.qml:409-440: with the launcher's own mask reduced to the
    // panel, a click anywhere else never reaches this surface, so a separate
    // full-screen catcher sits at the layer below with a hole where the panel
    // is. It is only mapped while the menu is open.
    PanelWindow {
        id: outside
        screen: root.targetScreen
        visible: root.open && root.targetScreen !== null
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "eidos-launcher-outside"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {
            item: outsideArea
            Region {
                intersection: Intersection.Subtract
                x: Math.round(panel.x)
                y: Math.round(panel.y)
                width: Math.round(panel.width)
                height: Math.round(panel.height)
            }
        }

        MouseArea {
            id: outsideArea
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: root.close()
        }
    }

    PanelWindow {
        id: window
        screen: root.targetScreen
        visible: root.shown && root.targetScreen !== null
        anchors { bottom: true; left: true; right: true }
        implicitHeight: root.targetScreen ? root.targetScreen.height : 1080
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "eidos-launcher"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // Mirrors Notch.qml:507: the input region is the live panel item, so it
        // tracks the morphing plate instead of a frozen screen-sized rectangle.
        // Everything outside the panel falls through to the outside catcher.
        mask: Region { item: panel }

        // The plate rises out from behind the dock: this stage clips it at the
        // dock's top edge, so anything below that line is hidden and the notch
        // slides up from behind the dock plate instead of popping in above it.
        Item {
            id: stage
            anchors.fill: parent
            anchors.bottomMargin: root.dockPlate
            clip: true

            Item {
                id: panel
                readonly property LauncherView page: view.item as LauncherView
                readonly property real fullWidth: page ? page.panelWidth : 0
                readonly property real fullHeight: page
                    ? page.implicitHeight + theme.spacing.lg * 2 : 0
                // How far the morph has travelled, 0..1. The content reveal is
                // driven by this instead of a second animation clock.
                readonly property real morph: fullHeight > 0
                    ? Math.max(0, Math.min(1, height / fullHeight)) : 0
                // The standard Eidos panel animation: the plate morphs out of
                // the idle pill and collapses back into it. That only happens
                // if width/height actually change, so they sit at the pill size
                // while closed and the full size while open, and the OutBack
                // behaviours below do the rest.
                // Notch style rests at the dock plate's width and zero height,
                // so the morph starts at the dock's own edge and grows upward
                // out of it. Island style keeps its pill-sized rest state.
                width: (root.open && fullWidth > 0)
                    ? fullWidth
                    : (root.notchStyle ? root.plateWidth : theme.notch.idleWidth)
                height: (root.open && fullHeight > 0) ? fullHeight : 0
                // Centred on the screen, exactly like Notch.qml's island: the
                // panel grows symmetrically about the screen centre and never
                // inherits the dock plate's window-local x.
                x: Math.round((stage.width - width) / 2)
                // Bottom-anchored: the panel's bottom edge stays on the dock
                // plate's top edge while the height morphs, so it grows up out
                // of the dock instead of dropping down over it.
                y: stage.height - height - root.notchGap
                // The plate morphs to its size the way the top notch does.
                Behavior on height {
                    NumberAnimation {
                        duration: theme.animation.morph
                        easing.type: Easing.OutBack
                        easing.overshoot: 0.9
                    }
                }
                Behavior on width {
                    NumberAnimation {
                        duration: theme.animation.morph
                        easing.type: Easing.OutBack
                        easing.overshoot: 0.9
                    }
                }
                RectangularShadow {
                    visible: !root.notchStyle
                    anchors.fill: card
                    radius: card.radius
                    blur: 24
                    offset.y: 6
                    color: "#66000000"
                }

                // Island style: a floating rounded card.
                Rectangle {
                    id: card
                    visible: !root.notchStyle
                    anchors.fill: parent
                    radius: theme.radius.xl
                    color: theme.colors.notch
                }

                // Notch style: the launcher's own silhouette. Rounded top
                // corners like the top notch, and a bottom edge that narrows to
                // the dock plate's top edge with concave shoulders, so the
                // launcher and the dock read as one continuous notch shape at
                // any column/row count. The shoulders come from the live dock
                // plate span, never from a fixed pixel size.
                Shape {
                    id: notchBody
                    visible: root.notchStyle
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    readonly property real corner: theme.radius.lg
                    readonly property real flare: theme.notch.flare
                    readonly property real neck: root.plateSpan > 0
                        ? Math.min(root.plateSpan, width) : width
                    readonly property real shoulder: Math.max(0.01, (width - neck) / 2)
                    readonly property real side: Math.max(0.01, Math.min(corner, height / 2))
                    readonly property real shoulderY: Math.max(side, height - flare)

                    ShapePath {
                        strokeWidth: -1
                        fillColor: theme.colors.notch
                        startX: notchBody.side
                        startY: 0
                        PathArc {
                            x: 0; y: notchBody.side
                            radiusX: notchBody.side; radiusY: notchBody.side
                            direction: PathArc.Counterclockwise
                        }
                        PathLine {
                            x: 0; y: notchBody.shoulderY
                        }
                        PathArc {
                            x: notchBody.shoulder; y: notchBody.height
                            radiusX: notchBody.shoulder; radiusY: notchBody.flare
                            direction: PathArc.Counterclockwise
                        }
                        PathLine {
                            x: notchBody.width - notchBody.shoulder; y: notchBody.height
                        }
                        PathArc {
                            x: notchBody.width; y: notchBody.shoulderY
                            radiusX: notchBody.shoulder; radiusY: notchBody.flare
                            direction: PathArc.Counterclockwise
                        }
                        PathLine {
                            x: notchBody.width; y: notchBody.side
                        }
                        PathArc {
                            x: notchBody.width - notchBody.side; y: 0
                            radiusX: notchBody.side; radiusY: notchBody.side
                            direction: PathArc.Counterclockwise
                        }
                        PathLine {
                            x: notchBody.side; y: 0
                        }
                    }
                }

                // Swallow clicks on the panel itself so they do not reach the
                // close-on-click area behind it.
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                // Mirrors Notch.qml:613-617: the content sits in a clipped
                // container inset by the flare, so it is revealed by the plate
                // growing out of the dock. No scale, no translate.
                Item {
                    anchors.fill: parent
                    anchors.leftMargin: theme.notch.flare
                    anchors.rightMargin: theme.notch.flare
                    clip: true

                    Loader {
                        id: view
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.top
                        anchors.topMargin: theme.spacing.lg
                        // No second animation clock: the page's opacity and its
                        // rise are driven by the panel's own morph progress, so
                        // the launcher expands and reveals as one piece out of
                        // the dock instead of a double-take.
                        opacity: panel.morph
                        transform: Translate { y: (1 - panel.morph) * theme.spacing.lg }
                        width: (panel.fullWidth > 0 ? panel.fullWidth : panel.width)
                            - theme.spacing.lg * 2
                        active: root.shown
                        sourceComponent: LauncherView {
                            prefs: root.prefs
                            stats: systemStats
                            // The dock's menu keeps the search row at the bottom, so it
                            // stays under the pointer while the panel resizes.
                            searchAtBottom: true
                            maxWidth: root.targetScreen ? root.targetScreen.width - 48 : 0
                            maxHeight: root.targetScreen
                                ? root.targetScreen.height - 48 - root.bottomMargin - theme.spacing.lg * 2
                                : 0
                            onDismissed: root.close()
                            onSettingsRequested: {
                                root.close()
                                Quickshell.execDetached(["qs", "-c", "eidos", "ipc", "call", "notch", "settings"])
                            }
                        }
                    }
                }
            }
        }
    }
}
