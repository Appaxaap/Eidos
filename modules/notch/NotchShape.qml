import QtQuick
import QtQuick.Shapes

// Flat edge that flares into the screen edge, rounded corners on the inner side.
// The path is authored in a horizontal frame (flat edge along the top, rounded
// corners at the bottom) and then mapped into the item frame: rotated 180
// degrees for a bottom dock, -90 for a left dock, +90 for a right dock, so the
// flat edge sits against the screen edge and the rounded corners face inwards.
Shape {
    id: root
    property color fillColor: "black"
    property real flare: 12
    property real bottomRadius: 16
    property bool vertical: false
    property bool flip: false
    // The dock hangs off the bottom edge, so its flat edge is at the bottom and
    // the authored frame has to be turned 180 degrees. The top bar is the other
    // way round: flat edge at the top, rounded corners below, no rotation.
    property bool inverted: true
    preferredRendererType: Shape.CurveRenderer

    // Authored frame. For a vertical dock the frame is height x width, so the
    // flat edge ends up running along the screen edge.
    readonly property real pathW: root.vertical ? root.height : root.width
    readonly property real pathH: root.vertical ? root.width : root.height
    readonly property real angle: root.vertical
        ? (root.flip ? 90 : -90)
        : (root.inverted ? 180 : 0)

    function mapX(x, y) {
        const a = root.angle * Math.PI / 180
        const dx = x - root.pathW / 2
        const dy = y - root.pathH / 2
        return dx * Math.cos(a) - dy * Math.sin(a) + root.width / 2
    }
    function mapY(x, y) {
        const a = root.angle * Math.PI / 180
        const dx = x - root.pathW / 2
        const dy = y - root.pathH / 2
        return dx * Math.sin(a) + dy * Math.cos(a) + root.height / 2
    }

    ShapePath {
        strokeWidth: -1
        fillColor: root.fillColor
        startX: root.mapX(0, 0)
        startY: root.mapY(0, 0)
        PathArc {
            x: root.mapX(root.flare, root.flare)
            y: root.mapY(root.flare, root.flare)
            radiusX: root.flare; radiusY: root.flare
        }
        PathLine {
            x: root.mapX(root.flare, root.pathH - root.bottomRadius)
            y: root.mapY(root.flare, root.pathH - root.bottomRadius)
        }
        PathArc {
            x: root.mapX(root.flare + root.bottomRadius, root.pathH)
            y: root.mapY(root.flare + root.bottomRadius, root.pathH)
            radiusX: root.bottomRadius; radiusY: root.bottomRadius
            direction: PathArc.Counterclockwise
        }
        PathLine {
            x: root.mapX(root.pathW - root.flare - root.bottomRadius, root.pathH)
            y: root.mapY(root.pathW - root.flare - root.bottomRadius, root.pathH)
        }
        PathArc {
            x: root.mapX(root.pathW - root.flare, root.pathH - root.bottomRadius)
            y: root.mapY(root.pathW - root.flare, root.pathH - root.bottomRadius)
            radiusX: root.bottomRadius; radiusY: root.bottomRadius
            direction: PathArc.Counterclockwise
        }
        PathLine {
            x: root.mapX(root.pathW - root.flare, root.flare)
            y: root.mapY(root.pathW - root.flare, root.flare)
        }
        PathArc {
            x: root.mapX(root.pathW, 0)
            y: root.mapY(root.pathW, 0)
            radiusX: root.flare; radiusY: root.flare
        }
        PathLine {
            x: root.mapX(0, 0)
            y: root.mapY(0, 0)
        }
    }
}
