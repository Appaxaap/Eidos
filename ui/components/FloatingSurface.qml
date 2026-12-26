import QtQuick
import ".."

Item {
    id: root

    property alias surfaceColor: surface.color
    property real surfaceOpacity: 1.0
    property color borderColor: theme.colors.border
    property real borderOpacity: 1.0
    property int cornerRadius: theme.radius.lg
    property color elevationColor: theme.elevation.e2
    property int elevationOffset: theme.elevation.e2Offset
    property int elevationSpread: theme.elevation.e2Spread

    Theme { id: theme; host: root }

    Rectangle {
        id: shadow
        anchors.fill: surface
        anchors.margins: -root.elevationSpread / 4
        anchors.verticalCenterOffset: root.elevationOffset
        radius: root.cornerRadius + root.elevationSpread / 4
        color: root.elevationColor
        opacity: 0.72
        z: -1
    }

    Rectangle {
        id: surface
        anchors.fill: parent
        radius: root.cornerRadius
        color: theme.colors.surface
        opacity: root.surfaceOpacity
        border.width: 1
        border.color: Qt.rgba(root.borderColor.r, root.borderColor.g, root.borderColor.b, root.borderOpacity)
    }
}
