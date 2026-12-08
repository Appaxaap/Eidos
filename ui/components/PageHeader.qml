import QtQuick
import ".."

Item {
    id: root
    required property string title
    property bool checked: false
    property bool switchable: true
    property bool backable: true
    signal back()
    signal toggled()
    Theme { id: theme }
    implicitHeight: 32

    IconButton { id: backButton; visible: root.backable; code: "chevron_left"; onClicked: root.back() }
    StyledText {
        x: root.backable ? backButton.width + theme.spacing.md : theme.spacing.sm
        anchors.verticalCenter: parent.verticalCenter
        text: root.title
        color: theme.colors.primaryText
        font.pixelSize: theme.typography.bodyLarge
        font.weight: Font.DemiBold
    }
    Toggle {
        visible: root.switchable
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        checked: root.checked
        onToggled: root.toggled()
    }
}
