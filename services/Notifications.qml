import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// Eidos is the desktop's notification server. Everything received stays in
// `list` until dismissed; `toast` is the one currently popping up.
Scope {
    id: root
    required property var prefs
    // The live ones, newest first, then those kept from before a restart
    // (see "Kept across restarts" below). At most 50 in all.
    readonly property var live: [...server.trackedNotifications.values].reverse()
    property var restored: []
    readonly property var list: {
        const shown = new Set(live.map(key))
        return live.concat(restored.filter(r => !shown.has(key(r)))).slice(0, 50)
    }
    readonly property int count: list.length
    property var toast: null
    // While a reply is being typed, the popup stays as it is.
    property bool replying: false
    onToastChanged: replying = false
    property var times: ({})

    function time(n) {
        const at = n.restored ? new Date(n.time) : times[n.id]
        return at ? Qt.formatTime(at, prefs.timeFormat) : ""
    }
    // Sandboxed apps send no name, only which app they are.
    function entry(n) { return DesktopEntries.heuristicLookup(n.desktopEntry || n.appName) }
    function appName(n) {
        const found = entry(n)
        return n.appName || (found ? found.name : "Notification")
    }
    function appIcon(n) {
        const found = entry(n)
        const name = n.appIcon || (found ? found.icon : "")
        if (!name) return ""
        // Local files only; a web address would be fetched (see NotificationIcon).
        if (name.startsWith("/") || name.includes(":")) return /^(\/|file:|image:)/.test(name) ? name : ""
        return Quickshell.iconPath(name, true)
    }
    // Bring a listed notification back as a popup, to answer it.
    function reply(n) { toast = n }
    // Bodies may carry markup and newlines; show them as one plain line.
    function plain(text) { return text.replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim() }
    // Stop popping up, but keep it in the list.
    function hideToast() {
        const n = toast
        toast = null
        if (n && n.transient) n.expire()
    }
    // What clicking a notification does: open what it is about. The app's own
    // "default" action runs (or its only button, or one that opens or shows
    // something). Then its window comes forward, or, with none open, the app
    // starts. Wayland often keeps an app from raising itself, so Eidos does it.
    function open(n) {
        // A screenshot or recording Eidos saved: its folder opens, with the file
        // picked out. Done here, not by the notification's own "Open" button,
        // whose sender may have stopped waiting long before the click.
        const file = savedFile(n)
        if (file !== "") {
            console.info("[notification-open]", JSON.stringify({ app: n.appName, folderOf: file }))
            showInFolder(file)
            // It stays in the list, to open the folder again later.
            if (toast === n) toast = null
            return
        }
        const actions = n.actions || []
        // No "default": its only button, or one that opens or shows something
        // (a screenshot's "Open file", a mail's "View").
        const action = actions.find(a => a.identifier === "default")
            ?? (actions.length === 1 ? actions[0] : null)
            ?? actions.find(a => /^(file|open|view|show|activate)/i.test(a.identifier) || /^(open|view|show)\b/i.test(a.text))
            ?? null
        const app = appFor(n)
        const win = windowOf(app)
        console.info("[notification-open]", JSON.stringify({ app: n.appName, entry: n.desktopEntry,
            actions: actions.map(a => a.identifier), ran: action ? action.identifier : "",
            window: win ? win.appId : "", launch: app.launch ? app.launch.id : "" }))
        const resident = n.resident
        if (toast === n) toast = null
        if (action) action.invoke()
        if (win) focusApp(win.appId)
        // Nothing open: start the app, unless its own action is opening it.
        else if (app.launch && OpenWindows.ready && !(action && action.identifier === "default")) Launch.app(app.launch)
        else focusApp(app.id || n.appName)
        if (!resident) root.dismiss(n)
    }
    // The file a saved-screenshot or recording notification is about: told
    // outright (x-eidos-file), or, from before that, its picture or its text.
    function savedFile(n) {
        const hinted = String(n.hints ? n.hints["x-eidos-file"] || "" : "")
        if (hinted.startsWith("/")) return hinted
        if (n.appName !== "Eidos" || !(n.actions || []).some(a => a.identifier === "folder")) return ""
        const image = String(n.image || "").replace(/^file:\/\//, "")
        if (image.startsWith("/")) return image
        const body = String(n.body || "").trim()
        return body.startsWith("/") ? body : ""
    }
    // The file's folder opens in the chosen file manager (Prefs fileManager,
    // or the system default), with the file selected where it can be. Asked
    // by name: the shared "show this file" request can wake another file
    // manager instead.
    function showInFolder(file) {
        folderOpener.command = [Quickshell.shellPath("scripts/open-folder.sh"), String(root.prefs.values.fileManager || ""), "select", file]
        folderOpener.running = true
    }
    // A file manager already running shows the folder but stays behind
    // (Wayland keeps apps from raising themselves), so it is brought to the
    // front. The script prints which one it used.
    property string fileManager: ""
    Process {
        id: folderOpener
        stdout: StdioCollector { onStreamFinished: { root.fileManager = text.trim(); if (root.fileManager !== "") raiseFiles.restart() } }
    }
    Timer { id: raiseFiles; interval: 500; onTriggered: root.focusApp(root.fileManager) }
    // The app behind a notification. A hidden background service (KDE
    // Connect's daemon) stands for its family, so the app people see opens:
    // org.kde.kdeconnect.daemon becomes org.kde.kdeconnect.app.
    function appFor(n) {
        const found = entry(n)
        const id = String(n.desktopEntry || (found ? found.id : "") || "").replace(/\.desktop$/, "")
        let launch = found && !found.noDisplay ? found : null
        let family = id
        // Only a real, hidden service stands for its family; an app that is
        // not installed must not open a stranger that shares its prefix.
        if (!launch && found && found.noDisplay && id.split(".").length >= 3) {
            family = id.split(".").slice(0, -1).join(".")
            const kin = DesktopEntries.applications.values.filter(e => !e.noDisplay && String(e.id).startsWith(family + "."))
            launch = kin.find(e => /\.app$/.test(e.id)) ?? kin[0] ?? null
        }
        if (!launch && n.appName) {
            const name = String(n.appName).toLowerCase()
            launch = DesktopEntries.applications.values.find(e => !e.noDisplay && String(e.name).toLowerCase() === name) ?? null
        }
        return { id: id.toLowerCase(), family: family.toLowerCase(), launch: launch }
    }
    // An open window of that app: the same desktop file, the visible app it
    // stands for, or, for a hidden service, any app of its family.
    function windowOf(app) {
        const ids = [app.id, app.launch ? String(app.launch.id).toLowerCase() : ""].filter(s => s !== "")
        const wins = (OpenWindows.list || []).filter(w => {
            const a = String(w.appId).toLowerCase().replace(/\.desktop$/, "")
            return ids.includes(a) || (app.family !== app.id && a.startsWith(app.family + "."))
        })
        return wins.find(w => w.active) ?? wins[wins.length - 1] ?? null
    }
    // Raise the newest window of an app, matched by desktop file or window
    // class. Runs a moment later, so a window the action just opened is the
    // one raised. KWin is asked through a one-off script, like WindowList.
    function focusApp(app) {
        const id = String(app).replace(/\.desktop$/, "").toLowerCase()
        if (!/^[a-z0-9._-]+$/.test(id)) return
        Quickshell.execDetached(["sh", "-c",
            'sleep 0.35; f="$XDG_RUNTIME_DIR/eidos-notify-focus.js"; ' +
            'printf \'const id = "%s"; const short = id.split(".").pop(); ' +
            'const mine = w => { const d = String(w.desktopFileName || "").toLowerCase(), c = String(w.resourceClass || "").toLowerCase(); return w.normalWindow && (d === id || c === id || d.split(".").pop() === short || c === short); }; ' +
            'const wins = workspace.stackingOrder.filter(mine); const w = wins[wins.length - 1]; ' +
            'if (w) { if (!w.onAllDesktops && w.desktops.length) workspace.currentDesktop = w.desktops[0]; w.minimized = false; workspace.activeWindow = w; }\\n\' "$1" > "$f"; ' +
            'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@" >/dev/null; }; ' +
            'k unloadScript eidos-notify-focus; k loadScript "$f" eidos-notify-focus && k start',
            "sh", id])
    }
    function dismiss(n) {
        if (toast === n) toast = null
        // The list hands out copies of the kept ones, so they are matched by
        // what they say, not by identity (that never matched, and a swiped
        // one stayed behind as a blank row). A live one takes any kept copy
        // of itself with it, so the copy cannot step into its place.
        const k = key(n)
        if (n.restored) restored = restored.filter(r => !(key(r) === k && r.time === n.time))
        else {
            if (restored.some(r => key(r) === k)) restored = restored.filter(r => key(r) !== k)
            n.dismiss()
        }
    }
    function clear() {
        toast = null
        restored = []
        for (const n of live) n.dismiss()
    }

    // ---- Kept across restarts --------------------------------------------
    // The list is written to notifications.json a moment after it changes
    // (only what is in it: dismissed and cleared ones go from the file too)
    // and read back when Eidos starts. Brought back, a notification keeps its
    // words, icon, picture (if it is a file) and time; its buttons are gone,
    // as the app that sent it is no longer listening for them.
    function key(n) { return (n.appName || "") + "\u0001" + (n.summary || "") + "\u0001" + (n.body || "") }
    function localFile(source) {
        const s = String(source || "")
        return s.startsWith("/") ? s : s.startsWith("file://") ? decodeURIComponent(s.slice(7)) : ""
    }
    property bool fileRead: false   // nothing is written before the saved list is read, or it would be lost
    function save() {
        if (!fileRead) return
        const kept = list.filter(n => !n.transient).map(n => ({
            appName: n.appName || "", desktopEntry: n.desktopEntry || "",
            appIcon: n.restored ? n.appIcon : appIcon(n),
            summary: n.summary || "", body: n.body || "",
            image: n.restored ? n.image : localFile(n.image),
            time: n.restored ? n.time : (times[n.id] ? times[n.id].getTime() : Date.now()),
            file: n.restored ? n.file : savedFile(n)   // a screenshot's file, so a click still opens its folder
        }))
        store.setText(JSON.stringify(kept))
    }
    function restore(text) {
        let saved = []
        try { saved = JSON.parse(text) } catch (e) {}
        if (!Array.isArray(saved)) saved = []
        restored = saved.map(r => ({
            restored: true, appName: r.appName, desktopEntry: r.desktopEntry, appIcon: r.appIcon,
            summary: r.summary, body: r.body, image: r.image || "", time: r.time, file: r.file || "",
            hints: r.file ? { "x-eidos-file": r.file } : {}, actions: [], hasInlineReply: false, resident: false, transient: false
        }))
        // Live ones still here after a reload get their first time back.
        const at = {}
        for (const r of restored) at[key(r)] = r.time
        const times = Object.assign({}, root.times)
        for (const n of live) if (at[key(n)]) times[n.id] = new Date(at[key(n)])
        root.times = times
        fileRead = true
    }
    onListChanged: saving.restart()
    Timer { id: saving; interval: 1000; onTriggered: root.save() }
    FileView {
        id: store
        path: Quickshell.statePath("notifications.json")
        printErrors: false
        onLoaded: root.restore(text())
        onLoadFailed: root.fileRead = true   // none saved yet
    }

    function playSound(name) {
        if (String(name).startsWith("/")) { Quickshell.execDetached(["timeout", "8", "pw-play", name]); return }
        // "camera" is the desktop's own shutter; the rest ship with Eidos.
        const file = name === "camera" ? "/usr/share/sounds/freedesktop/stereo/camera-shutter.oga" : Quickshell.shellPath("sounds/" + name + ".wav")
        Quickshell.execDetached(["timeout", "5", "pw-play", file])
    }

    NotificationServer {
        id: server
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        inlineReplySupported: true
        persistenceSupported: true
        onNotification: n => {
            // After a reload, one already listed keeps the time it first came.
            const before = n.lastGeneration ? root.restored.find(r => root.key(r) === root.key(n)) : null
            root.times[n.id] = before ? new Date(before.time) : new Date()
            n.tracked = true
            const id = n.id
            n.closed.connect(() => { delete root.times[id]; if (root.toast === n) root.toast = null })
            if (n.lastGeneration) return

            const critical = n.urgency === NotificationUrgency.Critical
            if (root.prefs.values.focus && !critical) return
            if (!root.replying) root.toast = n
            const silent = n.hints["suppress-sound"] === true
            if (root.prefs.values.notificationSound && !silent && !cooldown.running) {
                cooldown.start()
                root.playSound(root.prefs.values.sound)
            }
            // Keep the list short; the oldest goes first.
            const all = server.trackedNotifications.values
            if (all.length > 50) all[0].expire()
            // With the kept ones counted too, the oldest kept ones go first.
            const room = 50 - all.length
            if (root.restored.length > room) root.restored = root.restored.slice(0, Math.max(0, room))
        }
    }
    // A burst of messages plays the sound once.
    Timer { id: cooldown; interval: 1500 }
}

