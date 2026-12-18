pragma ComponentBehavior: Bound
// The linter does not know the layer window type, so it calls it uncreatable
// qmllint disable uncreatable-type

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../services"
import "../../ui"

// A pill in the gap between two tiled windows. Drag it left or right and the
// windows follow when you let go.
Scope {
    id: root
    required property var tiling
    Theme { id: theme }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property var split: {
                const list = root.tiling.splits
                for (let i = 0; i < list.length; i++)
                    if (list[i].screen === modelData.name && list[i].dir === "h") return list[i]
                return null
            }
            visible: split !== null
            anchors { left: true; right: true; top: true; bottom: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            mask: Region { item: pill }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "eidos-split"

            Rectangle {
                id: pill
                readonly property real rest: win.split ? win.split.x + win.split.w / 2 - win.modelData.x - width / 2 : 0
                width: 14
                height: 56
                y: win.split ? win.split.y + win.split.h / 2 - win.modelData.y - height / 2 : 0
                radius: width / 2
                color: drag.pressed || drag.containsMouse ? theme.colors.accent : theme.colors.outlineVariant
                border.width: 1
                border.color: theme.colors.border
                scale: drag.pressed ? theme.animation.pressScale : drag.containsMouse ? theme.animation.hoverScale : 1
                Behavior on color { ColorAnimation { duration: theme.animation.fast } }
                Behavior on scale { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutBack } }
                Behavior on x { enabled: !drag.pressed && !Motion.reduced; NumberAnimation { duration: theme.animation.spring; easing.type: Easing.OutBack } }
                Binding on x { when: !drag.pressed; value: pill.rest }

                // Three dots, so it reads as something to grab.
                Column {
                    anchors.centerIn: parent
                    spacing: 4
                    Repeater {
                        model: 3
                        Rectangle { width: 4; height: 4; radius: 2; color: Qt.alpha(theme.colors.notch, 1); opacity: 0.7 }
                    }
                }

                MouseArea {
                    id: drag
                    anchors.fill: parent
                    anchors.margins: -8
                    hoverEnabled: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.SizeHorCursor
                    drag.target: pill
                    drag.axis: Drag.XAxis
                    drag.minimumX: win.split ? win.split.x0 - win.modelData.x + win.split.span * 0.2 - pill.width / 2 : 0
                    drag.maximumX: win.split ? win.split.x0 - win.modelData.x + win.split.span * 0.8 - pill.width / 2 : 0
                    onReleased: {
                        const s = win.split
                        if (!s) return
                        const centre = pill.x + pill.width / 2 + win.modelData.x
                        root.tiling.apply(s.screen, (centre - s.w / 2 - s.x0) / (s.span - s.w))
                    }
                }
            }
        }
    }
}
