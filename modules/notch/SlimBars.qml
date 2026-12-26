pragma ComponentBehavior: Bound
// The linter does not know the layer window type, so it calls it uncreatable
// qmllint disable uncreatable-type
import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../../services"
import "../../ui"
import "../../ui/components"

// A thin bar on every monitor except the main one, which has the full Eidos.
// Left: the app in front. Middle: date and time. Right: brightness. The date
// and the brightness open a small panel on the same monitor.
Scope {
    id: root
    required property var monitors
    required property var prefs
    required property var activeApp
    property date now: new Date()
    readonly property int barHeight: 26

    signal pageRequested(var screen, string page, real x)
    signal keyClicked(var screen, string page, real x)

    Variants {
        model: root.prefs.values.slimBars ? root.monitors.others : []

        Scope {
            id: one
            required property var modelData
            Theme { id: theme }

            // Software dimming: a black sheet over the whole monitor that lets the pointer through.
            PanelWindow {
                screen: one.modelData
                anchors { top: true; bottom: true; left: true; right: true }
                visible: (root.monitors.dims[one.modelData.name] ?? 0) > 0
                color: Qt.rgba(0, 0, 0, root.monitors.dims[one.modelData.name] ?? 0)
                mask: Region {}
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "eidos-dim"
            }

            PanelWindow {
                id: bar
                screen: one.modelData
                anchors { top: true; left: true; right: true }
                // Room under the bar for the rounded screen corners.
                implicitHeight: root.barHeight + 18
                exclusiveZone: root.barHeight
                color: "transparent"
                // Only the bar takes the pointer; the corners let it through.
                mask: Region { item: strip }
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "eidos-slimbar"
                BackgroundEffect.blurRegion: root.prefs.values.blurBackground && root.prefs.values.backgroundTransparency > 0 ? barBlur : null

                BarRegion {
                    id: barBlur
                    width: Math.round(strip.width)
                    height: root.barHeight
                    corners: root.prefs.values.corners
                }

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
                        text: Qt.formatDateTime(root.now, "ddd d MMM    " + root.prefs.timeFormat)
                        color: theme.colors.primaryText
                        font.pixelSize: theme.typography.body - 1
                        font.weight: Font.DemiBold
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -8
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => root.pageRequested(one.modelData, "calendar", mapToItem(strip, mouse.x, 0).x)
                        }
                    }

                    Glyph {
                        id: brightIcon
                        anchors.right: parent.right
                        anchors.rightMargin: theme.spacing.md
                        anchors.verticalCenter: parent.verticalCenter
                        code: "brightness_6"
                        size: 14
                        color: theme.colors.secondaryText
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => root.pageRequested(one.modelData, "monitor", mapToItem(strip, mouse.x, 0).x)
                        }
                    }
                    KeyClicks { anchors.fill: parent; prefs: root.prefs; onAsked: (page, x) => root.keyClicked(one.modelData, page, x) }
                }

                // Rounded screen corners, tucked under the bar.
                Repeater {
                    model: root.prefs.values.corners || root.prefs.values.cornersTopOnly ? 2 : 0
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
                            fillColor: theme.colors.notch
                            startX: 0; startY: 0
                            PathLine { x: 18; y: 0 }
                            PathArc { x: 0; y: 18; radiusX: 18; radiusY: 18; direction: PathArc.Counterclockwise }
                            PathLine { x: 0; y: 0 }
                        }
                    }
                }
            }
        }
    }
}
