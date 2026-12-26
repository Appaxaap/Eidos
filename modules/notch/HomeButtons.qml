import QtQuick

// The buttons of the hover card: which there are, which show and in what
// order. Kept as one setting, "launcher,terminal,power", so that the card and
// its settings page always agree. No setting yet means the usual ones.
QtObject {
    id: root
    required property var prefs
    readonly property var catalog: [
        { id: "launcher", icon: "apps", name: "Apps" },
        { id: "controls", icon: "balanced", name: "Quick", full: "Quick settings" },
        { id: "terminal", icon: "terminal", name: "Console" },
        { id: "music", icon: "album", name: "Music", full: "Music player" },
        { id: "equalizer", icon: "equalizer", name: "Equalizer" },
        { id: "usage", icon: "memory", name: "PC usage" },
        { id: "tasks", icon: "dashboard", name: "Tasks", full: "Task manager" },
        { id: "timer", icon: "timer", name: "Timer" },
        { id: "notes", icon: "sticky_note_2", name: "Notes" },
        { id: "screenshot", icon: "crop", name: "Capture", full: "Screenshot" },
        { id: "clipboard", icon: "content_paste", name: "Clipboard" },
        { id: "settings", icon: "settings", name: "Settings" },
        { id: "power", icon: "power_settings_new", name: "Power" },
        { id: "record", icon: "record", name: "Record", full: "Record the screen" },
        { id: "sound", icon: "volume_up", name: "Sound" },
        { id: "wifi", icon: "wifi", name: "Wi-Fi" },
        { id: "bluetooth", icon: "bluetooth", name: "Bluetooth" },
        { id: "calendar", icon: "calendar_month", name: "Calendar" },
        { id: "calculator", icon: "calculate", name: "Calculator" },
        { id: "emoji", icon: "mood", name: "Emoji" },
        { id: "wallpaper", icon: "wallpaper", name: "Wallpaper" },
        { id: "lock", icon: "lock", name: "Lock", full: "Lock the screen" }
    ]
    readonly property string usual: "launcher,controls,terminal,music,equalizer,usage,tasks,timer,notes,screenshot,record,clipboard,settings,power"
    function def(id) { return catalog.find(b => b.id === id) }
    readonly property var chosen: String(prefs.values.homeButtons || usual).split(",").filter((id, i, all) => def(id) && all.indexOf(id) === i)
    // Those that can be used now.
    readonly property var shown: chosen.filter(id => id !== "terminal" || prefs.values.consoleEnabled).map(def)
    function save(list) { const next = list.join(","); prefs.values.homeButtons = next === usual ? "" : next || "none" }
    function reset() { prefs.values.homeButtons = "" }
}
