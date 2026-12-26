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
    // Edit mode is on: things on the bar, notch or island can be dragged around.
    property bool editing: false
    // The settings page to open on, by its title; whichever settings open take it.
    property string wantedPage: ""
    // The console's size until it is given another: room for its whole welcome screen.
    readonly property int consoleWide: 1282
    readonly property int consoleTall: 1087
    readonly property string style: root.values.style || (root.values.notch ? "notch" : "island")
    // Pixel style's starting tiles (quickTiles "" means these).
    readonly property var quickTilesStarting: ["wifi", "bluetooth", "focus", "night", "sound", "mic", "caffeine", "usage", "tasks", "power",
        "equalizer", "music", "notes", "screenshot", "clipboard", "calculator", "timer", "lock", "emoji", "wallpaper"]
    // Your own Pixel tiles: [{ id, title, sub, icon (a picture's path or ""), kind ("file", "folder" or "web"), target }].
    readonly property var customTiles: {
        let list = []
        try { list = JSON.parse(root.values.pixelCustomTiles || "[]") } catch (e) {}
        return Array.isArray(list) ? list : []
    }
    readonly property string timeFormat: values.clock24 ? "HH:mm" : "h:mm AP"
    readonly property bool calendarLinked: values.calendarLink.trim() !== ""
    // The calendar panel is wider with the agenda beside the month.
    readonly property bool agenda: calendarLinked && values.calendarAgenda
    // Which of the meters to show, by name.
    readonly property var shownMeters: ({ cpu: values.monitorCpu, gpu: values.monitorGpu, ram: values.monitorRam, disk: values.monitorDisk, net: values.monitorNetwork })
    readonly property bool anyMeter: values.monitorCpu || values.monitorGpu || values.monitorUptime || values.monitorRam || values.monitorDisk || values.monitorNetwork
    // While the bar shows the meters, the panels leave them out.
    // Where screenshots and recordings go unless another folder is chosen.
    readonly property string usualScreenshots: (Quickshell.env("XDG_PICTURES_DIR") || Quickshell.env("HOME") + "/Pictures") + "/Screenshots"
    readonly property string usualRecordings: (Quickshell.env("XDG_VIDEOS_DIR") || Quickshell.env("HOME") + "/Videos") + "/Screencasts"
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

    // The colour window (Cancel prints nothing) and KDE's folder window. They
    // live here for the same reason as the icon chooser below: a click in them
    // closes the panel they were opened from, which must not close them too.
    readonly property bool picking: colourPicker.running || wallpaperPicker.running
    Process {
        id: colourPicker
        property string key: ""
        property string title: ""
        property string start: ""
        command: [Quickshell.shellPath("scripts/colour-picker.sh"), "--title", title, "--getcolor", "--default", start]
        stdout: StdioCollector { onStreamFinished: { const picked = text.trim(); if (/^#[0-9a-f]{6}$/i.test(picked)) root.values[colourPicker.key] = picked } }
    }
    function pickColour(key, title, start) {
        if (picking) return
        colourPicker.key = key
        colourPicker.title = title
        colourPicker.start = String(start)
        colourPicker.running = true
    }
    Process {
        id: wallpaperPicker
        property string start: ""
        command: ["kdialog", "--title", "Choose your wallpaper folder", "--getexistingdirectory", start]
        stdout: StdioCollector { onStreamFinished: { const path = text.trim(); if (path !== "") root.values.wallpaperFolder = path } }
    }
    function pickWallpaperFolder(start) {
        if (picking) return
        wallpaperPicker.start = start
        wallpaperPicker.running = true
    }

    // Picks an icon for a favourite with KDE's own icon chooser, the same dialog
    // the menu editor opens: it browses the installed icon themes and returns an
    // icon name, or a file path when Browse is used. It lives here, not in the
    // launcher: the launcher is unloaded as soon as the pointer leaves it, and a
    // process owned by it would be killed while the dialog is still open.
    Process {
        id: iconPicker
        property string targetId: ""
        property string target: "launcher"   // "launcher" or "dock"
        command: ["kdialog", "--title", "Select Icon", "--geticon", "Applications"]
        stdout: StdioCollector {
            onStreamFinished: {
                const picked = text.trim()
                if (picked.length > 0 && iconPicker.targetId.length > 0) {
                    if (iconPicker.target === "dock")
                        root.setDockIconOverride(iconPicker.targetId, picked)
                    else
                        root.setIconOverride(iconPicker.targetId, picked)
                }
            }
        }
    }
    function pickIcon(id, target) {
        if (id.length === 0) return
        iconPicker.targetId = id
        iconPicker.target = target || "launcher"
        iconPicker.running = true
    }

    // Same idea for the name a favourite shows: a small input box, owned here so
    // it outlives the launcher. Only the launcher's own label changes, never the
    // application's desktop file.
    Process {
        id: namePicker
        property string targetId: ""
        property string currentName: ""
        property string target: "launcher"   // "launcher", "dock" or "folder"
        command: ["kdialog", "--title", "Rename", "--inputbox",
            target === "dock" ? "Name shown in the dock"
                : target === "folder" ? "Folder name" : "Name shown in the launcher",
            currentName]
        stdout: StdioCollector { id: nameOutput }
        // kdialog exits 0 for OK and 1 when Cancel is pressed, so an OK with an
        // empty or blank field is a real answer: the dock tile shows no title.
        onExited: code => {
            if (code !== 0 || namePicker.targetId.length === 0) return
            const typed = nameOutput.text.trim()
            if (namePicker.target === "dock") root.setDockNameOverride(namePicker.targetId, typed)
            else if (namePicker.target === "folder") root.renameLauncherFolder(namePicker.targetId, typed)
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

    // ---- dock launcher folders ------------------------------------------
    // Custom folders for the dock's app menu, kept as "id|name|id,id" chunks
    // split by semicolons. The id comes first so renaming or deleting a
    // folder survives its name changing. The dock's own tiles (dockFolders)
    // are keyed by name and stay untouched.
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
    // Pinning a custom folder to the dock: one "cfolder:<id>" entry in the
    // dock's own item list, kept here so the launcher page and the dock use
    // the same writers.
    function addDockFolder(id) {
        const list = String(root.values.dockItems || "").split(",").filter(s => s.length > 0)
        const key = "cfolder:" + id
        if (id.length === 0 || list.includes(key)) return
        list.push(key)
        root.values.dockItems = list.join(",")
    }
    function removeDockFolder(id) {
        const list = String(root.values.dockItems || "").split(",").filter(s => s.length > 0 && s !== "cfolder:" + id)
        root.values.dockItems = list.join(",")
    }
    function dockListFolder(id) {
        return String(root.values.dockItems || "").split(",").includes("cfolder:" + id)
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
    // The dock keeps its own overrides, so a picture picked for the dock never
    // changes what the launcher shows, and the other way round.
    function setDockIconOverride(id, path) {
        const pairs = String(root.values.dockIconOverrides || "")
            .split(";")
            .filter(pair => pair.length > 0 && pair.slice(0, pair.indexOf("|")) !== id)
        if (path && path.length > 0) pairs.push(id + "|" + path)
        root.values.dockIconOverrides = pairs.join(";")
    }
    // A blank name is stored as the pair "id|" on purpose: it is the "no title"
    // choice, so the dock tile shows no name in its tooltip.
    function setDockNameOverride(id, name) {
        const pairs = String(root.values.dockNames || "")
            .split(";")
            .filter(pair => pair.length > 0 && pair.slice(0, pair.indexOf("|")) !== id)
        pairs.push(id + "|" + String(name || ""))
        root.values.dockNames = pairs.join(";")
    }
    // ---- Pictures kept in Eidos's own folder ---------------------------------
    // A picture picked from anywhere else (a custom dock or launcher icon, an
    // App tile's icon file) is copied into icons/ here, and the setting points
    // at the copy. So backups hold the pictures themselves, and taken to another
    // computer, or with the original moved or deleted, nothing goes missing.
    // Checked at start and whenever those settings change; copies no longer
    // used are cleared away.
    readonly property string iconFolder: Quickshell.statePath("icons")
    readonly property string tileFolder: Quickshell.statePath("tile-icons")
    function ownPicture(path) { return path.startsWith(iconFolder + "/") || path.startsWith(tileFolder + "/") }
    function isFile(path) { return /^\/.+\.(png|svg|svgz|jpe?g|webp|ico|xpm|gif|bmp)$/i.test(path) }
    // The same picture always gets the same name: a short code from where it
    // was, then its own name.
    function keptName(path) {
        let h = 5381
        for (let i = 0; i < path.length; i++) h = ((h * 33) ^ path.charCodeAt(i)) >>> 0
        return h.toString(16) + "-" + path.split("/").pop().replace(/[^A-Za-z0-9._-]/g, "_")
    }
    // Every picture path in use, from the three settings that hold them.
    function picturePaths() {
        const found = []
        for (const key of ["launcherIcons", "dockIconOverrides"])
            for (const pair of String(root.values[key] || "").split(";")) {
                const path = pair.slice(pair.indexOf("|") + 1)
                if (pair.includes("|") && isFile(path)) found.push(path)
            }
        for (const t of customTiles) if (t.appIcon && isFile(String(t.appIcon))) found.push(String(t.appIcon))
        return found
    }
    // Copies outside pictures in. Settings written a moment ago can still read
    // as before, so nothing is cleared here: see clearUnused.
    function keepPictures() {
        if (keeper.running) { keepAgain.restart(); return }
        const outside = [...new Set(picturePaths().filter(p => !ownPicture(p)))]
        clearLater.restart()
        if (outside.length === 0) return
        const pairs = []
        for (const p of outside) pairs.push(p, iconFolder + "/" + keptName(p))
        // Prints "ok <path>" for each one copied.
        keeper.command = ["sh", "-c",
            'dir="$1"; shift; mkdir -p "$dir" || exit 0\n' +
            'while [ $# -ge 2 ]; do [ -f "$1" ] && cp -f "$1" "$2" && echo "ok $1"; shift 2; done',
            "sh", iconFolder].concat(pairs)
        keeper.running = true
    }
    // With the copies made, the settings point at them, one setting at a time
    // a moment apart (several written at once can lose one).
    property var copied: []
    property var toPoint: []
    function pointAtCopies(list) {
        if (list.length === 0) return
        copied = list
        toPoint = ["launcherIcons", "dockIconOverrides", "pixelCustomTiles"]
        pointNext.start()
    }
    function movedPath(path) { return copied.includes(path) ? iconFolder + "/" + keptName(path) : path }
    Timer {
        id: pointNext
        interval: 250
        onTriggered: {
            const key = root.toPoint[0]
            root.toPoint = root.toPoint.slice(1)
            if (key === "pixelCustomTiles") {
                const tiles = root.customTiles
                if (tiles.some(t => t.appIcon && root.copied.includes(String(t.appIcon))))
                    adapter.pixelCustomTiles = JSON.stringify(tiles.map(t => Object.assign({}, t, { appIcon: t.appIcon ? root.movedPath(String(t.appIcon)) : t.appIcon })))
            } else if (key) {
                const before = String(adapter[key] || "")
                const after = before.split(";").map(pair => {
                    const at = pair.indexOf("|")
                    return at < 0 ? pair : pair.slice(0, at + 1) + root.movedPath(pair.slice(at + 1))
                }).join(";")
                if (after !== before) adapter[key] = after
            }
            if (root.toPoint.length > 0) restart()
        }
    }
    // Copies no setting uses any more go, once things have been still for a
    // while, and only if two looks a second apart agree.
    Timer { id: clearLater; interval: 3000; onTriggered: root.clearUnused() }
    property var firstLook: null
    function usedNames() {
        return picturePaths().filter(ownPicture).filter(p => p.startsWith(iconFolder + "/")).map(p => p.split("/").pop()).sort().join("|")
    }
    function clearUnused() {
        if (keeper.running || pointNext.running || keepAgain.running) { clearLater.restart(); return }
        firstLook = usedNames()
        secondLook.restart()
    }
    Timer {
        id: secondLook
        interval: 1000
        onTriggered: {
            const used = root.usedNames()
            // Outside pictures still to be copied: not yet, they will be named after.
            const pending = root.picturePaths().some(p => !root.ownPicture(p))
            if (used !== root.firstLook || pending || keepAgain.running) { clearLater.restart(); return }
            sweeper.command = ["sh", "-c",
                'dir="$1"; used="$2"; for f in "$dir"/*; do [ -e "$f" ] || continue; case "|$used|" in *"|${f##*/}|"*) ;; *) rm -f "$f" ;; esac; done',
                "sh", root.iconFolder, used]
            sweeper.running = true
        }
    }
    Process { id: sweeper }
    Process {
        id: keeper
        stdout: StdioCollector {
            onStreamFinished: root.pointAtCopies(text.split("\n").filter(l => l.startsWith("ok ")).map(l => l.slice(3)))
        }
    }
    Timer { id: keepAgain; interval: 400; onTriggered: root.keepPictures() }
    Connections {
        target: adapter
        function onLauncherIconsChanged() { keepAgain.restart() }
        function onDockIconOverridesChanged() { keepAgain.restart() }
        function onPixelCustomTilesChanged() { keepAgain.restart() }
    }

    // Forgets the dock name entirely, so the tile goes back to the app's own name.
    function clearDockNameOverride(id) {
        const pairs = String(root.values.dockNames || "")
            .split(";")
            .filter(pair => pair.length > 0 && pair.slice(0, pair.indexOf("|")) !== id)
        root.values.dockNames = pairs.join(";")
    }

    FileView {
        path: Quickshell.statePath("settings.json")
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        // The file is read after the shell starts, so the saved Alt+Tab and
        // overview choices are only known once it has loaded. Apply them then,
        // or the defaults would be written over the saved ones.
        onLoaded: { root.followStyle(); keepAgain.restart() }

        JsonAdapter {
            id: adapter
            property bool notch: true             // used until a style is picked
            property string style: ""             // "notch", "island" or "bar"
            property string barLayout: ""         // edit mode: "left|middle|right", see modules/notch/Arranger.qml; "" the usual places
            property string pillLayout: ""        // the same for the notch and island, which have one zone
            property bool groupLines: false       // a faint line between the groups on the bar, notch and island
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
            property string notificationStay: "5"        // seconds a pop-up stays; "never" goes only when closed
            property string notificationShape: "auto"    // that card: "notch" hangs from the top, "island" floats, "auto" as the top bar style
            property string notificationBeside: "auto"   // while a panel is open: "auto", "left", "right" or "off"
            property bool barNotifications: true  // bar: the bell and how many are waiting
            property bool barWifi: true           // bar: status icons on the right, each on its own
            property bool barBluetooth: true
            property bool barSound: true
            property bool barBattery: true
            property bool quickWifi: true         // quick settings buttons, each on its own
            property bool quickBluetooth: true
            property bool quickFocus: true
            property bool quickNight: true
            property string quickStyle: "default"     // quick settings look: "default" or "pixel"
            property string pixelCardColor: ""        // Pixel style's tiles and cards: "" the plain shade, "wallpaper", or a colour
            property string pixelHighlight: ""        // Pixel style's lit tiles and bars: "" the accent, or a colour
            property real pixelCardTransparency: 0.0       // Pixel style's cards, on top of backgroundTransparency; 0 to 1
            property real pixelHighlightTransparency: 0.0  // Pixel style's highlight; 0 to 1
            property string quickTiles: ""            // Pixel style tiles in order, comma separated; "" is the starting set
            property string pixelCustomTiles: "[]"    // your own tiles, as JSON (see customTiles)
            property string lastBackup: ""            // when Settings > Backup last made one (ISO time)
            property bool quickTilesTrimmed: false    // the System Settings tiles were taken off a saved set
            property bool quickTilesUsage: false      // PC usage and Running apps were added to a saved set
            property bool quickTilesWallpaper: false  // the Wallpaper tile was added to a saved set
            property bool quickTilesAirplane: false   // Airplane mode was moved off a saved set, to "add tiles"
            property bool airplaneBluetooth: false    // Bluetooth was on when airplane mode began: turn it back on after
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
            property string fileManager: ""           // command that opens folders: "" = the system's default file manager
            property string micChipColor: ""          // the bar's "mic on" chip: "" = a shade lighter than the background, a hex colour, or "wallpaper"
            property real micChipTransparency: 0.0    // the mic chip only, on top of backgroundTransparency; 0 to 1
            property bool corners: true
            property bool cornersTopOnly: false   // round the top corners only, none at the bottom
            property bool minimizeBottom: false   // minimized windows shrink to the bottom centre (Eidos KWin effect)
            property bool minimizeTop: false      // ... or to the top centre; both off leaves KDE's own animation
            property bool modernSettings: false   // settings open out of the notch, not in a window
            property bool pixelSettings: false    // settings open inside Pixel quick settings, as tiles
            property bool reduceMotion: false     // panels move the plain, older way
            property bool slimBars: true          // a slim bar on the other monitors
            property bool hoverOpen: true
            // --- the hover card ---
            property bool homeModern: true           // off: the small one, HomeClassicView.qml
            property string homeSide: "music"        // on its right: "music", "auto" (weather while nothing plays), "weather" or "none"
            property bool homeRecord: true           // the record slides out and turns
            property bool homeGlow: true             // the cover's colours behind it
            property bool homeNames: true            // under the buttons
            property string homeRows: "auto"         // of buttons: "1", "2", or "auto", two when more than 12
            property real homeIcons: 1.0             // how big the buttons are
            property real homeGap: -1                // space between them; -1 spreads them over the card
            property bool homeDots: true             // under them, when they take more than one page
            property string homeSize: ""             // edit mode: its width and the upper part's height, "900x160"; "" the usual size
            property string homeButtons: ""          // by modules/notch/HomeButtons.qml; "" the usual ones, "none" none
            property string musicHover: "music"      // resting on the song at the top opens the "music" card, the "home" card or "none"
            property string homeDelay: "120"         // ms the pointer rests on the clock before it opens
            property bool reserveSpace: true
            property bool autohide: false         // off by default: the notch and island stay put unless asked
            property string altTab: "cards"       // "cards", "drop" or "kde"
            property string overview: "eidos"     // "eidos" or "kde"
            property string lockScreen: "classic"   // "classic" or "island"
            property string screenshotTool: "eidos"   // "eidos" or "kde" (Spectacle)
            property bool screenshotSound: true
            property string screenshotFolder: ""     // "" is Pictures/Screenshots
            // --- marks on a screenshot: the last strengths and colours used ---
            property real markBlur: 0.5
            property real markPixels: 0.3
            property string markHighlight: "#ffe600"
            property string markCover: "#000000"
            // --- screen recording ---
            property string recordFolder: ""         // "" is Videos/Screencasts
            property string recordSize: "screen"     // "screen", or the height to shrink to: "2160", "1440", "1080", "720"
            property string recordFps: "30"          // "30", "60" or "120"
            property string recordQuality: "very_high"   // "medium", "high", "very_high" or "ultra"
            property bool recordSound: true          // recordings include what the computer plays
            property bool recordMic: false           // and the microphone
            property bool recordCursor: true
            // --- the notch console ---
            property bool consoleEnabled: true
            property bool activeAppNames: false      // in Pixel quick settings' list of active apps; off shows only icons
            property string clockClick: "home"       // what a click on the bar's time and date opens: "home", an id of HomeButtons.qml, or "none"
            property bool consoleMiddleClick: true   // a middle click on the bar or notch opens and hides it
            property bool consoleKeepOpen: false     // pinned: stays when another window is clicked
            property bool consoleIcon: true          // an icon while one is running
            property string usageIn: "panel"         // PC usage opens as a "panel" of its own or in "quick" settings (Pixel style)
            property string tasksIn: "panel"         // Running apps, the same
            // --- the equalizer ---
            property bool equalizer: false
            property string equalizerSet: ""         // { gains, preset, own: [{ name, gains }] }, kept by services/Equalizer.qml
            property bool equalizerSparks: true      // electricity when a preset is chosen
            property string equalizerIn: "panel"     // its own "panel" or in "quick" settings
            property string equalizerFrom: "mouse"   // bar: the same as the others
            property bool quickTilesEqualizer: false // its tile was added to a saved set
            // --- the music player ---
            property bool musicEqualizer: true       // its equalizer is unfolded
            property bool musicPlaylist: true        // and its playlist
            property bool musicKeepOpen: false       // pinned: stays when another window is clicked
            property bool musicIcon: true            // an icon while it is running, like the console's
            property string musicIconSide: "middle"  // left, middle (beside the clock) or right
            property string musicFrom: "middle"      // bar: the same as the others
            property bool musicSpectrum: true        // bars that dance to the music
            property bool musicGlow: true            // the cover's colours behind what is playing
            property string musicColumns: ""         // the playlist's, by modules/notch/MusicColumns.qml; "" the usual ones
            property string musicSize: "666x300"     // its width and the playlist's height, in pixels
            property bool quickTilesMusic: false     // its tile was added to a saved set
            // --- the notes ---
            property bool notesKeepOpen: false       // pinned: stays when another window is clicked
            property string notesFrom: "middle"      // bar: the same as the others
            property string notesColour: "sun"       // of the next new one, as modules/notch/NoteLook.qml calls them
            property string notesPaper: "lines"      // plain, lines, dots or grid
            property string noteSize: "560x420"      // of the next new one
            property bool quickTilesNotes: false     // its tile was added to a saved set
            property string usageFrom: "mouse"       // bar: the PC usage panel, the same
            property string tasksFrom: "mouse"       // bar: the Running apps panel, the same
            property string tasksSort: "memory"      // "name", "cpu" or "memory"
            property bool tasksConfirm: true         // ask before quitting an app
            property bool tasksServices: true        // say what runs in the background
            property string quickFrom: "mouse"       // bar: quick settings open at the "mouse", "left", "middle" or "right"
            property string consoleFrom: "middle"   // bar: opens at the "mouse", "left", "middle" or "right"
            property string consoleIconSide: "middle"   // left, middle (beside the clock) or right
            property bool consoleNotify: true        // a command over 30 seconds finished while hidden
            property real consoleWidth: 0            // percent of the screen; 0: consoleWide pixels
            property real consoleHeight: 0           // the same with consoleTall
            property string consoleFont: ""          // "" picks a fixed-width font that is installed
            property int consoleTextSize: 14         // pixels
            property bool consoleBlink: false
            property bool consoleCopySelect: false
            property bool consolePasteMiddle: true
            property bool consoleWelcome: true       // Eidos, the distribution's logo and this computer in every new tab
            property bool consoleWarnPaste: true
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
            // What each of them says on the bar.
            property bool monitorCpuUse: true
            property bool monitorCpuTemp: true
            property bool monitorCpuSpeed: false
            property bool monitorGpu: false       // the graphics card
            property bool monitorGpuUse: true
            property bool monitorGpuTemp: true
            property bool monitorGpuMemory: false
            property bool monitorGpuPower: false
            property bool monitorGpuFan: false
            property bool monitorGpuSpeed: false
            property bool monitorRamUse: true
            property bool monitorRamSize: false
            property bool monitorRamTemp: false
            property bool monitorRamSwap: false
            property bool monitorDiskFree: true
            property bool monitorDiskUse: false
            property bool monitorDiskTemp: false
            property bool monitorDiskSpeed: false
            property bool monitorNetDown: true
            property bool monitorNetUp: true
            property bool monitorUptime: false
            property string monitorLabels: "words"   // "words", "icons" or "none"
            property bool monitorFahrenheit: false
            property bool monitorWarn: true          // red when too hot or nearly full
            property string monitorEvery: "2"        // seconds between readings
            property bool monitorBar: true
            property bool monitorControls: true
            property bool monitorLauncher: true
            property bool monitorAtBottom: false  // app menu only; off = down the side
            property string sound: "notification"   // file name in sounds/
            property string timerSound: "timer-sunrise"   // a file name in sounds/, or the path of one of your own
            property string timerOwn: ""             // sounds of your own: their paths, split by |
            property string timerRing: "120"         // seconds the alarm goes on; "0" once, "-1" until it is stopped
            property string timerVolume: "0.7"
            property string pinnedApps: ""   // up to eight slots, desktop ids split by commas
            property string launcherStyle: "eidos"   // "eidos" or "modern"
            property int launcherIconSize: 64     // modern: icon size in pixels
            property int launcherAllIconSize: 64   // modern: icon size on the all apps page, in pixels
            property int launcherFavColumns: 8    // modern: favourites page width, in columns
            property int launcherFavRows: 3       // modern: favourites page height, in rows
            property int launcherAllColumns: 8    // modern: all apps page width, in columns
            property int launcherAllRows: 4       // modern: all apps page height, in rows
            property string launcherPlacement: "mouse"   // "mouse", "center", "left", "right"
            property string launcherFrom: "dock"   // dock: the dock's app menu opens the Island window; bar: the menu at the top
            property string launcherIcons: ""   // per-app icon overrides, "id|path" pairs split by semicolons
            property string launcherNames: ""   // per-app name overrides, "id|name" pairs split by semicolons
            property string launcherFavSort: "custom"   // "custom" (pin order) or "name" (alphabetical)
            property string launcherWelcome: ""   // greeting on the favourites page; empty means "Hi, <user>"
            // --- dock ---
            property bool dockEnabled: false
            property string dockVisibility: "hybrid"   // "top", "bottom", "lift" (Hybrid), "hybrid" (Hybrid bounce), "hybrid2" (old name of hybrid) or "auto"
            property string dockRevealZone: "bottom"   // "bottom", "left", "right" or "edges"
            property string dockBackground: "notch"    // "notch", "island" or "none"
            property int dockBackgroundPadding: 0      // extra px around the dock background plate
            property int dockAppSpacing: 4             // gap between dock icons in pixels
            property string dockLauncherStyle: "island"   // "island" or "notch"
            property string dockFolderStyle: "notch"    // "notch" morphs into the plate, "island" floats a popup
            property int dockIconSize: 48              // icon size in pixels
            property string dockItems: "launcher,peek" // ordered ids: "app:<desktop id>", "sep", "launcher", "peek"
            property string dockIconOverrides: ""      // dock-only icon overrides, "id|path" pairs split by semicolons
            property string dockNames: ""              // dock-only name overrides, "id|name" pairs split by semicolons
            property string dockFolders: ""            // folders, "name|id,id,id" entries split by semicolons
            property string launcherFolders: ""        // dock launcher folders, "id|name|id,id" entries split by semicolons
            property string dockMonitor: ""            // screen name; empty means the primary screen
            property bool dockMultiScreen: false       // dock on every connected screen instead of one
            property bool dockAutoSeparator: true      // separator before the open windows, only while there are some
            property bool dockShowLauncher: true       // the app launcher tile
            property bool dockShowPeek: true           // the Peek at Desktop tile
            property bool dockShowOpenWindows: true    // unpinned running-app tiles
            property bool dockMagnify: true            // icons grow under the pointer
            property real dockMagnificationScale: 1.34 // peak magnification multiplier (1.0 = off)
            property int dockFolderIconSize: 48        // folder grid icon size in pixels
            property int dockFolderColumns: 4          // folder grid width, in columns
            property int dockFolderRows: 3             // folder grid height, in rows
            property string dockDotStyle: "dot"        // "dot" or "dash" under a running app
            property string dockDotColor: ""
            // V2 running indicator: master switch and icon-to-indicator gap (px).
            property bool dockIndicatorEnabled: true
            property int dockIndicatorOffset: 0
           // hex colour; empty means the theme colour
            property string dockEngine: "v2"           // dock engine: v1 (original) or v2 (rewrite)
            property bool dockTitleEnabled: true       // hover title pill above the dock icons
            property bool dockWindowPreviews: true     // window thumbnails when hovering a dock icon
            property string dockTitleBgColor: ""       // hex colour; empty means the theme colour
            property int dockTitleBgTransparency: 0    // 0 solid ... 100 invisible
            property string dockTitleBorderColor: ""   // hex colour; empty means the theme colour
            property int dockTitleBorderTransparency: 0
            property string dockTitleTextColor: ""     // hex colour; empty means the theme colour
            property int dockTitleTextTransparency: 0
            property bool dockTitleFollowTheme: true   // pill copies the Look tab background
            // --- keyboard shortcuts ---
            property string shortcutOverrides: ""   // "function|accel" pairs split by semicolons
            // A click on the bar, notch or island with these held opens this ("" nothing).
            property string clickCtrl: "music"
            property string clickShift: "equalizer"
            property string clickAlt: "usage"
            property string clickCtrlShift: ""
            property string clickCtrlAlt: ""
            property string clickShiftAlt: ""
            property string customShortcuts: ""     // "name|accel|command" entries split by semicolons
        }
    }
}
