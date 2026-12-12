import QtQuick
import "../../ui"
import "../../ui/components"

// Brightness and dimming of one extra monitor, opened from its slim bar. Two
// upright sliders, the same as brightness and volume on the main controls.
Item {
    id: root
    required property var monitors
    required property string name
    implicitWidth: 136
    implicitHeight: 190
    Theme { id: theme }

    function refresh() { ddc.refresh() }

    SlimBrightness {
        id: ddc
        bus: root.monitors.buses[root.name] ?? -1
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        height: parent.height
        spacing: 12

        TallSlider {
            visible: ddc.available
            height: parent.height
            code: "brightness_6"
            chevron: false
            value: ddc.value
            onMoved: v => ddc.send(Math.max(0.01, v))
        }
        TallSlider {
            height: parent.height
            code: "wb_sunny"
            chevron: false
            // Fills to 100% at the most dimming allowed (80%).
            value: (root.monitors.dims[root.name] ?? 0) / 0.8
            onMoved: v => root.monitors.setDim(root.name, v * 0.8)
        }
    }
}
