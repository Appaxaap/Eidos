import QtQuick
import "../../ui/components"
import Quickshell
import Quickshell.Widgets
import "../../ui"

Item {
    id: root
    required property var application
    required property bool selected
    property bool pinned: false
    signal pinToggled()
    signal activated()
    signal hovered()
    signal menuRequested()
    readonly property string iconSource: {
        const name = String(application.icon || "")
        return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, "application-x-executable")
    }
    Theme { id: theme }
    implicitHeight: 50
    opacity: 1
    scale: 1
    Behavior on opacity { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutBack; easing.overshoot: 1.02 } }
    Rectangle {
        id: icon
        width: 36; height: 36; radius: theme.radius.sm
        color: theme.colors.card
        scale: tap.pressed ? theme.animation.pressScale : root.selected && !Motion.reduced ? 1.08 : 1
        Behavior on scale { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutBack } }
        anchors.left: parent.left; anchors.leftMargin: theme.spacing.md; anchors.verticalCenter: parent.verticalCenter
        IconImage { source: root.iconSource; width: 26; height: 26; anchors.centerIn: parent }
    }
    Column {
        anchors.left: icon.right; anchors.leftMargin: theme.spacing.md; anchors.right: parent.right; anchors.rightMargin: 48; anchors.verticalCenter: parent.verticalCenter; spacing: 2
        StyledText { text: root.application.name; color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.Medium; elide: Text.ElideRight; width: parent.width }
        StyledText { text: root.application.comment || root.application.genericName; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption; elide: Text.ElideRight; width: parent.width; visible: text.length > 0 }
    }
    MouseArea {
        id: tap
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onEntered: root.hovered()
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) root.menuRequested()
            else root.activated()
        }
    }
    IconButton {
        visible: !root.application.isSetting && (root.selected || root.pinned)
        anchors.right: parent.right; anchors.rightMargin: theme.spacing.md; anchors.verticalCenter: parent.verticalCenter
        implicitWidth: 28; implicitHeight: 28
        iconSize: 15
        code: "keep"
        rotation: 45   // tilted, like a pin pushed into a board
        opacity: root.pinned ? 1 : 0.45
        onClicked: root.pinToggled()
    }
}
