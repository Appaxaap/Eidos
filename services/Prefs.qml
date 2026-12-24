pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../ui"

// User options, saved to disk whenever one changes.
Scope {
    id: root
    readonly property alias values: adapter
    Binding { target: Motion; property: "reduced"; value: root.values.reduceMotion }
    readonly property string style: root.values.style || (root.values.notch ? "notch" : "island")
    readonly property string timeFormat: values.clock24 ? "HH:mm" : "h:mm AP"
    readonly property bool calendarLinked: values.calendarLink.trim() !== ""
    // The calendar panel is wider with the agenda beside the month.
    readonly property bool agenda: calendarLinked && values.calendarAgenda
    // Which of the meters to show, by name.
    readonly property var shownMeters: ({ cpu: values.monitorCpu, ram: values.monitorRam, disk: values.monitorDisk, net: values.monitorNetwork })
    readonly property bool anyMeter: values.monitorCpu || values.monitorRam || values.monitorDisk || values.monitorNetwork
    // While the bar shows the meters, the panels leave them out.
    readonly property bool monitorOnBar: style === "bar" && values.monitor && anyMeter && values.monitorBar
    // The colour the bar is drawn in, handed to the KWin scripts that draw
    // Alt+Tab and the overview, which cannot read our colours themselves.
    readonly property string kwinBackground: root.values.background === "wallpaper" ? String(Accent.darkTint) : root.values.background

    // EIDOS_TEST=1: a copy of Eidos run to try something out (offscreen). It
    // must never hand its settings to KWin or the lock screen, or it would
    // replace the real ones with its defaults.
    readonly property bool testing: Quickshell.env("EIDOS_TEST") === "1"

    // Alt+Tab belongs to KWin, so a choice here is handed to it by a script.
    // "kde" is only applied when picked, to leave System Settings in charge.
    function applySwitcher() {
        if (testing) return
        Quickshell.execDetached([Quickshell.shellPath("scripts/switcher.sh"), root.values.altTab, style, root.kwinBackground])
    }
    // The top left corner overview is a KWin script too, set up the same way.
    function applyOverview() {
        if (testing) return
        Quickshell.execDetached([Quickshell.shellPath("scripts/overview.sh"), root.values.overview, style, root.kwinBackground])
    }
    // The minimize animation is a KWin effect too; minimize.sh installs ours
    // aimed at the chosen edge, or gives KDE's own back when both are off.
    function applyMinimize() {
        if (testing) return
        Quickshell.execDetached([Quickshell.shellPath("scripts/minimize.sh"),
            root.values.minimizeBottom ? "bottom" : root.values.minimizeTop ? "top" : "off"])
    }
    // KDE draws the lock screen from its own copy of ours; a script changes it.
    function applyLockScreen() {
        if (testing) return
        Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/install-lockscreen.sh"), root.values.lockScreen, String(values.clock24)])
    }
    // Keeps the installed lock screen's clock like ours, without changing its design.
    function matchLockClock() {
        if (testing) return
        if (root.installedLock === "" || lockPanel.text().includes("clock24: true") === values.clock24) return
        Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/install-lockscreen.sh"), root.installedLock, String(values.clock24)])
    }
    onTimeFormatChanged: root.matchLockClock()
    function followStyle() {
        if (root.values.altTab !== "kde") applySwitcher()
        if (root.values.overview !== "kde") applyOverview()
    }
    onStyleChanged: followStyle()
    onKwinBackgroundChanged: followStyle()
    Component.onCompleted: followStyle()

    // The design can also be picked from the command line (install-lockscreen.sh),
    // so Settings shows the one KDE actually uses rather than the saved choice.
    // Only read, never saved: writing settings while they load loses them.
    // While a Plasma update has set ours aside, no design is in use.
    readonly property string lockScreen: lockPaused ? "" : installedLock || root.values.lockScreen
    property string installedLock: ""
    // "6.8 6.9": the Plasma versions before and after the update that set ours aside.
    property string lockPaused: ""
    readonly property string lockPackage: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share")
        + "/plasma/shells/org.kde.plasma.desktop"
    function checkLockScreen() { lockPanel.reload(); lockPause.reload() }   // when Settings opens
    FileView {
        id: lockPause
        path: root.lockPackage + "/paused"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.lockPaused = text().trim()
        onLoadFailed: root.lockPaused = ""
    }
    FileView {
        id: lockPanel
        path: root.lockPackage + "/contents/lockscreen/Panel.qml"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            root.installedLock = text().indexOf("IslandPanel") >= 0 ? "island"
                : text().indexOf("LockPanel") >= 0 ? "classic" : ""
            root.matchLockClock()
        }
        onLoadFailed: root.installedLock = ""
    }

    FileView {
        path: Quickshell.statePath("settings.json")
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        // The file is read after the shell starts, so the saved Alt+Tab and
        // overview choices are only known once it has loaded. Apply them then,
        // or the defaults would be written over the saved ones.
        onLoaded: root.followStyle()

        JsonAdapter {
            id: adapter
            property bool notch: true             // used until a style is picked
            property string style: ""             // "notch", "island" or "bar"
            property bool barSpread: true         // bar: off = everything in the middle
            property bool media: true
            property bool mediaTitle: true
            property bool mediaButtons: true
            property bool privacyDots: true
            property bool liveActivities: true
            property string calendarLink: ""
            property bool calendarDots: true      // calendar panel: dots under days with events
            property bool calendarAgenda: true    // calendar panel: the events of the day clicked
            property bool clock: true
            property bool clock24: false
            property bool workspaces: true
            property bool notifications: true
            property bool notificationSound: true
            property bool barNotifications: true  // bar: the bell and how many are waiting
            property bool barMeters: true         // bar: processor and memory, on the left
            property bool barNetSpeed: true       // bar: download and upload speed, on the right
            property bool barWifi: true           // bar: status icons on the right, each on its own
            property bool barBluetooth: true
            property bool barSound: true
            property bool barBattery: true
            property bool quickWifi: true         // quick settings buttons, each on its own
            property bool quickBluetooth: true
            property bool quickFocus: true
            property bool quickNight: true
            property bool notificationsAside: true  // quick settings: own column, or underneath
            property bool focus: false
            property bool wallpaperAccent: true
            property string background: "#000000"   // any colour, or "wallpaper" for a dark accent
            property real topScale: 1.0
            // The Font card: the text on the notch, island and bar.
            property bool topFontCustom: false
            property string topFontFamily: ""
            property int topFontWeight: -1            // -1: each keeps its own
            property bool topFontItalic: false
            property bool topFontUnderline: false
            property bool topFontStrike: false
            property string topFontCaps: ""           // "", "upper", "small"
            property real topFontSize: 1.0            // 0.7 to 1.5
            property real topFontSpacing: 0.0         // -1 to 3 px               // size of the notch, island or bar and all in it; 0.8 to 1.6
            property real backgroundTransparency: 0.0 // 0 = opaque, 1 = no background
            property bool blurBackground: false   // KWin blurs what is behind a see-through bar or panel
            property string cardColor: ""             // cards: "" = a shade lighter than the background, a hex colour, or "wallpaper"
            property real cardTransparency: 0.0       // cards only, on top of backgroundTransparency; 0 to 1
            property string micChipColor: ""          // the bar's "mic on" chip: "" = a shade lighter than the background, a hex colour, or "wallpaper"
            property real micChipTransparency: 0.0    // the mic chip only, on top of backgroundTransparency; 0 to 1
            property bool corners: true
            property bool cornersTopOnly: false   // round the top corners only, none at the bottom
            property bool minimizeBottom: false   // minimized windows shrink to the bottom centre (Eidos KWin effect)
            property bool minimizeTop: false      // ... or to the top centre; both off leaves KDE's own animation
            property bool modernSettings: false   // settings open out of the notch, not in a window
            property bool reduceMotion: false     // panels move the plain, older way
            property bool slimBars: true          // a slim bar on the other monitors
            property bool hoverOpen: true
            property bool reserveSpace: true
            property bool autohide: false         // off by default: the notch and island stay put unless asked
            property string altTab: "cards"       // "cards", "drop" or "kde"
            property string overview: "eidos"     // "eidos" or "kde"
            property string lockScreen: "classic"   // "classic" or "island"
            property string screenshotTool: "eidos"   // "eidos" or "kde" (Spectacle)
            property bool screenshotSound: true
            property bool recordSound: true       // recordings include what the computer plays
            property bool recordMic: false        // and the microphone
            property bool polkitBox: false   // Eidos's own password box instead of KDE's
            property bool clipboardMemory: true    // clipboard history in memory only, never on disk
            property bool clipboardClearOnLock: true   // unpinned clipboard history is cleared when the screen locks
            property string shutterSound: "shutter"   // "shutter" or "camera"
            property string recentEmoji: ""
            property string dimLevels: ""         // software dimming per extra monitor, "HDMI-A-1:0.3,..."
            property string wallpaperFolder: ""   // empty = Pictures/Wallpapers
            property bool weather: false          // asks Open-Meteo, only when on
            property string weatherCity: ""
            property bool weatherFahrenheit: false
            property int skinTone: 0
            property bool pinsAtSide: false
            property bool monitor: true           // main switch for the system meters
            property bool monitorCpu: true
            property bool monitorRam: true
            property bool monitorDisk: true
            property bool monitorNetwork: true    // download and upload speed beside the meters
            property bool monitorBar: true
            property bool monitorControls: true
            property bool monitorLauncher: true
            property bool monitorAtBottom: false  // app menu only; off = down the side
            property string sound: "notification"   // file name in sounds/
            property string pinnedApps: ""   // up to eight slots, desktop ids split by commas
            // --- dock ---
            // V2 running indicator: master switch and icon-to-indicator gap (px).
           // hex colour; empty means the theme colour
            // --- keyboard shortcuts ---
            property string shortcutOverrides: ""   // "function|accel" pairs split by semicolons
            property string customShortcuts: ""     // "name|accel|command" entries split by semicolons
        }
    }
}
