import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// The user's picture cut to a scalloped circle.
Item {
    id: photo
    property string source
    property real size: 330
    implicitWidth: size
    implicitHeight: size

    function outline() {
        const points = [];
        for (let i = 0; i <= 240; ++i) {
            const a = 2 * Math.PI * i / 240;
            const r = size / 2 * (0.945 + 0.055 * Math.cos(12 * a));
            points.push(Qt.point(size / 2 + r * Math.cos(a), size / 2 + r * Math.sin(a)));
        }
        return points;
    }

    Shape {
        id: mask
        anchors.fill: parent
        layer.enabled: true
        layer.samples: 8
        visible: false
        ShapePath { strokeWidth: -1; fillColor: "black"; PathPolyline { path: photo.outline() } }
    }
    Shape {
        anchors.fill: parent
        visible: face.status !== Image.Ready
        ShapePath { strokeWidth: -1; fillColor: "#1AFFFFFF"; PathPolyline { path: photo.outline() } }
    }
    Glyph { anchors.centerIn: parent; code: "person"; size: photo.size * 0.4; visible: face.status !== Image.Ready }
    Image {
        id: face
        anchors.fill: parent
        source: photo.source
        sourceSize: Qt.size(512, 512)
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    MultiEffect {
        anchors.fill: parent
        source: face
        maskEnabled: true
        maskSource: mask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
        visible: face.status === Image.Ready
    }
}
