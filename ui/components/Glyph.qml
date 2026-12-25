import QtQuick
import QtQuick.Window
import ".."
import "../Icons.js" as Icons

// An icon, addressed by name. The box is square and the icon fills it. The
// drawing is recoloured by writing the colour into it before it is rendered.
Item {
    id: root

    required property string code
    property int size: 16
    property color color: theme.colors.primaryText

    Theme { id: theme; host: root }
    width: Math.round(size * 1.25)
    height: width

    Image {
        // Some boxes are not square; the icon stays square in the middle.
        readonly property int side: Math.min(root.width, root.height)
        anchors.centerIn: parent
        width: side
        height: side
        sourceSize: Qt.size(side * Screen.devicePixelRatio, side * Screen.devicePixelRatio)
        opacity: root.color.a
        smooth: true
        source: Icons.bodies[root.code] === undefined ? "" : "data:image/svg+xml;utf8," + encodeURIComponent(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ' + Icons.size + ' ' + Icons.size + '">'
            + Icons.bodies[root.code].replace(/currentColor/g, Qt.rgba(root.color.r, root.color.g, root.color.b, 1).toString())
            + '</svg>')
    }
}
