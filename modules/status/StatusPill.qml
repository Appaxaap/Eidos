import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../ui"
import "../../ui/components"

PanelWindow {
    id: root

    property string currentTime: ""
    signal launcherRequested()

    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    color: "transparent"
    implicitWidth: 1
    implicitHeight: pill.implicitHeight
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None


    anchors {
        top: true
        left: true
        right: true
    }

    margins.top: theme.spacing.lg

    Theme { id: theme }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.currentTime = Qt.formatTime(new Date(), "h:mm AP")
    }

    FloatingSurface {
        id: pill
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: implicitWidth
        height: implicitHeight
        implicitWidth: indicator.width + timeText.width + theme.spacing.lg * 2 + theme.spacing.sm
        implicitHeight: 36
        cornerRadius: theme.radius.pill
        surfaceColor: theme.colors.surface
        borderColor: theme.colors.border
        elevationColor: theme.elevation.e2

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.launcherRequested()
        }
    }

    Row {
        anchors.centerIn: parent
        spacing: theme.spacing.sm

        Item {
            id: indicator
            property color iconColor: theme.colors.primaryText
            width: 16
            height: 16
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                x: 1
                y: 8
                width: 3
                height: 5
                radius: 1.5
                color: indicator.iconColor
            }
            Rectangle {
                x: 6
                y: 5
                width: 3
                height: 8
                radius: 1.5
                color: indicator.iconColor
            }
            Rectangle {
                x: 11
                y: 2
                width: 3
                height: 11
                radius: 1.5
                color: indicator.iconColor
            }
        }

        Text {
            id: timeText
            text: root.currentTime
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.status
            font.weight: Font.Medium
            font.family: "sans-serif"
            renderType: Text.NativeRendering
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
