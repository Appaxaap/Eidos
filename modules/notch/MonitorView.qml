import QtQuick
import "../../ui"
import "../../ui/components"

// Brightness and dimming of one extra monitor, opened from its slim bar.
Column {
    id: root
    required property var monitors
    required property string name
    spacing: theme.spacing.sm
    Theme { id: theme }

    function refresh() { ddc.refresh() }

    SlimBrightness {
        id: ddc
        bus: root.monitors.buses[root.name] ?? -1
    }

    SliderCard {
        width: parent.width
        visible: ddc.available
        title: "Brightness"
        code: "brightness_6"
        chevron: false
        value: ddc.value
        onMoved: v => ddc.send(Math.max(0.01, v))
    }
    SliderCard {
        width: parent.width
        title: "Dimming"
        code: "wb_sunny"
        chevron: false
        // The slider runs 0 to 100% of the most dimming allowed (80%).
        value: (root.monitors.dims[root.name] ?? 0) / 0.8
        onMoved: v => root.monitors.setDim(root.name, v * 0.8)
    }
}
