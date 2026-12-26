import QtQuick
import "../../ui"
import "../../ui/components"

// Edit mode in Settings: its switch, and everything back to its usual place.
Rectangle {
    id: root
    required property var prefs
    readonly property string key: prefs.style === "bar" && prefs.values.barSpread ? "barLayout" : "pillLayout"
    readonly property string place: prefs.style === "bar" ? "bar" : prefs.style === "notch" ? "notch" : "island"
    Theme { id: theme; host: root }
    width: parent ? parent.width : 0
    height: column.height + theme.spacing.xs * 2
    radius: 20
    color: theme.colors.card
    Column {
        id: column
        x: theme.spacing.xs; y: theme.spacing.xs
        width: parent.width - x * 2
        OptionRow {
            width: parent.width
            icon: "edit"
            label: "Edit mode"
            hint: "Drag what is on the " + root.place + " to another spot, or its lower edge to change its height. The dot under AM or PM on the hover card does the same"
            checked: root.prefs.editing
            onToggled: root.prefs.editing = !root.prefs.editing
        }
        Item {
            visible: root.prefs.values[root.key] !== ""
            width: parent.width; height: 34
            TextLink { anchors.verticalCenter: parent.verticalCenter; x: 68; text: "Put everything back in its usual place"; onClicked: root.prefs.values[root.key] = "" }
        }
    }
}
