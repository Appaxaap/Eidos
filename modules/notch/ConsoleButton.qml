import QtQuick
import "../../ui/components"

// The console's icon: there while a console is running, with a green dot while
// something runs in it. The music player's too, without the dot. Plain, like the icons around it.
BarIcon {
    id: root
    property bool busy: false
    code: "terminal"
    Rectangle {
        visible: root.busy
        anchors.right: parent.right; anchors.rightMargin: -width / 2
        y: Math.round((parent.height - root.tall) / 2 - height / 2)
        width: root.even(6 * root.zoom); height: width; radius: width / 2
        color: "#7FD08A"
    }
}
