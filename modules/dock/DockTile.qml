pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// One icon in the dock. Grows under the pointer, hops when it is asked to,
// and shows a dot while its app has a window open.
Item {
    id: root

    property var item: null
    property int iconSize: 48
    property bool magnify: true
    property bool hovered: false
    property bool neighbour: false
    property real magnification: 1.0  // continuous wave multiplier from DockV2
    property bool running: false
    property bool active: false
    property string iconSource: ""
    property bool dropTarget: false
    property bool dragEnabled: false
    property real dragX: 0
    property real dragY: 0
    // Vertical docks stack the icons in a column; the running dot then sits on
    // the side nearest the screen edge instead of under the icon. flip means
    // the dock is on the right edge, mirroring the lane to the right.
    property bool vertical: false
    property bool flip: false
    // The running indicator: a dot or a small dash, in the theme colour
    // unless a colour is picked.
    property string dotStyle: "dot"
    property string dotColor: ""
    // V2 extras: master switch and extra gap (px) between the icon edge
    // and the indicator, toward the screen edge. Defaults keep V1 identical.
    property bool indicatorEnabled: true
    property int indicatorOffset: 0
    // How far past the cell edge the plate padding lets the indicator go.
    property int indicatorRoom: 0

    signal entered()
    signal exited()
    signal activated()
    signal newWindow()
    signal menuRequested(real x, real y)
    signal dragMoved(real dx, real dy)
    signal dragFinished(real dx, real dy)

    Theme { id: theme }

    readonly property bool isLauncher: item !== null && item.kind === "launcher"
    readonly property bool isPeek: item !== null && item.kind === "peek"
    readonly property bool isFolder: item !== null && item.kind === "folder"
    // Pinned custom folder: one chosen picture, not the 2 x 2 preview grid.
    readonly property bool isCfolder: item !== null && item.kind === "cfolder"
    readonly property bool isGlyph: isLauncher || isPeek
    // A picture chosen for a built-in tile replaces its drawn glyph.
    readonly property bool hasCustomIcon: root.iconSource.length > 0
    readonly property real grow: (magnify && !Motion.reduced) ? (magnification > 1.0 ? magnification : hovered ? 1.34 : neighbour ? 1.12 : 1) : 1

    // 6px top pad, the icon, then an 8px lane at the bottom for the running dot.
    readonly property int dotLane: 8
    width: iconSize + 12
    height: iconSize + 12 + dotLane
    z: dragX !== 0 || dragY !== 0 ? 3 : 0
    transform: Translate { x: root.dragX; y: root.dragY }

    Item {
        id: holder
        anchors.fill: parent
        transformOrigin: Item.Bottom
        scale: root.grow
        Behavior on scale {
            NumberAnimation { duration: 75; easing.type: Easing.OutCubic }
        }

        Rectangle {
            id: box
            width: root.iconSize + 8
            height: root.iconSize + 8
            anchors.centerIn: parent
            radius: theme.radius.md
            // No hover fill: the dock tile only shows the drop-target border.
            color: "transparent"
            border.width: root.dropTarget ? 1 : 0
            border.color: theme.colors.accent

            IconImage {
                id: icon
                anchors.centerIn: parent
                width: root.iconSize
                height: root.iconSize
                visible: (!root.isGlyph || root.hasCustomIcon) && !root.isFolder
                    && (!root.isCfolder || root.hasCustomIcon)
                source: root.isFolder ? "" : root.iconSource
            }

            // The app menu tile: a 3 x 3 grid, the same idea as the launcher.
            Grid {
                visible: root.isLauncher && !root.hasCustomIcon
                anchors.centerIn: parent
                columns: 3
                spacing: Math.max(2, Math.round(root.iconSize * 0.07))
                Repeater {
                    model: 9
                    Rectangle {
                        width: Math.round(root.iconSize * 0.2)
                        height: width
                        radius: Math.max(1, Math.round(width * 0.3))
                        color: theme.colors.primaryText
                    }
                }
            }

            Glyph {
                visible: root.isPeek && !root.hasCustomIcon
                anchors.centerIn: parent
                code: "visibility"
                size: Math.round(root.iconSize * 0.62)
            }

            Glyph {
                visible: root.isCfolder && !root.hasCustomIcon
                anchors.centerIn: parent
                code: "folder"
                size: Math.round(root.iconSize * 0.62)
            }

            // A folder shows the first four apps inside it.
            Grid {
                visible: root.isFolder
                anchors.centerIn: parent
                columns: 2
                spacing: Math.max(2, Math.round(root.iconSize * 0.06))
                Repeater {
                    model: (root.isFolder && root.item && root.item.apps) ? root.item.apps.slice(0, 4) : []
                    IconImage {
                        required property var modelData
                        width: Math.round(root.iconSize * 0.42)
                        height: width
                        source: modelData.iconSource || ""
                    }
                }
            }
        }

        Rectangle {
            visible: root.running && root.indicatorEnabled
            // A dash is a short bar: wide in a bottom dock, tall in a side one.
            readonly property bool dash: root.dotStyle === "dash"
            width: dash ? (root.vertical ? 4 : 12) : 5
            height: dash ? (root.vertical ? 12 : 4) : 5
            radius: dash ? 2 : 2.5
            // Positioned with x/y, NOT anchors. A conditional anchor that resets
            // to undefined at runtime is not released, so switching the reveal
            // zone left several anchors active at once and stretched this 5x5
            // dot into a line across the icon.
            // The offset slides the indicator toward the screen edge only;
            // the cell (and so the plate) keeps its icon-size height. The
            // clamp stops it at the plate padding so it can never leave
            // the plate. At offset 0 every branch equals the V1 position.
            x: root.vertical
                ? (root.flip
                    ? Math.min(parent.width - width - 3 + root.indicatorOffset,
                               parent.width - width + root.indicatorRoom)
                    : Math.max(3 - root.indicatorOffset, -root.indicatorRoom))
                : Math.round((parent.width - width) / 2)
            y: root.vertical
                ? Math.round((parent.height - height) / 2)
                : Math.min(parent.height - height - 3 + root.indicatorOffset,
                           parent.height - height + root.indicatorRoom)
            color: root.dotColor === "wallpaper"
                ? Accent.darkTint
                : (root.dotColor.length > 0
                    ? root.dotColor
                    : (root.active ? theme.colors.accent : theme.colors.secondaryText))
        }
    }

    MouseArea {
        id: tap
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        preventStealing: root.dragEnabled

        property real startX: 0
        property real startY: 0
        property bool dragging: false
        property bool dragged: false

        function settle() {
            dragging = false
            root.dragX = 0
            root.dragY = 0
        }

        // The pointer in window coordinates. Reading mouse.x instead would read
        // it through the tile's own translation, so the tile would chase itself
        // and the drag would stutter. Same fix as the launcher grid.
        function pointer(event) { return mapToItem(null, event.x, event.y) }

        onEntered: root.entered()
        onExited: root.exited()
        onPressed: mouse => {
            const at = pointer(mouse)
            startX = at.x
            startY = at.y
            dragging = false
            dragged = false
        }
        onPositionChanged: mouse => {
            if (!root.dragEnabled || !(mouse.buttons & Qt.LeftButton)) return
            const at = pointer(mouse)
            const dx = at.x - startX
            const dy = at.y - startY
            if (!dragging && Math.abs(dx) < 8 && Math.abs(dy) < 8) return
            dragging = true
            dragged = true
            root.dragX = dx
            root.dragY = dy
            root.dragMoved(dx, dy)
        }
        onReleased: mouse => {
            if (!dragging) return
            const at = pointer(mouse)
            const dx = at.x - startX
            const dy = at.y - startY
            settle()
            root.dragFinished(dx, dy)
        }
        onCanceled: settle()
        onClicked: mouse => {
            if (dragged) return
            if (mouse.button === Qt.RightButton) {
                const p = mapToItem(root, mouse.x, mouse.y)
                root.menuRequested(p.x, p.y)
            }
            else if (mouse.button === Qt.MiddleButton) root.newWindow()
            else root.activated()
        }
    }
}
