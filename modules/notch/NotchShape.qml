import QtQuick
import QtQuick.Shapes

// Flat top that flares into the screen edge, rounded bottom corners.
Shape {
    id: root
    property color fillColor: "black"
    property real flare: 12
    property real bottomRadius: 16
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeWidth: -1
        fillColor: root.fillColor
        startX: 0; startY: 0
        PathArc { x: root.flare; y: root.flare; radiusX: root.flare; radiusY: root.flare }
        PathLine { x: root.flare; y: root.height - root.bottomRadius }
        PathArc { x: root.flare + root.bottomRadius; y: root.height; radiusX: root.bottomRadius; radiusY: root.bottomRadius; direction: PathArc.Counterclockwise }
        PathLine { x: root.width - root.flare - root.bottomRadius; y: root.height }
        PathArc { x: root.width - root.flare; y: root.height - root.bottomRadius; radiusX: root.bottomRadius; radiusY: root.bottomRadius; direction: PathArc.Counterclockwise }
        PathLine { x: root.width - root.flare; y: root.flare }
        PathArc { x: root.width; y: 0; radiusX: root.flare; radiusY: root.flare }
        PathLine { x: 0; y: 0 }
    }
}
