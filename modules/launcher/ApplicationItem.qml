import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../ui"

Item {
    id: root
    required property var application
    required property bool selected
    signal activated()
    signal hovered()
    readonly property string iconSource: {
        const name = String(application.icon || "")
        return name.startsWith("/") ? "file://" + name : Quickshell.iconPath(name, "application-x-executable")
    }
    Theme { id: theme }
    implicitHeight: 60
    opacity: 1
    scale: 1
    Behavior on opacity { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutBack; easing.overshoot: 1.02 } }
    IconImage { id: icon; source: root.iconSource; width: 32; height: 32; anchors.left: parent.left; anchors.leftMargin: theme.spacing.lg; anchors.verticalCenter: parent.verticalCenter }
    Column {
        anchors.left: icon.right; anchors.leftMargin: theme.spacing.md; anchors.right: parent.right; anchors.rightMargin: theme.spacing.lg; anchors.verticalCenter: parent.verticalCenter; spacing: 2
        Text { text: root.application.name; color: theme.colors.primaryText; font.pixelSize: theme.typography.bodyLarge; font.weight: Font.Medium; elide: Text.ElideRight; width: parent.width }
        Text { text: root.application.comment || root.application.genericName; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption; elide: Text.ElideRight; width: parent.width; visible: text.length > 0 }
    }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: root.hovered(); onClicked: root.activated() }
}
