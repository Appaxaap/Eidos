import QtQuick
import "../../ui/components"
import "../../ui"

Item {
    id: root
    required property string expression
    required property string result
    required property bool selected
    signal activated()
    signal hovered()
    implicitHeight: 112

    Theme { id: theme }
    Rectangle { anchors.fill: parent; radius: theme.radius.md; color: theme.colors.elevatedSurface; opacity: root.selected ? 0.45 : 0; Behavior on opacity { NumberAnimation { duration: theme.animation.fast } } }
    Rectangle { width: 2; height: parent.height - theme.spacing.md; anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; radius: 1; color: theme.colors.accent; visible: root.selected }
    Column {
        anchors.left: parent.left; anchors.right: parent.right
        anchors.leftMargin: theme.spacing.lg; anchors.rightMargin: theme.spacing.lg
        anchors.verticalCenter: parent.verticalCenter

        spacing: 2
        StyledText { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.result; color: theme.colors.primaryText; font.pixelSize: theme.typography.heading1; font.weight: Font.DemiBold }
        StyledText { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.expression + "  ·  Calculator"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption; elide: Text.ElideRight }
    }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onEntered: root.hovered(); onClicked: root.activated() }
}
