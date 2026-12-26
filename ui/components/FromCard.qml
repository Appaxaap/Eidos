import QtQuick
import ".."

// Where a panel opens, in a card of its own: the same row as the console's.
Rectangle {
    id: fromCard
    required property var prefs
    Theme { id: theme; host: fromCard }
    property string key
    property string middle: "middle"   // what the setting calls the middle
    width: parent.width
    height: fromRow.height + theme.spacing.xs * 2
    radius: 20
    color: theme.colors.card
    OptionRow {
        id: fromRow
        x: theme.spacing.xs; y: theme.spacing.xs
        width: parent.width - x * 2
        icon: "window"
        label: "Opens from"
        hint: "Mouse opens it where you click the bar"
        choices: [["mouse", "Mouse"], ["left", "Left"], [fromCard.middle, "Middle"], ["right", "Right"]]
        value: fromCard.prefs.values[fromCard.key] || "mouse"
        onPicked: value => fromCard.prefs.values[fromCard.key] = value
        // Clicking the row steps to the next place.
        onToggled: picked(choices[(choices.findIndex(c => c[0] === value) + 1) % choices.length][0])
    }
}
