import QtQuick
import QtQuick.Shapes

// A sheet with one corner folded over, and lines, dots or squares on it.
Item {
    id: root
    property color paper: "#FFD873"
    property color ink: "#2E2712"
    property string pattern: "plain"
    property real fold: 18
    property real corner: 10
    property int step: 26
    property real from: 0                   // where the pattern starts
    property real scrolled: 0
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            fillColor: root.paper
            startX: root.corner; startY: 0
            PathLine { x: root.width - root.corner; y: 0 }
            PathQuad { x: root.width; y: root.corner; controlX: root.width; controlY: 0 }
            PathLine { x: root.width; y: root.height - root.fold }
            PathLine { x: root.width - root.fold; y: root.height }
            PathLine { x: root.corner; y: root.height }
            PathQuad { x: 0; y: root.height - root.corner; controlX: 0; controlY: root.height }
            PathLine { x: 0; y: root.corner }
            PathQuad { x: root.corner; y: 0; controlX: 0; controlY: 0 }
        }
        ShapePath {
            strokeWidth: -1
            fillColor: Qt.darker(root.paper, 1.22)
            startX: root.width; startY: root.height - root.fold
            PathLine { x: root.width - root.fold; y: root.height }
            PathLine { x: root.width - root.fold; y: root.height - root.fold + 5 }
            PathQuad { x: root.width - root.fold + 5; y: root.height - root.fold; controlX: root.width - root.fold; controlY: root.height - root.fold }
            PathLine { x: root.width; y: root.height - root.fold }
        }
    }
    Canvas {
        id: marks
        visible: root.pattern !== "plain"
        x: 1; y: root.from
        width: parent.width - 2; height: Math.max(0, parent.height - root.from - root.fold)
        readonly property string look: root.pattern + root.ink + root.step
        readonly property real shift: root.scrolled % root.step
        onLookChanged: requestPaint()
        onShiftChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"), s = root.step
            c.reset()
            c.strokeStyle = c.fillStyle = Qt.alpha(root.ink, root.pattern === "dots" ? 0.26 : 0.13)
            c.lineWidth = 1
            for (let y = s - shift; y < height; y += s) {
                if (root.pattern === "dots") { for (let x = s / 2; x < width; x += s) { c.beginPath(); c.arc(x, y, 1.3, 0, 7); c.fill() } }
                else { c.beginPath(); c.moveTo(0, Math.round(y) + 0.5); c.lineTo(width, Math.round(y) + 0.5); c.stroke() }
            }
            if (root.pattern === "grid") for (let x = s; x < width; x += s) { c.beginPath(); c.moveTo(Math.round(x) + 0.5, 0); c.lineTo(Math.round(x) + 0.5, height); c.stroke() }
        }
    }
}
