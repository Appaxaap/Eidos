import QtQuick
import ".."
import Quickshell
import Quickshell.Widgets

Item {
    id: root
    property var application: null
    property string glyph: ""
    property string text: ""
    property bool selected: false
    property bool pinned: false
    property bool showPin: false
    property bool empty: false
    // A chosen picture for this place, used instead of the app icon.
    property string iconOverride: ""
    property int iconSize: 64
    // Dragging a favourite to another place in the grid.
    property bool dragEnabled: false
    property bool dropTarget: false
    property real dragX: 0
    property real dragY: 0
    signal activated()
    signal hovered()
    signal pinToggled()
    signal menuRequested()
    signal dragMoved(real dx, real dy)
    signal dragFinished(real dx, real dy)
    readonly property string iconSource: {
        // An override is either a file path (Browse in the icon chooser) or the
        // name of an icon from the installed themes, which has to be resolved
        // the same way the app's own icon is.
        if (root.iconOverride.length > 0)
            return root.iconOverride.startsWith("/") ? "file://" + root.iconOverride
                : Quickshell.iconPath(root.iconOverride, "application-x-executable")
        if (!application) return ""
        const name = String(application.icon || "")
        return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, "application-x-executable")
    }
    readonly property string label: text.length > 0 ? text : application ? String(application.name || "") : ""
    // Icon themes leave a lot of transparent padding around the artwork
    // (GNOME's Calculator is 80x112 inside a 128 box), so the icon is drawn
    // a little larger than the size the setting names, to look that size.
    readonly property int drawSize: Math.round(iconSize * 1.2)
    Theme { id: theme; host: root }
    implicitHeight: drawSize + theme.spacing.xs * 2 + 18
    z: root.dragX !== 0 || root.dragY !== 0 ? 2 : 0
    transform: Translate { x: root.dragX; y: root.dragY }
    scale: tap.dragging ? 1.05 : tap.pressed ? theme.animation.pressScale : 1
    Behavior on scale { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutBack } }

    // A desktop icon: the icon itself is the tile, with no card behind it.
    // Empty places stay invisible; only a hovered icon gets a halo.
    Rectangle {
        id: box
        visible: !root.empty
        width: root.drawSize + theme.spacing.xs * 2
        height: width
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        radius: theme.radius.md
        color: tap.containsMouse ? theme.colors.notchHover : "transparent"
        Behavior on color { ColorAnimation { duration: theme.animation.hover } }
        border.width: root.dropTarget ? 1 : 0
        border.color: theme.colors.accent

        IconImage {
            visible: root.glyph.length === 0
            source: root.iconSource
            width: root.drawSize
            height: width
            anchors.centerIn: parent
        }
        Glyph {
            visible: root.glyph.length > 0
            anchors.centerIn: parent
            code: root.glyph
            size: Math.round(root.drawSize * 0.72)
            color: theme.colors.primaryText
        }
        Rectangle {
            visible: root.pinned && root.showPin && !root.empty
            width: 18; height: 18; radius: 9
            anchors.right: parent.right; anchors.top: parent.top
            anchors.rightMargin: 2; anchors.topMargin: 2
            color: theme.colors.accent
            Glyph {
                anchors.centerIn: parent
                code: "keep"
                rotation: 45
                size: 11
                // Solid, so a see-through card setting can't hide the pin.
                color: Qt.rgba(theme.colors.card.r, theme.colors.card.g, theme.colors.card.b, 1)
            }
        }
    }

    StyledText {
        anchors.top: box.bottom
        anchors.topMargin: 0
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: root.label
        color: root.selected ? theme.colors.primaryText : theme.colors.secondaryText
        font.pixelSize: theme.typography.caption
        elide: Text.ElideRight
        maximumLineCount: 1
    }

    MouseArea {
        id: tap
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        // The grid is a flickable: without this it would take the drag away
        // and scroll instead of letting the tile be moved.
        preventStealing: root.dragEnabled
        property real startX: 0
        property real startY: 0
        property bool dragging: false   // the tile is following the pointer
        property bool dragged: false    // this press became a drag, so not a click
        function settle() { dragging = false; root.dragX = 0; root.dragY = 0 }
        // The pointer in window coordinates. Reading event.x instead would read
        // it through the tile's own translation, so the tile would chase itself.
        function pointer(event) { return mapToItem(null, event.x, event.y) }
        onEntered: root.hovered()
        onPressed: event => {
            const at = pointer(event)
            startX = at.x
            startY = at.y
            dragging = false
            dragged = false
        }
        onPositionChanged: event => {
            if (!root.dragEnabled || !(pressedButtons & Qt.LeftButton)) return
            const at = pointer(event)
            const dx = at.x - startX
            const dy = at.y - startY
            if (!dragging && Math.abs(dx) < 8 && Math.abs(dy) < 8) return
            dragging = true
            dragged = true
            root.dragX = dx
            root.dragY = dy
            root.dragMoved(dx, dy)
        }
        onReleased: event => {
            if (!dragging) return
            const at = pointer(event)
            const dx = at.x - startX
            const dy = at.y - startY
            settle()
            root.dragFinished(dx, dy)
        }
        onCanceled: settle()
        onClicked: mouse => {
            if (dragged) return
            if (mouse.button === Qt.RightButton) root.menuRequested()
            else root.activated()
        }
    }
}
