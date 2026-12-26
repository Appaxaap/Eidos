import QtQuick
import ".."

// The faint line between two groups on the bar or the pill.
Rectangle {
    id: root
    property real zoom: 1
    Theme { id: theme; host: root; zoom: root.zoom }
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: 1; height: Math.round(14 * zoom)
    color: Qt.alpha(theme.colors.primaryText, 0.2)
}
