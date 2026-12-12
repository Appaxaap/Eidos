import QtQuick
import QtQuick.Shapes

// A padlock drawn with a thick handle, so it still reads as a lock when small
// (the icon set's thin one looked like a plain square). Opening lifts the handle.
Item {
    id: mark
    property bool open: false
    property color color: "#FFFFFF"
    property real lift: open ? 1 : 0
    Behavior on lift { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }

    implicitWidth: 24
    implicitHeight: 24

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: mark.color
            strokeWidth: 2.8
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            startX: 7; startY: 12
            PathLine { x: 7; y: 8 - 2 * mark.lift }
            PathArc { x: 17; y: 8 - 2 * mark.lift; radiusX: 5; radiusY: 5 }
            PathLine { x: 17; y: 12 - 5 * mark.lift }
        }
    }
    Rectangle { x: 4; y: 11; width: 16; height: 12; radius: 3.5; color: mark.color }
}
