pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// The cover as a record sleeve. While music plays the record slides out of it
// and turns; without a cover the record is all there is to see.
Item {
    id: root
    property string art: ""
    property bool playing: false
    property bool moving: true              // in sight: worth turning
    property real round: 10
    property int peek: 38          // how far it comes out
    readonly property bool sleeved: art !== "" && cover.status !== Image.Error
    implicitWidth: height + peek
    Theme { id: theme; host: root }

    Item {
        id: record
        readonly property int size: root.height - 6
        width: size; height: size
        anchors.verticalCenter: parent.verticalCenter
        x: root.sleeved ? (root.playing ? root.peek + 3 : 6) : (root.width - width) / 2
        Behavior on x { enabled: !Motion.reduced; NumberAnimation { duration: 520; easing.type: Easing.OutCubic } }
        Rectangle { anchors.fill: parent; radius: width / 2; color: "#0c0c0e"; border.width: 1; border.color: "#26262a" }
        // Grooves.
        Repeater {
            model: 6
            Rectangle {
                required property int index
                anchors.centerIn: parent
                width: record.size * (0.92 - index * 0.085); height: width; radius: width / 2
                color: "transparent"
                border.width: 1
                border.color: index % 3 === 1 ? "#2c2c31" : "#1a1a1d"
            }
        }
        // The light stays where it is while the record turns under it.
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: ConicalGradient {
                    centerX: record.size / 2; centerY: record.size / 2; angle: 20
                    GradientStop { position: 0; color: "#00ffffff" }
                    GradientStop { position: 0.1; color: "#2effffff" }
                    GradientStop { position: 0.2; color: "#00ffffff" }
                    GradientStop { position: 0.5; color: "#00ffffff" }
                    GradientStop { position: 0.6; color: "#22ffffff" }
                    GradientStop { position: 0.7; color: "#00ffffff" }
                    GradientStop { position: 1; color: "#00ffffff" }
                }
                PathAngleArc { centerX: record.size / 2; centerY: record.size / 2; radiusX: record.size / 2 - 2; radiusY: radiusX; sweepAngle: 360 }
            }
        }
        Item {
            id: label
            anchors.centerIn: parent
            width: Math.round(record.size * 0.36); height: width
            Rectangle { anchors.fill: parent; radius: width / 2; color: theme.colors.accent }
            // Something to see it turn by.
            Rectangle { x: parent.width * 0.5 - 1; y: 5; width: 2; height: parent.height * 0.17; radius: 1; color: "#0c0c0e"; opacity: 0.55 }
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.72; width: parent.width * 0.42; height: 2; radius: 1; color: "#0c0c0e"; opacity: 0.45 }
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.81; width: parent.width * 0.26; height: 2; radius: 1; color: "#0c0c0e"; opacity: 0.3 }
            Rectangle { anchors.centerIn: parent; width: 7; height: 7; radius: 4; color: "#0c0c0e" }
            // By hand, at the pace of the bars: an animation that is only paused
            // would go on redrawing the panel all the same.
            Timer {
                interval: 33
                repeat: true
                running: root.moving && root.playing && !Motion.reduced
                onTriggered: label.rotation = (label.rotation + 3.4) % 360
            }
        }
    }
    ClippingRectangle {
        visible: root.sleeved
        width: root.height; height: root.height
        radius: root.round
        color: "#17171b"
        Image {
            id: cover
            anchors.fill: parent
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(width * Screen.devicePixelRatio, width * Screen.devicePixelRatio)
            mipmap: true
            asynchronous: true
            source: root.art
        }
        Rectangle { anchors.fill: parent; radius: root.round; color: "transparent"; border.width: 1; border.color: "#22ffffff" }
    }
}
