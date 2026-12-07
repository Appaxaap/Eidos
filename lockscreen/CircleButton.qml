import QtQuick

// Round icon button. Transparent until hovered unless filled.
Rectangle {
    id: button
    property string code
    property string label
    property int size: 32
    property bool highlighted: false
    property bool filled: false
    signal clicked()

    implicitWidth: size
    implicitHeight: size
    radius: size / 2
    color: highlighted ? "#FFFFFF" : (area.containsMouse || activeFocus ? "#33FFFFFF" : (filled ? "#1AFFFFFF" : "transparent"))
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: label
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()

    Glyph {
        anchors.centerIn: parent
        code: button.code
        size: Math.round(button.size * 0.5)
        color: button.highlighted ? "#000000" : (area.containsMouse || button.filled ? "#FFFFFF" : "#99FFFFFF")
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
