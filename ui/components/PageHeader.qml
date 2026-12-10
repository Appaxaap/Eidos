import QtQuick
import ".."

Item {
    id: root
    required property string title
    property bool checked: false
    property bool switchable: true
    property bool backable: true
    property bool settable: false   // a button to the page's place in System Settings
    signal back()
    signal toggled()
    signal settingsRequested()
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
    IconButton {
        visible: root.settable
        anchors.right: toggle.visible ? toggle.left : parent.right
        anchors.rightMargin: toggle.visible ? theme.spacing.md : 0
        anchors.verticalCenter: parent.verticalCenter
        code: "settings"
        onClicked: root.settingsRequested()
    }
    Toggle {
        id: toggle
        visible: root.switchable
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        checked: root.checked
        onToggled: root.toggled()
    }
}
