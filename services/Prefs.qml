import QtQuick
import Quickshell
import Quickshell.Io

// User options, saved to disk whenever one changes.
Scope {
    readonly property alias values: adapter
    readonly property string style: adapter.style || (adapter.notch ? "notch" : "island")
    // While the bar shows the meters, the panels leave them out.
    readonly property bool monitorOnBar: style === "bar" && adapter.monitor && adapter.monitorBar

    // Alt+Tab belongs to KWin, so a choice here is handed to it by a script.
    // "kde" is only applied when picked, to leave System Settings in charge.
    function applySwitcher() {
        Quickshell.execDetached([Quickshell.shellPath("scripts/switcher.sh"), adapter.altTab, style])
    }
    // The top left corner overview is a KWin script too, set up the same way.
    function applyOverview() {
        Quickshell.execDetached([Quickshell.shellPath("scripts/overview.sh"), adapter.overview, style])
    }
    // KDE draws the lock screen from its own copy of ours; a script changes it.
    function applyLockScreen() {
        Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/install-lockscreen.sh"), adapter.lockScreen])
    }
    function followStyle() {
        if (adapter.altTab !== "kde") applySwitcher()
        if (adapter.overview !== "kde") applyOverview()
    }
    onStyleChanged: followStyle()
    Component.onCompleted: followStyle()

    FileView {
        path: Quickshell.statePath("settings.json")
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()

        JsonAdapter {
            id: adapter
            property bool notch: true             // used until a style is picked
            property string style: ""             // "notch", "island" or "bar"
            property bool barSpread: true         // bar: off = everything in the middle
            property bool media: true
            property bool mediaTitle: true
            property bool mediaButtons: true
            property bool clock: true
            property bool workspaces: true
            property bool notifications: true
            property bool notificationSound: true
            property bool notificationsAside: true  // quick settings: own column, or underneath
            property bool focus: false
            property bool wallpaperAccent: true
            property bool corners: true
            property bool hoverOpen: true
            property bool reserveSpace: true
            property string altTab: "cards"       // "cards", "drop" or "kde"
            property string overview: "eidos"     // "eidos" or "kde"
            property string lockScreen: "classic"   // "classic" or "island"
            property string screenshotTool: "eidos"   // "eidos" or "kde" (Spectacle)
            property bool screenshotSound: true
            property bool polkitBox: false   // Eidos's own password box instead of KDE's
            property string shutterSound: "shutter"   // "shutter" or "camera"
            property string recentEmoji: ""
            property string wallpaperFolder: ""   // empty = Pictures/Wallpapers
            property bool weather: false          // asks Open-Meteo, only when on
            property string weatherCity: ""
            property bool weatherFahrenheit: false
            property int skinTone: 0
            property bool pinsAtSide: false
            property bool monitor: true           // main switch for the system meters
            property bool monitorBar: true
            property bool monitorControls: true
            property bool monitorLauncher: true
            property bool monitorAtBottom: false  // app menu only; off = down the side
            property string sound: "notification"   // file name in sounds/
            property string pinnedApps: ""   // four slots, desktop ids split by commas
        }
    }
}
