import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../../services"
import "../../ui"
import "../../ui/components"

// A thin bar on every monitor except the main one, which has the full Eidos.
// Left: the app in front. Middle: date and time. Right: this monitor's brightness.
Variants {
    id: root
    required property var monitors
    required property var prefs
    required property var activeApp
    property date now: new Date()
    readonly property int barHeight: 26
    signal calendarClicked()

    model: root.monitors.others

    PanelWindow {
        id: bar
        required property var modelData
        screen: modelData
        anchors { top: true; left: true; right: true }
        // Room under the bar for the rounded screen corners.
        implicitHeight: root.barHeight + 18
        exclusiveZone: root.barHeight
        color: "transparent"
        // Only the bar takes the pointer; the corners let it through.
        mask: Region { item: strip }
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "eidos-slimbar"

        Theme { id: theme }

        Rectangle {
            id: strip
            width: parent.width
            height: root.barHeight
            color: theme.colors.notch

            Row {
                x: theme.spacing.md
                height: parent.height
                spacing: 8
                visible: root.activeApp.app !== ""
                Image {
                    visible: root.activeApp.icon !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16; height: 16
                    sourceSize: Qt.size(32, 32)
                    source: root.activeApp.icon
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, strip.width / 2 - 140)
                    elide: Text.ElideRight
                    text: root.activeApp.entry ? root.activeApp.entry.name : root.activeApp.app
                    color: theme.colors.primaryText
                    font.pixelSize: theme.typography.body - 1
                }
            }

            StyledText {
                id: clock
                anchors.centerIn: parent
                text: Qt.formatDateTime(root.now, "ddd d MMM    h:mm AP")
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body - 1
                font.weight: Font.DemiBold
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.calendarClicked()
                }
            }

            SlimBrightness {
                anchors.right: parent.right
                anchors.rightMargin: theme.spacing.md
                height: parent.height
                bus: root.monitors.buses[bar.modelData.name] ?? -1
            }
        }

        // Rounded screen corners, tucked under the bar.
        Repeater {
            model: root.prefs.values.corners ? 2 : 0
            Shape {
                id: corner
                required property int index
                x: index ? bar.width - width : 0
                y: root.barHeight
                width: 18; height: 18
                preferredRendererType: Shape.CurveRenderer
                transform: Scale { origin.x: 9; xScale: corner.index ? -1 : 1 }
                ShapePath {
                    strokeWidth: -1
                    fillColor: "black"
                    startX: 0; startY: 0
                    PathLine { x: 18; y: 0 }
                    PathArc { x: 0; y: 18; radiusX: 18; radiusY: 18; direction: PathArc.Counterclockwise }
                    PathLine { x: 0; y: 0 }
                }
            }
        }
    }
}
