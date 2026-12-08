import QtQuick
import ".."

Item {
    id: root
    required property string title
    property bool checked: false
    property bool switchable: true
    signal back()
    signal toggled()
    Theme { id: theme }
    implicitHeight: 32

    IconButton { id: backButton; code: "chevron_left"; onClicked: root.back() }
    StyledText {
        anchors.left: backButton.right; anchors.leftMargin: theme.spacing.md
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
