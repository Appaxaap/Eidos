pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../../ui"

// Rounded corners in the bar's colour over every screen, above all windows, click-through.
Scope {
    id: root
    property int radius: 23
    property bool topOnly: false   // leave the bottom corners square
    Theme { id: theme }

    component Corner: PanelWindow {
        id: corner
        property bool atRight: false
        property bool atBottom: false
        anchors { left: !atRight; right: atRight; top: !atBottom; bottom: atBottom }
        implicitWidth: root.radius
        implicitHeight: root.radius
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "eidos-corner"

        // Drawn as the top left corner, mirrored for the other three.
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            transform: Scale {
                origin.x: root.radius / 2
                origin.y: root.radius / 2
                xScale: corner.atRight ? -1 : 1
                yScale: corner.atBottom ? -1 : 1
            }
            ShapePath {
                strokeWidth: -1
                fillColor: theme.colors.notch
                startX: 0; startY: 0
                PathLine { x: root.radius; y: 0 }
                PathArc { x: 0; y: root.radius; radiusX: root.radius; radiusY: root.radius; direction: PathArc.Counterclockwise }
                PathLine { x: 0; y: 0 }
            }
        }
    }

    Variants {
        model: Quickshell.screens
        Scope {
            id: perScreen
            required property var modelData
            Corner { screen: perScreen.modelData }
            Corner { screen: perScreen.modelData; atRight: true }
            // The bottom corners are left out when only the top is rounded.
            LazyLoader {
                active: !root.topOnly
                Scope {
                    Corner { screen: perScreen.modelData; atBottom: true }
                    Corner { screen: perScreen.modelData; atRight: true; atBottom: true }
                }
            }
        }
    }
}
