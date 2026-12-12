import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../../services"
import "../../ui"
import "../../ui/components"

// A thin bar on every monitor except the main one, which has the full Eidos.
// Left: the app in front. Middle: date and time. Right: brightness. The date
// and the brightness open a small panel on the same monitor.
Scope {
    id: root
    required property var monitors
    required property var prefs
    required property var activeApp
    property date now: new Date()
    readonly property int barHeight: 26

    // Software dimming of each monitor, 0 to 0.8, kept in the settings file.
    readonly property var dims: {
        const out = {}
        for (const part of root.prefs.values.dimLevels.split(",")) {
            const [name, level] = part.split(":")
            if (name && Number(level) > 0) out[name] = Number(level)
        }
        return out
    }
    function setDim(name, level) {
        const next = Object.assign({}, root.dims)
        if (level > 0.01) next[name] = level; else delete next[name]
        root.prefs.values.dimLevels = Object.keys(next).map(k => k + ":" + next[k].toFixed(2)).join(",")
    }

    Variants {
        model: root.monitors.others

        Scope {
            id: one
            required property var modelData
            // "" when closed, otherwise "calendar" or "brightness".
            property string open: ""
            Theme { id: theme }
            // Where on the bar it was opened from, so the panel hangs under that spot.
            property real anchorX: 0
            function toggle(page, x) {
                anchorX = x
                open = open === page ? "" : page
            }

            SlimBrightness {
                id: ddc
                bus: root.monitors.buses[one.modelData.name] ?? -1
            }

            // Software dimming: a black sheet over the whole monitor that lets the pointer through.
            PanelWindow {
                screen: one.modelData
                anchors { top: true; bottom: true; left: true; right: true }
                visible: (root.dims[one.modelData.name] ?? 0) > 0
                color: Qt.rgba(0, 0, 0, root.dims[one.modelData.name] ?? 0)
                mask: Region {}
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "eidos-dim"
            }

            PanelWindow {
                id: bar
                screen: one.modelData
                anchors { top: true; left: true; right: true }
                // Room under the bar for the rounded screen corners.
                implicitHeight: root.barHeight + 18
                exclusiveZone: root.barHeight
                color: "transparent"
                // Only the bar takes the pointer; the corners let it through.
                mask: Region { item: strip }
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "eidos-slimbar"

                Rectangle {
                    id: strip
                    width: parent.width
                    height: root.barHeight
                    color: theme.colors.notch

                    Row {
                        x: theme.spacing.md
                        height: parent.height
                        spacing: 8
                        visible: root.activeApp.app !== ""
                        Image {
                            visible: root.activeApp.icon !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16; height: 16
                            sourceSize: Qt.size(32, 32)
                            source: root.activeApp.icon
                        }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, strip.width / 2 - 140)
                            elide: Text.ElideRight
                            text: root.activeApp.entry ? root.activeApp.entry.name : root.activeApp.app
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body - 1
                        }
                    }

                    StyledText {
                        id: clock
                        anchors.centerIn: parent
                        text: Qt.formatDateTime(root.now, "ddd d MMM    h:mm AP")
                        color: theme.colors.primaryText
                        font.pixelSize: theme.typography.body - 1
                        font.weight: Font.DemiBold
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -8
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => one.toggle("calendar", mapToItem(strip, mouse.x, 0).x)
                        }
                    }

                    Glyph {
                        id: brightIcon
                        anchors.right: parent.right
                        anchors.rightMargin: theme.spacing.md
                        anchors.verticalCenter: parent.verticalCenter
                        code: "brightness_6"
                        size: 14
                        color: one.open === "brightness" ? theme.colors.primaryText : theme.colors.secondaryText
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => one.toggle("brightness", mapToItem(strip, mouse.x, 0).x)
                        }
                    }
                }

                // Rounded screen corners, tucked under the bar.
                Repeater {
                    model: root.prefs.values.corners ? 2 : 0
                    Shape {
                        id: corner
                        required property int index
                        x: index ? bar.width - width : 0
                        y: root.barHeight
                        width: 18; height: 18
                        preferredRendererType: Shape.CurveRenderer
                        transform: Scale { origin.x: 9; xScale: corner.index ? -1 : 1 }
                        ShapePath {
                            strokeWidth: -1
                            fillColor: "black"
                            startX: 0; startY: 0
                            PathLine { x: 18; y: 0 }
                            PathArc { x: 0; y: 18; radiusX: 18; radiusY: 18; direction: PathArc.Counterclockwise }
                            PathLine { x: 0; y: 0 }
                        }
                    }
                }
            }

            // The panel that the date and the brightness icon open, on this monitor.
            // It is drawn the way the main panels are: flared into the bar, same
            // colours, same morph.
            PanelWindow {
                id: panel
                screen: one.modelData
                visible: one.open !== "" || island.height > 1
                anchors { top: true; left: true }
                margins {
                    top: root.barHeight
                    left: Math.round(Math.max(0, Math.min(one.modelData.width - width, one.anchorX - width / 2)))
                }
                implicitWidth: 400
                implicitHeight: 460
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                mask: Region { item: island }
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.namespace: "eidos-slimpanel"

                // Closes a moment after the pointer has left it.
                Timer {
                    id: leave
                    interval: 900
                    onTriggered: one.open = ""
                }

                Item {
                    id: island
                    readonly property int flare: theme.notch.flare
                    readonly property int pad: theme.spacing.lg
                    readonly property real contentWidth: one.open === "calendar" ? 336 : 320
                    readonly property real contentHeight: one.open === "calendar" ? cal.implicitHeight : sliders.implicitHeight
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: one.open === "" ? 0 : flare * 2 + contentWidth
                    height: one.open === "" ? 0 : contentHeight + pad * 2
                    opacity: one.open === "" ? 0 : 1
                    Behavior on width { NumberAnimation { duration: theme.animation.morph; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
                    Behavior on height { NumberAnimation { duration: theme.animation.morph; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
                    Behavior on opacity { NumberAnimation { duration: theme.animation.fast } }

                    HoverHandler {
                        onHoveredChanged: if (hovered) leave.stop(); else if (one.open !== "") leave.restart()
                    }

                    RectangularShadow {
                        anchors.fill: parent
                        radius: 28
                        blur: 24
                        offset.y: 6
                        color: "#66000000"
                    }
                    NotchShape {
                        anchors.fill: parent
                        fillColor: theme.colors.notch
                        flare: island.flare
                        bottomRadius: 28
                    }
                    Item {
                        anchors.fill: parent
                        anchors.leftMargin: island.flare
                        anchors.rightMargin: island.flare
                        clip: true

                        CalendarView {
                            id: cal
                            x: island.pad; y: island.pad
                            width: parent.width - island.pad * 2
                            opacity: one.open === "calendar" ? 1 : 0
                            visible: opacity > 0
                            Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
                            now: root.now
                        }
                        Column {
                            id: sliders
                            x: island.pad; y: island.pad
                            width: parent.width - island.pad * 2
                            spacing: theme.spacing.sm
                            opacity: one.open === "brightness" ? 1 : 0
                            visible: opacity > 0
                            Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
                            SlimSlider {
                                width: parent.width
                                visible: ddc.available
                                code: "brightness_6"
                                label: "Brightness"
                                value: ddc.value
                                onReleased: v => ddc.send(Math.max(0.01, v))
                            }
                            SlimSlider {
                                width: parent.width
                                code: "wb_sunny"
                                label: "Dimming"
                                // The slider runs 0 to 100% of the most dimming allowed (80%).
                                value: (root.dims[one.modelData.name] ?? 0) / 0.8
                                onMoved: v => root.setDim(one.modelData.name, v * 0.8)
                            }
                        }
                    }
                }
            }
        }
    }
}
