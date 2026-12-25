pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../../services"

// Turns the dock settings into the list of things the dock shows: pinned apps,
// separators, the app menu tile, Peek at Desktop, folders, and the windows that
// are open but not pinned. Also owns every edit to the dock's own list, so the
// dock, its menus and the launcher's "Add to dock" all write the same way.
Item {
    id: root
    visible: false
    width: 0
    height: 0

    property var prefs: null

    readonly property var values: prefs ? prefs.values : null
    readonly property string rawItems: values ? String(values.dockItems || "") : ""
    readonly property string rawFolders: values ? String(values.dockFolders || "") : ""
    readonly property string rawOverrides: values ? String(values.dockIconOverrides || "") : ""
    readonly property string rawNames: values ? String(values.dockNames || "") : ""
    readonly property bool autoSeparator: values ? values.dockAutoSeparator !== false : true

    // KWin does not speak wlr-foreign-toplevel-management, so Quickshell's own
    // ToplevelManager is always empty here. WindowList gets the same list from a
    // KWin script instead.
    WindowList { id: windowList }
    readonly property var toplevels: windowList.windows
    // Notifications use the same list, to open the app behind one.
    Binding { target: OpenWindows; property: "list"; value: windowList.windows }
    Binding { target: OpenWindows; property: "ready"; value: windowList.ready }

    // DesktopEntries.applications is a constant property, so a binding that only
    // calls byId() never re-runs when the entries finish loading. Reading the
    // model's values here makes the lists below depend on it.
    readonly property int desktopCount: DesktopEntries.applications.values.length

    // ---- helpers ---------------------------------------------------------
    function norm(value) {
        return String(value || "").toLowerCase().replace(/\.desktop$/, "")
    }

    function overrideFor(id) {
        if (rawOverrides.length === 0) return ""
        for (const pair of rawOverrides.split(";")) {
            const cut = pair.indexOf("|")
            if (cut > 0 && pair.slice(0, cut) === id) return pair.slice(cut + 1)
        }
        return ""
    }

    // The dock-only name saved for an id, or null when none is saved. An empty
    // string is a real answer here: it means "no title", so the tile shows
    // nothing. That is why this returns null rather than "" for "not set".
    function nameOverrideFor(id) {
        if (rawNames.length === 0) return null
        for (const pair of rawNames.split(";")) {
            const cut = pair.indexOf("|")
            if (cut > 0 && pair.slice(0, cut) === id) return pair.slice(cut + 1)
        }
        return null
    }

    function nameFor(id, fallback) {
        const over = nameOverrideFor(id)
        return over === null ? fallback : over
    }

    // A window's appId comes from KWin and may not match the desktop entry id,
    // so check both before falling back to the app's own name.
    function windowName(appId, entry, title) {
        const direct = nameOverrideFor(appId)
        if (direct !== null) return direct
        if (entry) {
            const viaEntry = nameOverrideFor(entry.id)
            if (viaEntry !== null) return viaEntry
        }
        return entry ? entry.name : (title || appId)
    }

    function iconFor(id, fallback) {
        const over = overrideFor(id)
        if (over.length > 0)
            return over.startsWith("/") ? "file://" + over : Quickshell.iconPath(over, "application-x-executable")
        if (fallback && fallback.length > 0)
            return fallback.startsWith("/") ? "file://" + fallback : Quickshell.iconPath(fallback, "application-x-executable")
        return Quickshell.iconPath(id, true)
    }

    // A window whose app has no desktop entry (KWin own dialogs, for instance)
    // has no icon name to look up, so fall back to a generic one instead of
    // leaving the tile blank.
    function windowIcon(appId, entry) {
        if (entry) return iconFor(entry.id, entry.icon)
        const direct = Quickshell.iconPath(appId, true)
        if (direct && direct.length > 0) return direct
        return Quickshell.iconPath("application-x-executable", true)
    }

    function windowsFor(id) {
        const want = norm(id)
        const out = []
        for (const t of toplevels) {
            const a = norm(t.appId)
            if (a.length > 0 && a === want) out.push(t)
        }
        return out
    }

    // True when any visible window overlaps the given screen rect at all.
    // This is what decides whether the overlay plate is needed: the dock sits
    // on the Bottom layer in hybrid, so a window that clips even part of it
    // hides that part and the dock has to come up on the Overlay layer to be
    // seen.
    function overlapsRect(x, y, w, h) {
        if (w <= 0 || h <= 0) return false
        for (const t of toplevels) {
            if (t.minimized) continue
            if (t.onCurrentDesktop === false) continue
            const tw = Number(t.width || 0)
            const th = Number(t.height || 0)
            if (tw <= 0 || th <= 0) continue
            const tx = Number(t.x || 0)
            const ty = Number(t.y || 0)
            if (tx < x + w && tx + tw > x && ty < y + h && ty + th > y) return true
        }
        return false
    }


    // ---- window actions --------------------------------------------------
    // The dock only holds plain copies of the windows, so KWin is asked to act
    // on them by id.
    function activateWindow(id) { windowList.activateWindow(id) }
    function closeWindow(id) { windowList.closeWindow(id) }
    function minimizeWindow(id) { windowList.minimizeWindow(id) }
    function minimizeWindows(ids) { windowList.minimizeWindows(ids) }
    function restoreWindows(ids) { windowList.restoreWindows(ids) }

    // ---- folders ---------------------------------------------------------
    readonly property var folders: {
        const out = []
        if (desktopCount < 0) return out
        for (const chunk of rawFolders.split(";")) {
            const cut = chunk.indexOf("|")
            if (cut <= 0) continue
            const name = chunk.slice(0, cut)
            const apps = []
            for (const id of chunk.slice(cut + 1).split(",")) {
                if (id.length === 0) continue
                const entry = DesktopEntries.byId(id)
                if (entry) apps.push({ id: id, entry: entry, name: entry.name, iconSource: iconFor(id, entry.icon) })
            }
            out.push({ name: name, apps: apps })
        }
        return out
    }

    // ---- the row ---------------------------------------------------------
    readonly property var items: {
        const out = []
        if (desktopCount < 0) return out
        // Every item carries `raw`, its place in the saved list. Entries can be
        // skipped below or hidden by the dock, so a place in the row is not a
        // place in the list; moving and removing go by `raw`.
        const list = rawList()
        const add = (item, raw) => { item.raw = raw; out.push(item) }
        for (let i = 0; i < list.length; i++) {
            const key = list[i].trim()
            if (key.length === 0) continue
            if (key === "sep") {
                add({ key: "sep:" + i, kind: "sep", name: "" }, i)
            } else if (key.startsWith("sep_")) {
                add({ key: key, kind: "sep", name: "" }, i)
            } else if (key === "launcher") {
                // The two built-in tiles carry their key as an appId so the icon
                // override machinery, which is keyed by appId, works for them
                // too. iconSource stays empty until a picture is chosen, which
                // is what tells the tile to draw its built-in glyph instead.
                add({
                    key: "launcher",
                    kind: "launcher",
                    appId: "launcher",
                    name: nameFor("launcher", "App menu"),
                    iconSource: overrideFor("launcher").length > 0 ? iconFor("launcher", "") : ""
                }, i)
            } else if (key === "peek") {
                add({
                    key: "peek",
                    kind: "peek",
                    appId: "peek",
                    name: nameFor("peek", "Peek at Desktop"),
                    iconSource: overrideFor("peek").length > 0 ? iconFor("peek", "") : ""
                }, i)
            } else if (key.startsWith("folder:")) {
                const name = key.slice(7)
                const folder = folders.find(f => f.name === name)
                add({ key: key, kind: "folder", name: name, apps: folder ? folder.apps : [] }, i)
            } else if (key.startsWith("cfolder:")) {
                const folderId = key.slice(8)
                const saved = prefs ? prefs.launcherFolderList.find(f => f.id === folderId) : null
                if (!saved) continue
                add({
                    key: key,
                    kind: "cfolder",
                    appId: key,
                    folderId: folderId,
                    name: nameFor(folderId, saved.name),
                    iconSource: overrideFor(folderId).length > 0 ? iconFor(folderId, "") : ""
                }, i)
            } else if (key.startsWith("app:")) {
                const id = key.slice(4)
                const entry = DesktopEntries.byId(id)
                if (!entry) continue
                const wins = windowsFor(id)
                add({
                    key: key,
                    kind: "app",
                    appId: id,
                    entry: entry,
                    name: nameFor(id, entry.name),
                    iconSource: iconFor(id, entry.icon),
                    windows: wins,
                    running: wins.length > 0,
                    active: wins.some(w => w.active)
                }, i)
            }
        }
        return out
    }

    // Windows that are open but whose app is not pinned to the dock.
    readonly property var openItems: {
        const pinned = []
        if (desktopCount < 0) return []
        for (const it of items) {
            if (it.kind === "app") pinned.push(norm(it.appId))
            else if (it.kind === "folder") for (const a of it.apps) pinned.push(norm(a.id))
        }
        const out = []
        const seen = []
        for (const t of toplevels) {
            const a = norm(t.appId)
            if (a.length === 0 || pinned.includes(a) || seen.includes(a)) continue
            seen.push(a)
            const entry = DesktopEntries.heuristicLookup(t.appId)
            const wins = windowsFor(t.appId)
            out.push({
                key: "win:" + a,
                kind: "window",
                appId: t.appId,
                entry: entry,
                name: windowName(t.appId, entry, t.title),
                iconSource: windowIcon(t.appId, entry),
                windows: wins,
                running: true,
                active: wins.some(w => w.active)
            })
        }
        return out
    }

    readonly property bool showAutoSeparator: autoSeparator && openItems.length > 0

    // ---- editing ---------------------------------------------------------
    function rawList() {
        return rawItems.length > 0 ? rawItems.split(",").filter(s => s.length > 0) : []
    }

    function writeList(list) {
        if (!values) return
        values.dockItems = list.join(",")
    }

    function hasApp(id) {
        return rawList().includes("app:" + id)
    }

    function addApp(id) {
        if (id.length === 0 || hasApp(id)) return
        const list = rawList()
        list.push("app:" + id)
        writeList(list)
    }

    function removeApp(id) {
        writeList(rawList().filter(k => k !== "app:" + id))
    }

    function toggleApp(id) {
        if (hasApp(id)) removeApp(id)
        else addApp(id)
    }

    function hasSpecial(kind) {
        return rawList().includes(kind)
    }

    function addSeparator() {
        const list = rawList()
        list.push("sep_" + Date.now() + "_" + Math.floor(Math.random() * 1000))
        writeList(list)
    }

    // One separator, by its place in the list. Older ones are all saved as
    // plain "sep", so the name alone cannot tell them apart.
    function removeSeparatorAt(raw) {
        const list = rawList()
        if (!(raw >= 0) || raw >= list.length || !/^sep(_|$)/.test(list[raw].trim())) return
        list.splice(raw, 1)
        writeList(list)
    }

    function addSpecial(kind) {
        if (hasSpecial(kind)) return
        const list = rawList()
        list.push(kind)
        writeList(list)
    }

    function removeSpecial(kind) {
        writeList(rawList().filter(k => k !== kind))
    }

    function removeKey(key) {
        writeList(rawList().filter(k => k !== key))
    }

    function toggleSpecial(kind) {
        if (hasSpecial(kind)) removeSpecial(kind)
        else addSpecial(kind)
    }

    function move(from, to) {
        const list = rawList()
        if (from < 0 || from >= list.length || to < 0 || to >= list.length || from === to) return
        const [moved] = list.splice(from, 1)
        list.splice(to, 0, moved)
        writeList(list)
    }

    function indexOfKey(key) {
        return rawList().indexOf(key)
    }

    function hasCfolder(folderId) {
        return rawList().includes("cfolder:" + folderId)
    }

    function addCfolder(folderId) {
        const key = "cfolder:" + folderId
        if (folderId.length === 0 || hasCfolder(folderId)) return
        const list = rawList()
        list.push(key)
        writeList(list)
    }

    // Kept here so the launcher's folder page and the dock stay in sync
    // through the same writers.
    function cfolderPinned(folderId) {
        return hasCfolder(folderId)
    }
}
