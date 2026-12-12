import QtQuick
import "../../ui"
import "../../ui/components"

// An icon, a label, a slider and a percentage. `moved` fires while dragging,
// `released` once when let go.
Item {
    id: root
    required property string code
    required property string label
    property real value: 0
    signal moved(real value)
    signal released(real value)

    implicitWidth: 280
    implicitHeight: 40
    Theme { id: theme }

    property real shown: value
    onValueChanged: if (!area.pressed) shown = value

    Glyph {
        id: icon
        anchors.verticalCenter: parent.verticalCenter
        code: root.code
        size: 16
        color: theme.colors.secondaryText
    }
    Column {
        anchors.left: icon.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Item {
            width: parent.width; height: label.implicitHeight
            StyledText {
                id: label
                text: root.label
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.body - 3
            }
            StyledText {
                anchors.right: parent.right
                text: Math.round(root.shown * 100) + "%"
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body - 3
            }
        }
        Item {
            width: parent.width; height: 20
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 6; radius: 3
                color: theme.colors.outlineVariant
                Rectangle {
                    width: parent.width * root.shown; height: parent.height; radius: 3
                    color: theme.colors.primaryText
                }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function move(x) {
                    root.shown = Math.max(0, Math.min(1, x / width))
                    root.moved(root.shown)
                }
                onPressed: mouse => move(mouse.x)
                onPositionChanged: mouse => { if (pressed) move(mouse.x) }
                onReleased: root.released(root.shown)
            }
        }
    }
}
