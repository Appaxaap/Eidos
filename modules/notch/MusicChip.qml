import QtQuick
import "../../ui"
import "../../ui/components"

// The music player's small buttons with words.
Rectangle {
    id: chip
    property string text: ""
    property string icon: ""
    property bool chosen: false
    signal clicked()
    width: inside.width + 22; height: 28; radius: 14
    color: chosen ? theme.colors.accent : Qt.alpha(theme.colors.primaryText, mouse.containsMouse ? 0.15 : 0.08)
    Behavior on color { ColorAnimation { duration: theme.animation.fast } }
    scale: mouse.pressed ? theme.animation.pressScale : 1
    Theme { id: theme; host: chip }
    Row {
        id: inside
        anchors.centerIn: parent
        spacing: 5
        readonly property color ink: chip.chosen ? theme.colors.background : theme.colors.primaryText
        Glyph { visible: chip.icon !== ""; anchors.verticalCenter: parent.verticalCenter; code: chip.icon; size: 14; color: inside.ink }
        StyledText { visible: text !== ""; anchors.verticalCenter: parent.verticalCenter; text: chip.text; color: inside.ink; font.pixelSize: theme.typography.caption; font.weight: Font.Medium }
    }
    MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.clicked() }
}
