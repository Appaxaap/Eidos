import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Eidos is the desktop's notification server. Everything received stays in
// `list` until dismissed; `toast` is the one currently popping up.
Scope {
    id: root
    required property var prefs
    readonly property var list: [...server.trackedNotifications.values].reverse()
    readonly property int count: list.length
    property var toast: null
    // While a reply is being typed, the popup stays as it is.
    property bool replying: false
    onToastChanged: replying = false
    property var times: ({})

    function time(n) { return times[n.id] ? Qt.formatTime(times[n.id], prefs.timeFormat) : "" }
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
    // What clicking a notification does in any desktop: open it in its app.
    function open(n) {
        const action = n.actions.find(a => a.identifier === "default")
        if (toast === n) toast = null
        if (action) action.invoke()
        else n.dismiss()
    }
    function dismiss(n) {
        if (toast === n) toast = null
        n.dismiss()
    }
    function clear() {
        toast = null
        for (const n of list) n.dismiss()
    }

    function playSound(name) {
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
            root.times[n.id] = new Date()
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
        }
    }
    // A burst of messages plays the sound once.
    Timer { id: cooldown; interval: 1500 }
}
