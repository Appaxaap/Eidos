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

    // Picks an icon for a favourite with KDE's own icon chooser, the same dialog
    // the menu editor opens: it browses the installed icon themes and returns an
    // icon name, or a file path when Browse is used. It lives here, not in the
    // launcher: the launcher is unloaded as soon as the pointer leaves it, and a
    // process owned by it would be killed while the dialog is still open.
    Process {
        id: iconPicker
        property string targetId: ""
        command: ["kdialog", "--title", "Select Icon", "--geticon", "Applications"]
        stdout: StdioCollector {
            onStreamFinished: {
                const picked = text.trim()
                if (picked.length > 0 && iconPicker.targetId.length > 0) root.setIconOverride(iconPicker.targetId, picked)
            }
        }
    }
    function pickIcon(id) {
        if (id.length === 0) return
        iconPicker.targetId = id
        iconPicker.running = true
    }

    // Same idea for the name a favourite shows: a small input box, owned here so
    // it outlives the launcher. Only the launcher's own label changes, never the
    // application's desktop file.
    Process {
        id: namePicker
        property string targetId: ""
        property string currentName: ""
        property string target: "launcher"   // "launcher" or "folder"
        command: ["kdialog", "--title", "Rename", "--inputbox",
            target === "folder" ? "Folder name" : "Name shown in the launcher",
            currentName]
        stdout: StdioCollector { id: nameOutput }
        // kdialog exits 0 for OK and 1 when Cancel is pressed.
        onExited: code => {
            if (code !== 0 || namePicker.targetId.length === 0) return
            const typed = nameOutput.text.trim()
            if (namePicker.target === "folder") root.renameLauncherFolder(namePicker.targetId, typed)
            else if (typed.length > 0) root.setNameOverride(namePicker.targetId, typed)
        }
    }
    function pickName(id, current, target) {
        if (id.length === 0) return
        namePicker.targetId = id
        namePicker.currentName = current || ""
        namePicker.target = target || "launcher"
        namePicker.running = true
    }

    // ---- app menu folders -----------------------------------------------
    // Custom folders for the app menu, kept as "id|name|id,id" chunks
    // split by semicolons. The id comes first so renaming or deleting a
    // folder survives its name changing.
    readonly property var launcherFolderList: {
        const out = []
        for (const chunk of String(root.values.launcherFolders || "").split(";")) {
            const parts = chunk.split("|")
            if (parts.length < 2 || parts[0].length === 0) continue
            const apps = parts.length > 2 ? parts[2].split(",").filter(a => a.length > 0) : []
            out.push({
                id: parts[0],
                name: parts[1],
                apps: apps,
                iconSize: parts.length > 3 ? parseInt(parts[3]) || 0 : 0,
                cols: parts.length > 4 ? parseInt(parts[4]) || 0 : 0,
                rows: parts.length > 5 ? parseInt(parts[5]) || 0 : 0,
                sort: parts.length > 6 ? parts[6] : ""
            })
        }
        return out
    }
    function writeLauncherFolders(list) {
        root.values.launcherFolders = list.map(f =>
            f.id + "|" + f.name + "|" + f.apps.join(",") + "|"
            + (f.iconSize || 0) + "|" + (f.cols || 0) + "|" + (f.rows || 0) + "|" + (f.sort || "")
        ).join(";")
    }
    function addLauncherFolder() {
        const list = launcherFolderList
        const id = "lf" + Date.now()
        list.push({ id: id, name: "New Folder", apps: [] })
        writeLauncherFolders(list)
        return id
    }
    function renameLauncherFolder(id, name) {
        const list = launcherFolderList
        const folder = list.find(f => f.id === id)
        if (!folder || !name || name.length === 0) return
        folder.name = name
        writeLauncherFolders(list)
    }
    function removeLauncherFolder(id) {
        writeLauncherFolders(launcherFolderList.filter(f => f.id !== id))
    }
    function addLauncherFolderApp(id, appId) {
        const list = launcherFolderList
        const folder = list.find(f => f.id === id)
        if (!folder || !appId || appId.length === 0 || folder.apps.includes(appId)) return
        folder.apps.push(appId)
        writeLauncherFolders(list)
    }
    function removeLauncherFolderApp(id, appId) {
        const list = launcherFolderList
        const folder = list.find(f => f.id === id)
        if (!folder) return
        folder.apps = folder.apps.filter(a => a !== appId)
        writeLauncherFolders(list)
    }
    // Per-folder grid layout, persisted in the same chunks as "icon|cols|rows|sort".
    // Empty fields fall back to the launcher's own favourites settings, so a
    // folder never hardcodes dimensions that could clash with a settings change.
    function folderLayout(id) {
        const folder = launcherFolderList.find(f => f.id === id)
        const v = values
        const iconSize = folder && folder.iconSize > 0 ? folder.iconSize : (v.launcherIconSize || 64)
        const cols = folder && folder.cols > 0 ? folder.cols : (v.launcherFavColumns || 8)
        const rows = folder && folder.rows > 0 ? folder.rows : (v.launcherFavRows || 3)
        const sort = folder && folder.sort.length > 0 ? folder.sort : (v.launcherFavSort || "custom")
        return { iconSize: Math.min(128, Math.max(48, iconSize)), cols: Math.min(24, Math.max(4, cols)), rows: Math.min(12, Math.max(1, rows)), sort: sort === "name" ? "name" : "custom" }
    }
    function setFolderLayout(id, iconSize, cols, rows, sort) {
        const list = launcherFolderList
        const folder = list.find(f => f.id === id)
        if (!folder) return
        folder.iconSize = iconSize
        folder.cols = cols
        folder.rows = rows
        folder.sort = sort
        writeLauncherFolders(list)
    }
    // Name overrides are kept as "id|name" pairs, like the icon ones.
    function setNameOverride(id, name) {
        const pairs = String(root.values.launcherNames || "")
            .split(";")
            .filter(pair => pair.length > 0 && pair.slice(0, pair.indexOf("|")) !== id)
        if (name && name.length > 0) pairs.push(id + "|" + name)
        root.values.launcherNames = pairs.join(";")
    }
    // Icon overrides are kept as "id|path" pairs, so each favourite can show a
    // picture of its own without touching the app itself.
    function setIconOverride(id, path) {
        const pairs = String(root.values.launcherIcons || "")
            .split(";")
            .filter(pair => pair.length > 0 && pair.slice(0, pair.indexOf("|")) !== id)
        if (path && path.length > 0) pairs.push(id + "|" + path)
        root.values.launcherIcons = pairs.join(";")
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
            property string launcherStyle: "eidos"   // "eidos" or "modern"
            property int launcherIconSize: 64     // modern: icon size in pixels
            property int launcherAllIconSize: 64   // modern: icon size on the all apps page, in pixels
            property int launcherFavColumns: 8    // modern: favourites page width, in columns
            property int launcherFavRows: 3       // modern: favourites page height, in rows
            property int launcherAllColumns: 8    // modern: all apps page width, in columns
            property int launcherAllRows: 4       // modern: all apps page height, in rows
            property string launcherPlacement: "mouse"   // "mouse", "center", "left", "right"
            property string launcherIcons: ""   // per-app icon overrides, "id|path" pairs split by semicolons
            property string launcherNames: ""   // per-app name overrides, "id|name" pairs split by semicolons
            property string launcherFavSort: "custom"   // "custom" (pin order) or "name" (alphabetical)
            property string launcherWelcome: ""   // greeting on the favourites page; empty means "Hi, <user>"
            // --- dock ---
            property string launcherFolders: ""        // dock launcher folders, "id|name|id,id" entries split by semicolons
            // V2 running indicator: master switch and icon-to-indicator gap (px).
           // hex colour; empty means the theme colour
            // --- keyboard shortcuts ---
            property string shortcutOverrides: ""   // "function|accel" pairs split by semicolons
            property string customShortcuts: ""     // "name|accel|command" entries split by semicolons
        }
    }
}
