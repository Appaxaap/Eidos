import QtQuick
import QtQuick.Shapes

// A password character: appears as a shape, then melts into a circle.
Shape {
    id: dot
    property int kind: 0
    property real morph: 0          // 0 = shape, 1 = circle
    property color fillColor: "#FFFFFF"
    preferredRendererType: Shape.CurveRenderer

    // [corners or bumps, depth of bumps (0 = polygon), rotation]
    readonly property var kinds: [
        [3, 0.1, -90], [4, 0, 0], [4, 0, 45], [5, 0, -90], [6, 0, 0],
        [4, 0.14, 0], [5, 0.11, -90], [6, 0.09, 0], [8, 0.07, 0], [10, 0.06, 0]
    ]
    readonly property int steps: 120

    // Radius at each step round the shape, from 0 to 1.
    readonly property var radii: {
        const [n, depth] = kinds[kind % kinds.length];
        const sector = 2 * Math.PI / n;
        const raw = [];
        for (let i = 0; i < steps; ++i) {
            const a = 2 * Math.PI * i / steps;
            raw.push(depth > 0 ? 1 - depth + depth * Math.cos(n * a)
                : Math.cos(sector / 2) / Math.cos((a % sector) - sector / 2));
        }
        if (depth > 0) return raw;
        // Rounds a polygon's corners: average each radius with its neighbours.
        let soft = raw;
        const reach = Math.round(steps / n * 0.22);
        for (let pass = 0; pass < 2; ++pass) {
            soft = soft.map((_, i) => {
                let sum = 0;
                for (let k = -reach; k <= reach; ++k) sum += soft[(i + k + steps) % steps];
                return sum / (2 * reach + 1);
            });
        }
        const largest = Math.max(...soft);
        return soft.map(r => r / largest);
    }

    function outline(t) {
        const turn = kinds[kind % kinds.length][2] * Math.PI / 180;
        const points = [];
        for (let i = 0; i <= steps; ++i) {
            const r = (radii[i % steps] + (0.82 - radii[i % steps]) * t) * width / 2;
            const angle = 2 * Math.PI * i / steps + turn;
            points.push(Qt.point(width / 2 + r * Math.cos(angle), height / 2 + r * Math.sin(angle)));
        }
        return points;
    }

    ShapePath {
        strokeWidth: -1
        fillColor: dot.fillColor
        PathPolyline { path: dot.outline(dot.morph) }
    }
}
