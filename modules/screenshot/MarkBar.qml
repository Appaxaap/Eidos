pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// The bar at a selection: the buttons that put marks on it, then whatever is
// put inside this (copy, save...). The options of the mark in use, how strong
// or which colour, pop out under it, or over it when there is no room.
Item {
    id: root
    property string tool: ""           // the kind a drag draws, "" for none
    property var mark: null            // the chosen mark, if any
    property string kind: ""           // whose options are shown
    property real amount: 0.5
    property string color: ""
    property bool canUndo: false
    property bool canRedo: false
    property bool over: false          // the options go above the bar
    default property alias actions: rest.data
    signal toolPicked(string kind)
    signal amountChosen(real amount, bool begin)
    signal colorChosen(string color, bool begin)
    signal undo()
    signal redo()
    signal removed()
    width: bar.width
    height: bar.height
    Theme { id: theme; host: root }

    readonly property var colors: panel.kind === "cover" ? ["#000000", "#ffffff", "#5c5c66"] : ["#ffe600", "#4cd964", "#38b6ff", "#ff5fa2", "#ff9500"]

    component Tool: Rectangle {
        id: button
        property string code
        property string label
        property bool on: false
        signal clicked()
        readonly property color ink: on ? theme.colors.background : theme.colors.primaryText
        width: content.width + 24; height: 36; radius: 18
        color: on ? theme.colors.accent : hover.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
        Row {
            id: content
            anchors.centerIn: parent
            spacing: 7
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: button.code; size: 14; color: button.ink }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: button.label; color: button.ink; font.pixelSize: theme.typography.caption }
        }
        MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: button.clicked() }
    }

    Rectangle {
        id: bar
        width: tools.width + 12; height: 48; radius: 24
        color: theme.colors.notch
        MouseArea { anchors.fill: parent }
        Row {
            id: tools
            anchors.centerIn: parent
            spacing: 6
            Repeater {
                model: [["blur", "blur_on", "Blur"], ["pixelate", "grid_on", "Pixelate"], ["highlight", "highlighter", "Highlight"], ["cover", "rectangle", "Cover"]]
                Tool {
                    required property var modelData
                    code: modelData[1]; label: modelData[2]
                    on: root.tool === modelData[0]
                    onClicked: root.toolPicked(modelData[0])
                }
            }
            IconButton { implicitWidth: 36; implicitHeight: 36; code: "undo"; opacity: root.canUndo ? 1 : 0.35; enabled: root.canUndo; onClicked: root.undo() }
            IconButton { implicitWidth: 36; implicitHeight: 36; code: "redo"; opacity: root.canRedo ? 1 : 0.35; enabled: root.canRedo; onClicked: root.redo() }
            Row { id: rest; spacing: 6 }
        }
    }

    Rectangle {
        id: panel
        readonly property bool shown: root.kind !== ""
        property string kind: ""       // stays while it slides away
        Connections { target: root; function onKindChanged() { if (root.kind !== "") panel.kind = root.kind } }
        // Slides out from the bar, and back.
        property real out: shown ? 1 : 0
        Behavior on out { enabled: !Motion.reduced; NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
        visible: out > 0
        enabled: shown
        opacity: out
        z: -1
        y: root.over ? -(height + 8) * out : (bar.height + 8) * out
        width: options.width + 28; height: 44; radius: 22
        color: theme.colors.notch
        MouseArea { anchors.fill: parent }
        Row {
            id: options
            anchors.centerIn: parent
            height: parent.height
            spacing: 12

            // How strong the blur is, or how big the squares are.
            StyledText {
                visible: panel.kind === "blur" || panel.kind === "pixelate"
                anchors.verticalCenter: parent.verticalCenter
                text: panel.kind === "pixelate" ? "Square size" : "Strength"
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
            Item {
                visible: panel.kind === "blur" || panel.kind === "pixelate"
                anchors.verticalCenter: parent.verticalCenter
                width: 170; height: 28
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width; height: 4; radius: 2
                    color: theme.colors.outlineVariant
                    Rectangle { width: parent.width * root.amount; height: 4; radius: 2; color: theme.colors.accent }
                }
                Rectangle { x: (parent.width - width) * root.amount; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 8; color: theme.colors.primaryText }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function choose(x: real, begin: bool) { root.amountChosen(Math.max(0, Math.min(1, (x - 8) / (width - 16))), begin) }
                    onPressed: event => choose(event.x, true)
                    onPositionChanged: event => { if (pressed) choose(event.x, false) }
                }
            }

            Repeater {
                model: panel.kind === "highlight" || panel.kind === "cover" ? root.colors : []
                Rectangle {
                    id: swatch
                    required property string modelData
                    readonly property bool chosen: root.color === modelData
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26; height: 26; radius: 13
                    color: "transparent"
                    border.width: 2
                    border.color: chosen ? theme.colors.primaryText : "transparent"
                    Rectangle { anchors.centerIn: parent; width: 18; height: 18; radius: 9; color: swatch.modelData; border.width: 1; border.color: theme.colors.outlineVariant }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.colorChosen(swatch.modelData, true) }
                }
            }
            // Any other colour: slide along the rainbow.
            Rectangle {
                id: rainbow
                visible: panel.kind === "highlight" || panel.kind === "cover"
                anchors.verticalCenter: parent.verticalCenter
                width: 110; height: 14; radius: 7
                readonly property bool own: visible && root.color !== "" && !root.colors.includes(root.color)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#ff0000" }
                    GradientStop { position: 0.17; color: "#ffff00" }
                    GradientStop { position: 0.33; color: "#00ff00" }
                    GradientStop { position: 0.5; color: "#00ffff" }
                    GradientStop { position: 0.67; color: "#0000ff" }
                    GradientStop { position: 0.83; color: "#ff00ff" }
                    GradientStop { position: 1; color: "#ff0000" }
                }
                Rectangle {
                    visible: rainbow.own
                    readonly property color shown: rainbow.own ? root.color : "red"
                    x: Math.max(0, shown.hsvHue) * (rainbow.width - width)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20; height: 20; radius: 10
                    color: shown
                    border.width: 2; border.color: "white"
                }
                MouseArea {
                    anchors.fill: parent; anchors.margins: -7
                    cursorShape: Qt.PointingHandCursor
                    function choose(x: real, begin: bool) {
                        const hue = Math.max(0, Math.min(0.999, (x - 7) / rainbow.width))
                        root.colorChosen(Qt.hsva(hue, 1, 1, 1).toString(), begin)
                    }
                    onPressed: event => choose(event.x, true)
                    onPositionChanged: event => { if (pressed) choose(event.x, false) }
                }
            }
            IconButton { visible: root.mark !== null; anchors.verticalCenter: parent.verticalCenter; implicitWidth: 32; implicitHeight: 32; code: "delete"; onClicked: root.removed() }
        }
    }
}
