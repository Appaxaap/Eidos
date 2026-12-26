import QtQuick
import ".."

// Small words that can be clicked.
StyledText {
    id: root
    signal clicked()
    Theme { id: theme; host: root }
    color: mouse.containsMouse ? theme.colors.primaryText : theme.colors.secondaryText
    font.pixelSize: theme.typography.caption
    MouseArea { id: mouse; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clicked() }
}
