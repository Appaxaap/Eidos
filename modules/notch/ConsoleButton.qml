import QtQuick
import "../../ui/components"

// The bar's console icon: there while a console is running, with a green dot
// while something runs in it.
IconButton {
    id: root
    property bool busy: false
    implicitWidth: 28; implicitHeight: 24
    code: "terminal"
    iconSize: 18
    color: "transparent"   // plain, like the icons around it
    Rectangle {
        visible: root.busy
        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 1
        width: 6; height: 6; radius: 3
        color: "#7FD08A"
    }
}
