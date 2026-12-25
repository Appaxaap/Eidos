import QtQuick
import ".."

// The bell and how many notifications are waiting, in the clock's text style.
Row {
    id: root
    property int count: 0
    property bool quiet: false             // do not disturb
    property real zoom: 1
    Theme { id: theme; host: root; zoom: root.zoom }
    spacing: theme.z(5)
    // Clicks go to what is behind it, like the rest of the bar.
    BarIcon { enabled: false; anchors.verticalCenter: parent.verticalCenter; zoom: root.zoom; code: root.quiet ? "notifications_off" : "notifications" }
    StyledText { anchors.verticalCenter: parent.verticalCenter; width: Math.ceil(implicitWidth); text: root.count; color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.DemiBold }
}
