import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../services"
import "../../ui"
import "../../ui/components"

// A thin bar on every monitor except the main one, which has the full Eidos.
// It shows the date and time. It is for looking only; panels open on the main monitor.
Variants {
    id: root
    required property var monitors
    property date now: new Date()
    readonly property int barHeight: 26

    model: root.monitors.others

    PanelWindow {
        id: bar
        required property var modelData
        screen: modelData
        anchors { top: true; left: true; right: true }
        implicitHeight: root.barHeight
        exclusiveZone: root.barHeight
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "eidos-slimbar"

        Theme { id: theme }

        Rectangle {
            anchors.fill: parent
            color: theme.colors.notch

            StyledText {
                anchors.centerIn: parent
                text: Qt.formatDateTime(root.now, "ddd d MMM    h:mm AP")
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body - 1
                font.weight: Font.DemiBold
            }
        }
    }
}
