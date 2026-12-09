import QtQuick
import QtQuick.Shapes
import ".."

// A ring that fills as something gets done. Below 0 the total is not known:
// a short arc goes round instead.
Item {
    id: root
    property real value: 0
    property int thickness: 3
    property color color: theme.colors.accent
    property color track: "#33333a"
    readonly property bool unknown: value < 0
    implicitWidth: 20
    implicitHeight: 20
    Theme { id: theme }

    Shape {
        id: shape
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: root.thickness
            strokeColor: root.track
            fillColor: "transparent"
            PathAngleArc { centerX: root.width / 2; centerY: root.height / 2; radiusX: (root.width - root.thickness) / 2; radiusY: (root.height - root.thickness) / 2; startAngle: 0; sweepAngle: 360 }
        }
        ShapePath {
            strokeWidth: root.thickness
            strokeColor: root.color
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: root.width / 2; centerY: root.height / 2
                radiusX: (root.width - root.thickness) / 2; radiusY: (root.height - root.thickness) / 2
                startAngle: -90
                sweepAngle: root.unknown ? 90 : Math.max(2, Math.min(1, root.value) * 360)
            }
        }
        RotationAnimation on rotation { running: root.unknown && root.visible; from: 0; to: 360; duration: 1100; loops: Animation.Infinite }
    }
}
