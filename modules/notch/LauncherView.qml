pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../launcher"
import "../../ui"
import "../../ui/components"
import "../../services"

Column {
    id: root
    required property var prefs
    required property var stats
    readonly property bool monitoring: prefs.values.monitor && prefs.anyMeter && prefs.values.monitorLauncher && !prefs.monitorOnBar
    readonly property bool metersAtSide: monitoring && !prefs.values.monitorAtBottom
    readonly property bool metersAtBottom: monitoring && prefs.values.monitorAtBottom
    property var calculatorResult: null
    // The Modern app menu: a page of favourites, then every app in a grid.
    readonly property bool modern: prefs.values.launcherStyle === "modern"
    // Each page has its own width and height, in columns and rows.
    readonly property int favColumns: Math.max(1, prefs.values.launcherFavColumns || 8)
    readonly property int favRows: Math.max(1, prefs.values.launcherFavRows || 3)
    readonly property int allColumns: Math.max(1, prefs.values.launcherAllColumns || 8)
    readonly property int allRows: Math.max(1, prefs.values.launcherAllRows || 4)
    property string page: "favourites"
    readonly property bool showingAll: page === "all" || search.text.length > 0
    // A query is being typed: the panel must not close by itself.
    readonly property bool typing: search.text.length > 0
    readonly property string typed: search.text
    readonly property int columns: showingAll ? allColumns : (inFolder ? folderColumns : favColumns)
    readonly property int rows: showingAll ? allRows : (inFolder ? folderRows : favRows)
    readonly property int favTileSize: prefs.values.launcherIconSize || 64
    readonly property int allTileSize: prefs.values.launcherAllIconSize || 64
    // Custom folders get their own persisted layout (Prefs.folderLayout falls
    // back to the favourites settings for empty fields).
    readonly property bool inFolder: folderSupport && folderId.length > 0
    readonly property var folderLayout: inFolder && prefs ? prefs.folderLayout(folderId)
        : { iconSize: 0, cols: 0, rows: 0, sort: "custom" }
    readonly property int folderColumns: Math.max(1, folderLayout.cols)
    readonly property int folderRows: Math.max(1, folderLayout.rows)
    readonly property int folderTileSize: Math.max(1, folderLayout.iconSize)
    // Each page has its own icon size too.
    readonly property int tileSize: showingAll ? allTileSize : (inFolder ? folderTileSize : favTileSize)
    // The icon is drawn larger than the setting names, to make up for the
    // transparent padding inside icon themes (see LauncherTile.drawSize).
    readonly property int drawSize: Math.round(tileSize * 1.2)
    readonly property int cellWidth: drawSize + theme.spacing.xl
    readonly property int cellHeight: drawSize + theme.spacing.xs * 2 + 18 + theme.spacing.sm
    // The widest the panel may be, set by the notch from the screen width.
    property int maxWidth: 0
    // The dock's app menu puts the search row under the results, so it stays
    // put while the panel grows and shrinks around it.
    property bool searchAtBottom: false
    // Columns that fit on screen; the rest are dropped rather than clipped.
    readonly property int fitColumns: maxWidth > 0
        ? Math.max(1, Math.floor((maxWidth - (metersAtSide ? 64 + theme.spacing.sm : 0) - theme.spacing.lg * 2) / cellWidth))
        : columns
    readonly property int shownColumns: Math.min(columns, fitColumns)
    readonly property int gridWidth: shownColumns * cellWidth
    // The width the notch needs to show this page whole.
    readonly property int panelWidth: gridWidth + (metersAtSide ? 64 + theme.spacing.sm : 0) + theme.spacing.lg * 2
    readonly property string userName: {
        const name = String(Quickshell.env("USER") || "")
        return name.length > 0 ? name.charAt(0).toUpperCase() + name.slice(1) : "there"
    }
    // Empty setting means the default greeting; a value of only spaces means no greeting at all.
    readonly property string welcomeText: {
        const raw = String(prefs.values.launcherWelcome || "")
        return raw.length === 0 ? "Hi, " + userName : raw.trim()
    }
    // Fixed places, so that each shortcut keeps opening the same app.
    readonly property int maxPins: modern ? favColumns * favRows : 8
    readonly property int shortcutPins: 8
    readonly property var pinned: {
        const ids = prefs.values.pinnedApps.split(",")
        return Array.from({ length: maxPins }, (_, i) => ids[i] || "")
    }
    // Four places at first; more appear as they are filled.
    readonly property int pinPlaces: Math.max(4, ...pinned.map((id, i) => id ? i + 1 : 0))
    // Hidden while searching, except to show why another pin was refused.
    readonly property bool showPins: search.text.length === 0 || full
    property bool full: false
    readonly property bool pinsAtSide: prefs.values.pinsAtSide
    signal dismissed()
    signal settingsRequested()
    spacing: theme.spacing.sm
    Theme { id: theme; host: root }
    ApplicationModel { id: apps }

    readonly property var gridModel: {
        if (!modern) return []
        // Searching always looks at every installed app, even inside a folder:
        // the folder context stays, so results can be added to it and clearing
        // the box returns to the folder grid.
        if (search.text.length > 0) {
            return apps.filteredApplications.map(app => ({ app: app, slot: -1, empty: false }))
        }
        if (folderApps !== null) {
            const q = search.text.toLowerCase()
            return folderApps.filter(a => q.length === 0
                || String(a.name || "").toLowerCase().includes(q)).map(app => ({ app: app, slot: -1, empty: false }))
        }
        if (folderId.length > 0) {
            const folder = userFolders.find(f => f.id === folderId)
            const q = search.text.toLowerCase()
            let list = (folder ? folder.apps : [])
                .map(id => DesktopEntries.byId(id)).filter(a => a)
                .filter(a => q.length === 0 || String(a.name || "").toLowerCase().includes(q))
            if (folderLayout.sort === "name")
                list = list.slice().sort((a, b) => String(a.name || "").toLowerCase()
                    .localeCompare(String(b.name || "").toLowerCase()))
            return list.map(app => ({ app: app, slot: -1, empty: false }))
        }
        if (page === "all" || search.text.length > 0)
            return apps.filteredApplications.map(app => ({ app: app, slot: -1, empty: false }))
        const slots = Array.from({ length: maxPins }, (_, i) => ({ app: appFor(i), slot: i }))
        // Alphabetical keeps each pin's own slot, so unpinning still clears the
        // right place; only the order they are drawn in changes.
        if (prefs.values.launcherFavSort === "name") {
            const filled = slots.filter(entry => entry.app)
                .sort((a, b) => String(a.app.name || "").toLowerCase()
                    .localeCompare(String(b.app.name || "").toLowerCase()))
            const rest = slots.filter(entry => !entry.app)
            return filled.concat(rest).map(entry => ({ app: entry.app, slot: entry.slot, empty: !entry.app }))
        }
        return slots.map(entry => ({ app: entry.app, slot: entry.slot, empty: !entry.app }))
    }
    readonly property int gridRows: Math.max(1, Math.ceil(gridModel.length / shownColumns))
    // Folder mode: a dock folder shown as the only grid until cleared.
    property var folderApps: null
    // Custom folder management (Add to Folder, folder pages, Create Folder).
    // Both the dock's app menu and the top-bar launcher turn it on.
    property bool folderSupport: false
    property string folderId: ""
    property string folderTitle: ""
    readonly property var userFolders: folderSupport && prefs ? prefs.launcherFolderList : []
    // The tallest the panel may be, set by the notch from the screen height.
    property int maxHeight: 0
    // Dock-only: size of the full-screen surface hosting this view. The
    // top-bar launcher leaves these 0 and keeps its legacy menu clamps.
    property bool floatingMenus: false   // lets menus leave the panel with search at the top
    property real surfaceWidth: 0
    property real surfaceHeight: 0
    // Menus detach from the panel bounds only when the dock supplies a
    // surface size and the search bar sits at the bottom (Island mode).
    readonly property bool detachedMenus: (searchAtBottom || floatingMenus) && surfaceWidth > 0 && surfaceHeight > 0
    // True while a launcher context menu is open; the dock keeps the
    // launcher open and its input mask covering the menu while this is set.
    readonly property bool contextMenuOpen: menuIndex >= 0 || bgMenuOpen
    // Window-space rects of the two context menus, for the dock input mask.
    // Derived from menu.x/y so they re-evaluate when a menu opens or moves.
    // mapToItem is not watched: a menu opened while the panel was still
    // growing or settling kept the old place, so part of it took no clicks.
    // While a menu is open the rects are worked out again ten times a second.
    property int menuTick: 0
    Timer { interval: 100; repeat: true; running: root.contextMenuOpen; onTriggered: root.menuTick++ }
    readonly property rect appMenuWindowRect: {
        void root.menuTick
        const o = menu.parent.mapToItem(null, 0, 0)
        return Qt.rect(o.x + menu.x, o.y + menu.y, menu.width, menu.height)
    }
    readonly property rect bgMenuWindowRect: {
        void root.menuTick
        const o = bgMenu.parent.mapToItem(null, 0, 0)
        return Qt.rect(o.x + bgMenu.x, o.y + bgMenu.y, bgMenu.width, bgMenu.height)
    }
    // Everything above and below the grid: search row, separator, header.
    readonly property int chromeHeight: 36 + theme.spacing.sm + 1 + theme.spacing.sm + 34 + theme.spacing.sm
    // Rows that fit on screen; the rest scroll.
    readonly property int fitRows: maxHeight > 0
        ? Math.max(1, Math.floor((maxHeight - chromeHeight) / cellHeight))
        : rows
    readonly property int gridHeight: Math.min(gridRows, Math.min(rows, fitRows)) * cellHeight

    function reset() {
        closeMenu()
        search.text = ""
        folderApps = null
        folderId = ""
        folderTitle = ""
        full = false
        page = "favourites"
        list.currentIndex = 0
        grid.currentIndex = 0
        search.forceActiveFocus()
    }
    function setQuery(value) { search.text = value }
    function setPage(next) {
        closeMenu()
        // A query keeps the all apps grid on screen, so switching pages has to
        // clear it too, or the button would appear to do nothing while searching.
        search.text = ""
        folderApps = null
        folderId = ""
        folderTitle = ""
        page = next
        grid.currentIndex = 0
        search.forceActiveFocus()
    }
    function appFor(slot) {
        const id = pinned[slot]
        // The list is read too, so that tiles fill in once apps have loaded.
        return id && DesktopEntries.applications.values.length ? DesktopEntries.byId(id) : null
    }
    function launch(slot) {
        const app = appFor(slot)
        if (!app) return false
        Launch.app(app)
        root.dismissed()
        return true
    }
    function launchEntry(app) {
        if (!app) return
        if (app.isSetting) app.execute()
        else Launch.app(app)
        root.dismissed()
    }
    function togglePin(app) {
        if (!app || app.isSetting) return
        const next = pinned.slice()
        let slot = next.indexOf(app.id)
        if (slot >= 0) next[slot] = ""
        else {
            slot = next.findIndex((id, i) => !appFor(i))
            full = slot < 0
            if (full) return
            next[slot] = app.id
        }
        full = false
        prefs.values.pinnedApps = next.join(",")
    }
    // The place a dragged pin would land in, -1 when none is dragged.
    property int dropSlot: -1
    function movePin(from, to) {
        const next = pinned.slice()
        next.splice(to, 0, next.splice(from, 1)[0])
        prefs.values.pinnedApps = next.join(",")
    }
    // Any order can be dragged. Alphabetical is only how the pins are drawn, so a
    // drop switches to the custom order it edits: dragging never depends on the
    // sort setting, and the setting is never changed behind the user's back.
    readonly property bool canDrag: modern && !showingAll
    // Where a tile dragged by dx,dy would land, as a pin slot. Never past the
    // last filled place, so a drag cannot push a favourite out into the empty page.
    function dragTarget(index, dx, dy) {
        const cols = Math.max(1, shownColumns)
        const col = index % cols
        const row = Math.floor(index / cols)
        const nextCol = Math.max(0, Math.min(cols - 1, col + Math.round(dx / cellWidth)))
        const nextRow = Math.max(0, row + Math.round(dy / cellHeight))
        let last = 0
        for (let i = 0; i < gridModel.length; i++) if (gridModel[i].app) last = i
        const at = Math.max(0, Math.min(last, nextRow * cols + nextCol))
        const entry = gridModel[at]
        return entry ? entry.slot : -1
    }
    function dragOver(index, dx, dy) { dropSlot = dragTarget(index, dx, dy) }
    function dropPin(index, dx, dy) {
        const to = dragTarget(index, dx, dy)
        const from = gridModel[index] ? gridModel[index].slot : -1
        dropSlot = -1
        if (from < 0 || to < 0 || to === from) return
        // A drop edits the custom order, so show the order it just made.
        if (prefs.values.launcherFavSort === "name") prefs.values.launcherFavSort = "custom"
        movePin(from, to)
    }
    function unpin(slot) {
        const next = pinned.slice()
        next[slot] = ""
        full = false
        prefs.values.pinnedApps = next.join(",")
    }
    function isCalculation(value) {
        // Never hand qalc its program starter or quoted text.
        if (/command|["'`]/i.test(value)) return false
        return /[+*\/=^%()]|\d\s*-\s*\d|\b(sqrt|sin|cos|tan|log|ln)\b|\b\d+\s+(of|in|to)\s+\w+/i.test(value.trim())
    }
    function activate() {
        if (calculatorResult) {
            Quickshell.clipboardText = calculatorResult.result
            root.dismissed()
            return
        }
        if (modern) {
            const entry = gridModel[grid.currentIndex]
            if (!entry || !entry.app) return
            launchEntry(entry.app)
            return
        }
        launchEntry(apps.filteredApplications[list.currentIndex])
    }

    // ---- Right-click menu ------------------------------------------------
    // The tile the menu belongs to, and the rows it shows.
    property int menuIndex: -1
    property var menuEntry: null
    property var menuItems: []
    readonly property int menuColumn: menuIndex < 0 ? 0 : menuIndex % Math.max(1, shownColumns)
    readonly property int menuRow: menuIndex < 0 ? 0 : Math.floor(menuIndex / Math.max(1, shownColumns))

    // Icon overrides are kept as "id|path" pairs, so each favourite can show
    // a picture of its own without touching the app itself.
    function iconOverrideFor(app) {
        if (!app || app.isSetting || root.showingAll) return ""
        const raw = String(prefs.values.launcherIcons || "")
        if (raw.length === 0) return ""
        for (const pair of raw.split(";")) {
            const cut = pair.indexOf("|")
            if (cut > 0 && pair.slice(0, cut) === app.id) return pair.slice(cut + 1)
        }
        return ""
    }
    function setIconOverride(id, path) {
        const pairs = String(prefs.values.launcherIcons || "")
            .split(";")
            .filter(pair => pair.length > 0 && pair.slice(0, pair.indexOf("|")) !== id)
        if (path && path.length > 0) pairs.push(id + "|" + path)
        prefs.values.launcherIcons = pairs.join(";")
    }
    // Names work the same way: "id|name" pairs, launcher only. The desktop file
    // is never touched, so the app keeps its real name everywhere else.
    function nameOverrideFor(app) {
        if (!app || app.isSetting || root.showingAll) return ""
        const raw = String(prefs.values.launcherNames || "")
        if (raw.length === 0) return ""
        for (const pair of raw.split(";")) {
            const cut = pair.indexOf("|")
            if (cut > 0 && pair.slice(0, cut) === app.id) return pair.slice(cut + 1)
        }
        return ""
    }
    function setNameOverride(id, name) {
        const pairs = String(prefs.values.launcherNames || "")
            .split(";")
            .filter(pair => pair.length > 0 && pair.slice(0, pair.indexOf("|")) !== id)
        if (name && name.length > 0) pairs.push(id + "|" + name)
        prefs.values.launcherNames = pairs.join(";")
    }
    // The dock keeps its own list, so an app can sit in the dock without
    // being a favourite, and the other way round.
    function dockList() {
        return String(prefs.values.dockItems || "")
            .split(",")
            .filter(key => key.length > 0)
    }
    function inDock(app) {
        return !!app && root.dockList().includes("app:" + app.id)
    }
    function toggleDock(app) {
        if (!app) return
        const key = "app:" + app.id
        const list = root.dockList().filter(entry => entry !== key)
        if (!root.inDock(app)) list.push(key)
        prefs.values.dockItems = list.join(",")
    }
    function menuFor(entry) {
        const app = entry ? entry.app : null
        if (!app || app.isSetting) return []
        const rows = []
        // Custom icons belong to the favourites page only.
        if (!root.showingAll) {
            rows.push({ id: "icon", label: "Change Icon…", code: "crop" })
            if (root.iconOverrideFor(app).length > 0)
                rows.push({ id: "resetIcon", label: "Reset Icon", code: "remove" })
            rows.push({ id: "rename", label: "Rename…", code: "drive_file_rename_outline" })
            if (root.nameOverrideFor(app).length > 0)
                rows.push({ id: "resetName", label: "Reset Name", code: "remove" })
            rows.push({ separator: true })
        }
        rows.push({ id: "edit", label: "Edit Application…", code: "edit" })
        rows.push({ separator: true })
        if (root.pinned.includes(app.id))
            rows.push({ id: "unpin", label: "Remove from Favorites", code: "remove" })
        else
            rows.push({ id: "pin", label: "Pin to Favorites", code: "keep" })
        if (root.inDock(app))
            rows.push({ id: "undock", label: "Remove from dock", code: "remove" })
        else
            rows.push({ id: "dock", label: "Add to dock", code: "window" })
        // Dock-only: custom folders. Inside one, offer removal; anywhere
        // else, list every folder by its current name.
        // Inside a custom folder: the same layout controls as the page menu.
        if (root.inFolder) {
            const byName = root.folderLayout.sort === "name"
            rows.push({ separator: true })
            rows.push({ header: true, label: "Sort by" })
            rows.push({ id: "sortName", label: "Name", checked: byName, code: "sort_by_alpha" })
            rows.push({ id: "sortCustom", label: "Custom", checked: !byName, code: "drag_indicator" })
            rows.push({ separator: true })
            rows.push({ id: "folderIcon", label: "Icon size", value: root.folderTileSize + " px", stepper: true, code: "format_size" })
            rows.push({ id: "folderColumns", label: "Width", value: root.folderColumns + " cols", stepper: true, code: "swap_horiz" })
            rows.push({ id: "folderRows", label: "Height", value: root.folderRows + " rows", stepper: true, code: "swap_vert" })
        }
        if (root.folderSupport) {
            if (root.folderId.length > 0) {
                rows.push({ separator: true })
                rows.push({ header: true, label: "Add to Folder" })
                for (const f of root.userFolders)
                    rows.push({ id: "addto:" + f.id, label: f.name, code: "folder", checked: f.id === root.folderId })
            } else if (root.userFolders.length > 0) {
                rows.push({ separator: true })
                rows.push({ header: true, label: "Add to Folder" })
                for (const f of root.userFolders)
                    rows.push({ id: "addto:" + f.id, label: f.name, code: "folder" })
            }
        }
        return rows
    }
    function openMenu(index, entry) {
        if (!entry || !entry.app || entry.app.isSetting) { closeMenu(); return }
        bgMenuOpen = false
        menuEntry = entry
        menuIndex = index
        menuItems = menuFor(entry)
    }
    // Only one right-click menu on screen: opening this one closes the dock's
    // or the other launcher's, and theirs close this.
    onContextMenuOpenChanged: if (contextMenuOpen) MenuBus.claim(root)
    Connections {
        target: MenuBus
        function onClaimed(owner) { if (owner !== root && root.contextMenuOpen) root.closeMenu() }
        function onDismissAll() { if (root.contextMenuOpen) root.closeMenu() }
    }
    function closeMenu() {
        menuIndex = -1
        menuEntry = null
        menuItems = []
        bgMenuOpen = false
    }

    // ---- Page menu (right-click on the empty page) -----------------------
    // Sort order and the size of each page, without opening Settings.
    property bool bgMenuOpen: false
    property real bgMenuX: 0
    property real bgMenuY: 0
    // Only the page that was right-clicked: sort order and size for the
    // favourites page, size alone for the all apps page.
    readonly property var bgMenuItems: {
        if (showingAll) {
            return [
                { id: "allIcon", label: "Icon size", value: allTileSize + " px", stepper: true, code: "format_size" },
                { id: "allColumns", label: "Width", value: allColumns + " cols", stepper: true, code: "swap_horiz" },
                { id: "allRows", label: "Height", value: allRows + " rows", stepper: true, code: "swap_vert" },
                { separator: true },
                { id: "settings", label: "Edit…", code: "settings" }
            ]
        }
        if (root.inFolder) {
            const byName = root.folderLayout.sort === "name"
            const pinned = prefs.dockListFolder(root.folderId)
            return [
                { header: true, label: root.folderTitle },
                { id: "sortName", label: "Name", checked: byName, code: "sort_by_alpha" },
                { id: "sortCustom", label: "Custom", checked: !byName, code: "drag_indicator" },
                { separator: true },
                { id: "folderIcon", label: "Icon size", value: root.folderTileSize + " px", stepper: true, code: "format_size" },
                { id: "folderColumns", label: "Width", value: root.folderColumns + " cols", stepper: true, code: "swap_horiz" },
                { id: "folderRows", label: "Height", value: root.folderRows + " rows", stepper: true, code: "swap_vert" },
                { separator: true },
                { id: "renameFolder", label: "Rename Folder…", code: "edit" },
                { id: "changeIcon", label: "Change Icon…", code: "crop" },
                pinned
                    ? { id: "unpinDock", label: "Unpin from Dock", code: "remove" }
                    : { id: "pinDock", label: "Pin to Dock", code: "keep" },
                { id: "deleteFolder", label: "Delete Folder", code: "remove" },
                { separator: true },
                { id: "back", label: "Back", code: "arrow_back" }
            ]
        }
        const byName = prefs.values.launcherFavSort === "name"
        const out = [
            { header: true, label: "Sort by" },
            { id: "sortName", label: "Name", checked: byName, code: "sort_by_alpha" },
            { id: "sortCustom", label: "Custom", checked: !byName, code: "drag_indicator" },
            { separator: true },
            { id: "favIcon", label: "Icon size", value: favTileSize + " px", stepper: true, code: "format_size" },
            { id: "favColumns", label: "Width", value: favColumns + " cols", stepper: true, code: "swap_horiz" },
            { id: "favRows", label: "Height", value: favRows + " rows", stepper: true, code: "swap_vert" },
            { separator: true },
            { id: "settings", label: "Edit…", code: "settings" }
        ]
        if (root.folderSupport) {
            out.push({ header: true, label: "Folders" })
            for (const f of root.userFolders)
                out.push({ id: "openlf:" + f.id, label: f.name, code: "folder" })
            out.push({ separator: true })
            out.push({ id: "createFolder", label: "Create Folder", code: "add" })
        }
        return out
    }
    function openBgMenu(x, y) {
        closeMenu()
        bgMenuX = x
        bgMenuY = y
        bgMenuOpen = true
    }
    function pickBg(id) {
        if (id === "createFolder") {
            const newId = prefs.addLauncherFolder()
            closeMenu()
            root.folderApps = null
            root.folderId = newId
            root.folderTitle = "New Folder"
            search.text = ""
            return
        }
        if (id.startsWith("openlf:")) {
            const folder = root.userFolders.find(f => f.id === id.slice(7))
            if (!folder) return
            closeMenu()
            root.folderApps = null
            root.folderId = folder.id
            root.folderTitle = folder.name
            search.text = ""
            return
        }
        if (id === "renameFolder") {
            prefs.pickName(root.folderId, root.folderTitle, "folder")
            closeMenu()
            return
        }
        if (id === "deleteFolder") {
            prefs.removeDockFolder(root.folderId)
            prefs.removeLauncherFolder(root.folderId)
            closeMenu()
            root.folderId = ""
            root.folderTitle = ""
            return
        }
        if (id === "changeIcon") { prefs.pickIcon(root.folderId, "dock"); closeMenu(); return }
        if (id === "pinDock") { prefs.addDockFolder(root.folderId); closeMenu(); return }
        if (id === "unpinDock") { prefs.removeDockFolder(root.folderId); closeMenu(); return }
        if (id === "back") {
            closeMenu()
            root.folderId = ""
            root.folderTitle = ""
            return
        }
        if (id === "sortName") prefs.values.launcherFavSort = "name"
        else if (id === "sortCustom") prefs.values.launcherFavSort = "custom"
        else if (id === "settings") {
            closeMenu()
            root.dismissed()
            root.settingsRequested()
            return
        }
        closeMenu()
    }
    // Same ranges as the sliders in Settings.
    function stepOption(id, delta) {
        const v = prefs.values
        const clamp = (value, lo, hi) => Math.max(lo, Math.min(hi, value))
        if (id === "favIcon") v.launcherIconSize = clamp((v.launcherIconSize || 64) + delta * 8, 48, 128)
        else if (id === "favColumns") v.launcherFavColumns = clamp((v.launcherFavColumns || 8) + delta, 4, 24)
        else if (id === "favRows") v.launcherFavRows = clamp((v.launcherFavRows || 3) + delta, 1, 12)
        else if (id === "allIcon") v.launcherAllIconSize = clamp((v.launcherAllIconSize || 64) + delta * 8, 48, 128)
        else if (id === "allColumns") v.launcherAllColumns = clamp((v.launcherAllColumns || 8) + delta, 4, 24)
        else if (id === "allRows") v.launcherAllRows = clamp((v.launcherAllRows || 4) + delta, 1, 12)
        else if (inFolder) {
            const lay = prefs.folderLayout(root.folderId)
            if (id === "folderIcon") lay.iconSize = clamp(lay.iconSize + delta * 8, 48, 128)
            else if (id === "folderColumns") lay.cols = clamp(lay.cols + delta, 4, 24)
            else if (id === "folderRows") lay.rows = clamp(lay.rows + delta, 1, 12)
            else return
            prefs.setFolderLayout(root.folderId, lay.iconSize, lay.cols, lay.rows, lay.sort)
        }
    }
    function pick(id) {
        const entry = menuEntry
        const app = entry ? entry.app : null
        closeMenu()
        // Folder layout rows on app menus need no app, so handle them first.
        if (root.inFolder && (id === "sortName" || id === "sortCustom" || id === "folderIcon"
                || id === "folderColumns" || id === "folderRows")) {
            if (id === "sortName" || id === "sortCustom")
                prefs.setFolderLayout(root.folderId, root.folderLayout.iconSize, root.folderLayout.cols,
                    root.folderLayout.rows, id === "sortName" ? "name" : "custom")
            else
                root.stepOption(id, 1)
            return
        }
        if (!app) return
        if (id === "icon") {
            root.pickIcon(app.id)
            root.dismissed()
        } else if (id === "resetIcon") {
            root.setIconOverride(app.id, "")
        } else if (id === "rename") {
            prefs.pickName(app.id, String(app.name || ""))
            root.dismissed()
        } else if (id === "resetName") {
            root.setNameOverride(app.id, "")
        } else if (id === "edit") {
            editApp(app.id)
            root.dismissed()
        } else if (id === "pin") {
            root.togglePin(app)
        } else if (id === "unpin") {
            const slot = root.pinned.indexOf(app.id)
            if (slot >= 0) root.unpin(slot)
        } else if (id === "dock" || id === "undock") {
            root.toggleDock(app)
        } else if (id.startsWith("addto:")) {
            prefs.addLauncherFolderApp(id.slice(6), app.id)
        } else if (id === "rmfrom") {
            prefs.removeLauncherFolderApp(root.folderId, app.id)
        }
    }
    // The picker lives in Prefs, not here: the launcher closes as soon as the
    // pointer leaves it, and a process owned by this view would be killed with
    // it while the dialog is still open.
    function pickIcon(id) {
        if (id.length === 0) return
        prefs.pickIcon(id)
    }
    // KDE's own menu editor, opened on the entry behind the app. It takes the
    // desktop file name, which is the app id with .desktop on the end.
    function editApp(id) {
        if (id.length === 0) return
        Launch.run(["kmenuedit", id + ".desktop"])
    }
    // The Escape key closes the menu before it closes the launcher.
    Keys.onEscapePressed: event => {
        if (root.menuIndex >= 0 || root.bgMenuOpen) {
            root.closeMenu()
            event.accepted = true
        }
    }

    CalculatorService {
        id: calculator
        onCompleted: (expression, value) => {
            if (expression === search.text && value.length > 0)
                root.calculatorResult = { result: value, expression: expression }
        }
    }
    Timer {
        id: debounce
        interval: 150
        onTriggered: if (root.isCalculation(search.text)) calculator.calculate(search.text)
    }

    Column {
        id: searchBlock
        width: parent.width
        spacing: theme.spacing.sm

        // Above the search row when it sits at the bottom of the panel.
        Rectangle { width: parent.width; height: 1; color: theme.colors.border; visible: root.searchAtBottom }

        Item {
            id: searchRow
            width: parent.width
            height: 36
            Glyph { x: theme.spacing.xs; anchors.verticalCenter: parent.verticalCenter; code: "search"; size: 18; color: theme.colors.secondaryText }
            Row {
                id: pins
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                visible: !root.modern && !root.pinsAtSide && root.showPins
                Repeater {
                    model: root.pinPlaces
                    PinChip { launcher: root; gap: pins.spacing }
                }
            }
            TextInput {
                font.family: Fonts.text
                font.letterSpacing: -0.3
                id: search
                anchors.fill: parent
                anchors.leftMargin: 36
                anchors.rightMargin: pins.visible ? pins.width + theme.spacing.sm : theme.spacing.sm
                verticalAlignment: TextInput.AlignVCenter
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.bodyLarge
                clip: true
                onTextChanged: {
                    root.closeMenu()
                    apps.query = text
                    root.full = false
                    list.currentIndex = 0
                    grid.currentIndex = 0
                    root.calculatorResult = null
                    debounce.restart()
                }
                Keys.onDownPressed: root.modern ? grid.moveCurrentIndexDown() : list.incrementCurrentIndex()
                Keys.onUpPressed: root.modern ? grid.moveCurrentIndexUp() : list.decrementCurrentIndex()
                Keys.onLeftPressed: if (root.modern) grid.moveCurrentIndexLeft()
                Keys.onRightPressed: if (root.modern) grid.moveCurrentIndexRight()
                Keys.onReturnPressed: root.activate()
                Keys.onEnterPressed: root.activate()
                Keys.onPressed: event => {
                    if (!(event.modifiers & Qt.ControlModifier)) return
                    if (event.key === Qt.Key_P) {
                        if (root.modern) {
                            const entry = root.gridModel[grid.currentIndex]
                            root.togglePin(entry ? entry.app : null)
                        } else root.togglePin(apps.filteredApplications[list.currentIndex])
                    }
                    else if (event.key >= Qt.Key_1 && event.key < Qt.Key_1 + root.shortcutPins) root.launch(event.key - Qt.Key_1)
                    else return
                    event.accepted = true
                }
                StyledText {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: search.text.length === 0
                    text: root.full ? root.maxPins + " favorites used, right-click one to remove" : "Search…"
                    color: theme.colors.secondaryText
                    font: search.font
                }
            }
        }

        // Under the search row when it sits at the top of the panel.
        Rectangle { width: parent.width; height: 1; color: theme.colors.border; visible: !root.searchAtBottom }
    }

    CalculatorItem {
        width: parent.width
        height: implicitHeight
        visible: root.calculatorResult !== null
        expression: root.calculatorResult ? root.calculatorResult.expression : ""
        result: root.calculatorResult ? root.calculatorResult.result : ""
        selected: true
        onActivated: root.activate()
    }

    Item {
        width: parent.width
        z: 5
        // Grows with the pins at the side, and stays so while searching hides them.
        height: root.modern
                ? 34 + theme.spacing.sm + root.gridHeight
                : Math.max(root.metersAtBottom ? 274 : 340, root.pinsAtSide ? rail.y + root.pinPlaces * (44 + rail.spacing) - rail.spacing : 0)
        visible: root.calculatorResult === null

        SystemCard {
            id: meters
            visible: root.metersAtSide
            anchors.right: parent.right
            width: 64
            height: parent.height
            vertical: true
            stats: root.stats
            shown: root.prefs.shownMeters
            onOpened: root.dismissed()
        }

        Column {
            id: rail
            y: 3
            spacing: theme.spacing.sm
            visible: !root.modern && root.pinsAtSide && root.showPins
            Repeater {
                model: root.pinPlaces
                PinChip { launcher: root; size: 44; vertical: true; gap: rail.spacing }
            }
        }

        Item {
            id: modernHeader
            visible: root.modern
            width: parent.width - (root.metersAtSide ? meters.width + theme.spacing.sm : 0)
            height: 34
            StyledText {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.folderId.length > 0 ? root.folderTitle
                    : root.showingAll ? "All Applications" : root.welcomeText
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.heading2
                font.weight: Font.Medium
            }
            Rectangle {
                id: pageButton
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: pageRow.width + theme.spacing.md * 2
                height: 30
                radius: theme.radius.pill
                color: pageTap.containsMouse ? theme.colors.notchHover : theme.colors.card
                Behavior on color { ColorAnimation { duration: theme.animation.hover } }
                Row {
                    id: pageRow
                    anchors.centerIn: parent
                    spacing: theme.spacing.xs
                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        code: root.page === "all" ? "arrow_back" : "apps"
                        size: 15
                        color: theme.colors.primaryText
                    }
                    StyledText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.page === "all" ? "Back" : "All apps"
                        color: theme.colors.primaryText
                        font.pixelSize: theme.typography.caption
                    }
                }
                MouseArea {
                    id: pageTap
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setPage(root.showingAll ? "favourites" : "all")
                }
            }
        }

        // Right-click anywhere on the page that is not a tile: the header, or
        // the space beside the grid. Behind the grid, so tiles win.
        MouseArea {
            visible: root.modern
            x: 0
            y: 0
            width: parent.width
            height: grid.y + root.gridHeight
            acceptedButtons: Qt.RightButton
            onClicked: mouse => root.openBgMenu(mouse.x, mouse.y)
        }

        // Dock-only: the grid swallows right-clicks on empty space, so an
        // overlay above it forwards them. Over a real app tile the app menu
        // opens; over empty cells, gaps or the area below the icons the
        // background menu opens at the cursor. Left clicks, hover and drags
        // pass through untouched.
        MouseArea {
            visible: root.modern
            x: 0
            y: grid.y
            width: parent.width
            height: parent.height - grid.y
            z: 8
            acceptedButtons: Qt.RightButton
            onClicked: mouse => {
                const tile = grid.itemAt(mouse.x - grid.x, mouse.y + grid.contentY)
                if (tile && !tile.empty) {
                    grid.currentIndex = tile.index
                    root.openMenu(tile.index, tile.modelData)
                } else {
                    root.openBgMenu(mouse.x, mouse.y + grid.y)
                }
            }
        }

        GridView {
            id: grid
            visible: root.modern
            // Dock-only: centre the grid in the content area, excluding the
            // side meters column, so pages narrower than the panel (a sparse
            // folder) get equal left and right margins. The top-bar panel
            // hugs the grid, so its x stays 0 there.
            x: root.modern
                ? Math.max(0, Math.round((parent.width
                    - (root.metersAtSide ? meters.width + theme.spacing.sm : 0)
                    - root.gridWidth) / 2))
                : 0
            y: modernHeader.height + theme.spacing.sm
            width: root.gridWidth
            height: root.gridHeight
            clip: true
            cellWidth: root.cellWidth
            cellHeight: root.cellHeight
            model: root.gridModel
            currentIndex: 0
            keyNavigationWraps: true
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: theme.animation.selection
            // Half a row per wheel notch: quick enough to cross a long list,
            // fine enough not to overshoot the app wanted.
            readonly property real wheelRows: 0.5
            function scrollTo(y) {
                const maxY = Math.max(0, contentHeight - height)
                wheelAnim.stop()
                wheelAnim.from = grid.contentY
                wheelAnim.to = Math.max(0, Math.min(maxY, y))
                wheelAnim.restart()
            }
            function wheelBy(step) {
                // Land on the target of a scroll still in flight, not mid-way.
                const base = wheelAnim.running ? wheelAnim.to : grid.contentY
                scrollTo(base - step)
            }
            NumberAnimation {
                id: wheelAnim
                target: grid
                property: "contentY"
                duration: theme.animation.fast
                easing.type: Easing.OutCubic
            }
            WheelHandler {
                id: gridWheel
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    const maxY = Math.max(0, grid.contentHeight - grid.height)
                    if (maxY <= 0) return
                    event.accepted = true
                    // 120 per notch on a wheel; a touchpad sends pixels instead.
                    const step = event.angleDelta.y !== 0
                        ? event.angleDelta.y / 120 * grid.cellHeight * grid.wheelRows
                        : event.pixelDelta.y
                    if (step === 0) return
                    grid.wheelBy(step)
                }
            }
            delegate: LauncherTile {
                required property var modelData
                required property int index
                width: grid.cellWidth
                height: grid.cellHeight
                iconSize: root.tileSize
                application: modelData.app
                empty: modelData.empty
                selected: GridView.isCurrentItem
                pinned: !modelData.empty && modelData.app && !modelData.app.isSetting && root.pinned.includes(modelData.app.id)
                // The pin badge only makes sense on the all apps page.
                showPin: root.showingAll
                onHovered: grid.currentIndex = index
                onActivated: { grid.currentIndex = index; root.launchEntry(modelData.app) }
                onPinToggled: root.togglePin(modelData.app)
                // An empty place has no app to show a menu for, so it opens the
                // page menu instead: sort order and the size of each page.
                onMenuRequested: {
                    if (modelData.empty) {
                        root.openBgMenu(grid.x + index % Math.max(1, root.shownColumns) * root.cellWidth,
                            grid.y + Math.floor(index / Math.max(1, root.shownColumns)) * root.cellHeight - grid.contentY)
                    } else {
                        grid.currentIndex = index
                        root.openMenu(index, modelData)
                    }
                }
                iconOverride: root.iconOverrideFor(modelData.app)
                text: root.nameOverrideFor(modelData.app)
                // Dragging a favourite to a new place, in any sort order.
                dragEnabled: root.canDrag && !modelData.empty && !!modelData.app
                dropTarget: root.canDrag && modelData.slot >= 0 && root.dropSlot === modelData.slot
                onDragMoved: (dx, dy) => root.dragOver(index, dx, dy)
                onDragFinished: (dx, dy) => root.dropPin(index, dx, dy)
            }
        }

        // Clicking anywhere beside the menu puts it away.
        MouseArea {
            visible: root.menuIndex >= 0 || root.bgMenuOpen
            z: 9
            x: 0
            y: root.modern ? grid.y : 0
            width: root.modern ? parent.width : root.gridWidth
            height: root.modern ? parent.height - grid.y : list.height
            onClicked: root.closeMenu()
        }
        LauncherMenu {
            id: menu
            z: 10
            shown: root.menuIndex >= 0
            items: root.menuItems
            maxHeight: 0
            width: implicitWidth
            height: implicitHeight
            x: {
                if (!root.modern) {
                    const right = list.x + list.width
                    return Math.max(0, Math.min(root.gridWidth - menu.width, right - menu.width))
                }
                const cellX = grid.x + root.menuColumn * root.cellWidth
                const right = cellX + root.cellWidth
                const wanted = right + menu.width > grid.x + root.gridWidth ? cellX - menu.width : right
                if (!root.detachedMenus)
                    return Math.max(0, Math.min(grid.x + root.gridWidth - menu.width, wanted))
                // Dock-style flip in surface coordinates: open right of the
                // cell, flip left only if the menu would clip a screen edge.
                const origin = parent.mapToItem(null, 0, 0)
                const anchorX = origin.x + wanted
                const flipped = anchorX + menu.width > root.surfaceWidth - 8
                    ? origin.x + wanted - menu.width - 8
                    : anchorX
                return Math.max(8, Math.min(flipped, root.surfaceWidth - menu.width - 8)) - origin.x
            }
            y: {
                if (!root.modern) {
                    const rowY = list.y + root.menuIndex * (50 + list.spacing) - list.contentY
                    return Math.max(0, Math.min(list.height - menu.height, rowY))
                }
                const cellY = grid.y + root.menuRow * root.cellHeight - grid.contentY
                if (!root.detachedMenus)
                    return Math.max(grid.y, Math.min(root.implicitHeight - menu.height, cellY))
                // Dock-style flip in surface coordinates: open below the
                // cell, flip above only if the menu would clip a screen edge.
                const origin = parent.mapToItem(null, 0, 0)
                const anchorY = origin.y + cellY
                const flipped = anchorY + menu.height > root.surfaceHeight - 8
                    ? origin.y + cellY - menu.height - 8
                    : anchorY
                return Math.max(8, Math.min(flipped, root.surfaceHeight - menu.height - 8)) - origin.y
            }
            onPicked: id => root.pick(id)
            onStepped: (id, delta) => root.stepOption(id, delta)
        }
        LauncherMenu {
            id: bgMenu
            z: 10
            shown: root.bgMenuOpen
            items: root.bgMenuItems
            maxHeight: root.searchAtBottom || root.detachedMenus ? 0 : root.gridHeight
            width: implicitWidth
            height: implicitHeight
            x: {
                if (!root.detachedMenus)
                    return Math.max(0, Math.min(root.gridWidth - width, root.bgMenuX))
                // Dock-style flip in surface coordinates: open at the click
                // point, flip left only if the menu would clip a screen edge.
                const origin = parent.mapToItem(null, 0, 0)
                const anchorX = origin.x + root.bgMenuX
                const flipped = anchorX + width > root.surfaceWidth - 8
                    ? origin.x + root.bgMenuX - width - 8
                    : anchorX
                return Math.max(8, Math.min(flipped, root.surfaceWidth - width - 8)) - origin.x
            }
            y: {
                if (!root.detachedMenus)
                    return Math.max(grid.y, Math.min(root.implicitHeight - height, root.bgMenuY))
                // Dock-style flip in surface coordinates: open at the click
                // point, flip above only if the menu would clip a screen edge.
                const origin = parent.mapToItem(null, 0, 0)
                const anchorY = origin.y + root.bgMenuY
                const flipped = anchorY + height > root.surfaceHeight - 8
                    ? origin.y + root.bgMenuY - height - 8
                    : anchorY
                return Math.max(8, Math.min(flipped, root.surfaceHeight - height - 8)) - origin.y
            }
            onPicked: id => root.pickBg(id)
            onStepped: (id, delta) => root.stepOption(id, delta)
        }

        ListView {
            id: list
            visible: !root.modern
            x: rail.visible ? rail.width + theme.spacing.sm : 0
            width: parent.width - x - (root.metersAtSide ? meters.width + theme.spacing.sm : 0)
            height: parent.height
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: apps.filteredApplications
            keyNavigationWraps: true
            highlightMoveDuration: theme.animation.selection
            highlightMoveVelocity: -1
            highlight: Rectangle {
                radius: theme.radius.sm
                color: theme.colors.notchRaised
                Rectangle {
                    x: 2
                    width: 3
                    height: parent.height - 20
                    radius: 1.5
                    anchors.verticalCenter: parent.verticalCenter
                    color: theme.colors.accent
                }
            }
            delegate: ApplicationItem {
                required property var modelData
                required property int index
                width: list.width
                height: implicitHeight
                application: modelData
                selected: ListView.isCurrentItem
                onHovered: list.currentIndex = index
                onActivated: { list.currentIndex = index; root.activate() }
                pinned: !modelData.isSetting && root.pinned.includes(modelData.id)
                onPinToggled: root.togglePin(modelData)
                onMenuRequested: {
                    list.currentIndex = index
                    root.openMenu(index, { app: modelData, slot: -1, empty: false })
                }
            }
        }

        StyledText {
            anchors.centerIn: parent
            visible: !root.modern && list.count === 0
            text: "Nothing found"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.body
        }
        StyledText {
            anchors.centerIn: parent
            visible: root.modern && grid.count === 0
            text: "Nothing found"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.body
        }
    }

    SystemCard {
        visible: root.metersAtBottom
        width: parent.width
        stats: root.stats
        shown: root.prefs.shownMeters
        onOpened: root.dismissed()
    }

    // Where the search row goes when it belongs at the bottom.
    Column {
        id: bottomSlot
        width: parent.width
        spacing: theme.spacing.sm
        visible: root.searchAtBottom
    }

    Component.onCompleted: if (searchAtBottom) searchBlock.parent = bottomSlot
}
