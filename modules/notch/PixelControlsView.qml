pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import "../../ui"
import "../../ui/components"
import "../../services"

// Quick settings, Pixel style: the volume bar, pages of tiles you swipe through
// (the pencil adds, removes and orders them), the week's weather, the tray and
// the usual buttons. Notifications fill a panel on the right.
Item {
    id: root
    required property var audio
    required property var prefs
    required property var notifications
    property var microphone: null
    property var stats: null   // live speeds for the connected network
    property var keeper: null  // the timer and stopwatch, kept running when the panel closes
    property var weather: null
    property var equalizer: null
    property var player: null            // Eidos's own music player
    signal pageRequested(string page)
    signal dismissed()
    signal replyRequested(var notification)

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var network: wifi ? wifi.networks.values.find(n => n.connected) ?? null : null
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired) ?? null
    readonly property bool wiredUp: !!wired && wired.connected
    readonly property var connectedDevice: adapter ? adapter.devices.values.find(d => d.connected) ?? null : null
    readonly property var battery: UPower.displayDevice
    readonly property bool bluetoothOn: !!(adapter && adapter.enabled)
    // Airplane mode: all networking off (wired and Wi-Fi), and Bluetooth.
    // Read from NetworkManager, so it shows the truth however it was set.
    property bool airplane: false
    function setAirplane(on) {
        if (on) {
            root.prefs.values.airplaneBluetooth = root.bluetoothOn
            if (root.adapter) root.adapter.enabled = false
        } else if (root.prefs.values.airplaneBluetooth && root.adapter) {
            root.adapter.enabled = true
        }
        root.airplane = on   // shown at once; checked again in a moment
        Quickshell.execDetached(["nmcli", "networking", on ? "off" : "on"])
        airplaneRefresh.restart()
    }
    Process {
        id: airplaneState
        command: ["nmcli", "networking"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.airplane = text.trim() === "disabled" }
    }
    Timer { id: airplaneRefresh; interval: 800; onTriggered: airplaneState.running = true }
    property bool nightEnabled: false
    property bool nightInhibited: false

    readonly property bool notificationsShown: prefs.values.notifications
    readonly property int column: 480
    readonly property int gap: 10
    readonly property int tileHeight: 64
    readonly property int tileWidth: (column - gap * 2) / 3

    // "wifi", "bluetooth", "sound" or "battery" shows that list in place of the tiles.
    property string detail: ""
    property string loaded: ""
    property real reveal: detail ? 1 : 0
    Behavior on reveal { NumberAnimation { duration: theme.animation.slow; easing.type: Easing.OutCubic } }
    // Where it was, and back there: see stepAside in Notch.
    property var returning: null
    readonly property var settingsView: detail === "settings" ? details.item : null
    function spot() { return { detail: detail, settings: settingsView ? settingsView.spot() : null } }
    function goTo(place) {
        returning = place.settings
        detail = place.detail
        if (returning && settingsView?.goBack) settingsView.goBack()      // still there from before
    }
    // The apps in the background, where the week's weather is.
    property bool appsShown: false
    onAppsShownChanged: if (!appsShown) tray.close()
    onEditingChanged: if (editing) appsShown = false
    onDetailChanged: if (detail) { loaded = detail; tray.close(); editing = false; if (detail === "settings" && prefs.wantedPage !== "") settingsView?.goBack() }
    property bool editing: false
    property bool dragging: false
    // The open details page: Wi-Fi, Bluetooth and the others each have their own type.
    readonly property var detailPage: details.item
    readonly property bool typing: !!detailPage && !!detailPage.typing
    readonly property bool holding: dragging || (!!detailPage && !!detailPage.holding)
    onEnabledChanged: if (!enabled) { appsShown = false; detail = ""; editing = false }

    implicitHeight: Math.max(main.implicitHeight, details.item ? (details.item as Item).implicitHeight : 0)
    Theme { id: theme; host: root }
    // Everything inside takes Pixel's card colour, not the Look tab's (see Theme).
    readonly property bool eidosPixel: true
    // Pixel style has colours of its own, set in Settings > Quick settings, and
    // does not follow the Look tab's card colour.
    readonly property real opaque: (1 - Accent.backgroundTransparency) * (1 - (prefs.values.pixelCardTransparency || 0))
    function faded(c) { return Qt.rgba(c.r, c.g, c.b, opaque) }
    function shade(c, step) {
        return Qt.rgba(Math.max(0, Math.min(1, c.r + step)), Math.max(0, Math.min(1, c.g + step)), Math.max(0, Math.min(1, c.b + step)), opaque)
    }
    function bright(c) { return c.r * 0.299 + c.g * 0.587 + c.b * 0.114 > 0.5 }
    readonly property string cardChoice: String(prefs.values.pixelCardColor || "")
    readonly property color cardPicked: cardChoice === "wallpaper" ? Accent.darkTint : cardChoice
    readonly property color card: cardChoice === "" ? faded(theme.colors.lift("#17171B")) : shade(cardPicked, 0)
    readonly property color cardHover: cardChoice === "" ? faded(theme.colors.lift("#25252B")) : shade(cardPicked, bright(cardPicked) ? -0.07 : 0.07)
    readonly property string highlightChoice: String(prefs.values.pixelHighlight || "")
    readonly property color highlightSolid: highlightChoice === "" ? theme.colors.accent : highlightChoice
    readonly property color highlight: Qt.rgba(highlightSolid.r, highlightSolid.g, highlightSolid.b, 1 - (prefs.values.pixelHighlightTransparency || 0))
    // Writing on the highlight: dark on a light one, light on a dark one.
    readonly property color ink: bright(highlightSolid) ? "#17171B" : "#F5F5F7"

    // Every tile there is; the first set is what a new user starts with.
    readonly property var starting: prefs.quickTilesStarting
    // The System Settings tiles wait in "Click to add tiles".
    readonly property var catalog: starting.concat(["airplane", "phone", "battery"]).concat(customIds).concat(settingsTiles)
    // Your own tiles, made in Settings > Quick settings: a file, folder or website.
    readonly property var customIds: prefs.customTiles.map(t => "custom:" + t.id)
    function customTile(id) { return id.startsWith("custom:") ? prefs.customTiles.find(t => "custom:" + t.id === id) ?? null : null }
    function openCustom(t) {
        const target = String(t.target || "").trim()
        if (target === "") return
        if (t.kind === "app") { const e = DesktopEntries.byId(target); if (e) Launch.app(e) }
        else if (t.kind === "web") Qt.openUrlExternally(/^[a-z][a-z0-9+.-]*:/i.test(target) ? target : "https://" + target)
        else if (t.kind === "folder") Launch.run([Quickshell.shellPath("scripts/open-folder.sh"), String(prefs.values.fileManager || ""), "open", target.replace(/^~/, Quickshell.env("HOME"))])
        else Launch.run(["xdg-open", target.replace(/^~/, Quickshell.env("HOME"))])
        root.dismissed()
    }
    // System Settings pages, in the order of its sidebar: [name, title, icon, module].
    // Left out: those a tile already covers (Sound, Bluetooth, Wi-Fi, Wallpaper,
    // Night Light, Power), and Application Permissions, which has no page to open.
    readonly property var settingsPages: [
        ["landing", "Quick Settings", "dashboard", "kcm_landingpage"],
        ["mouse", "Mouse & Touchpad", "mouse", "kcm_mouse"],
        ["keyboard", "Keyboard", "keyboard", "kcm_keyboard"],
        ["shortcuts", "Shortcuts", "keyboard_command_key", "kcm_keys"],
        ["gamepad", "Game Controller", "sports_esports", "kcm_gamecontroller"],
        ["display", "Display & Monitor", "monitor", "kcm_kscreen"],
        ["access", "Accessibility", "accessibility_new", "kcm_access"],
        ["disks", "Disks & Cameras", "storage", "kcm_device_automounter"],
        ["thunderbolt", "Thunderbolt", "bolt", "kcm_bolt"],
        ["printers", "Printers", "print", "kcm_printer_manager"],
        ["accounts", "Online Accounts", "account_circle", "kcm_kaccounts"],
        ["themes", "Colors & Themes", "palette", "kcm_lookandfeel"],
        ["fonts", "Text & Fonts", "text_fields", "kcm_fonts"],
        ["animations", "Animations", "animation", "kcm_animations"],
        ["defaults", "Default Apps", "star", "kcm_componentchooser"],
        ["alerts", "Notifications", "notifications", "kcm_notifications"],
        ["windows", "Window Management", "window", "kcm_kwinoptions"],
        ["activities", "Activities", "workspaces", "kcm_activities"],
        ["general", "General Behavior", "settings", "kcm_workspace"],
        ["search", "Search", "search", "kcm_plasmasearch"],
        ["login", "Login Screen", "login", "kcm_plasmalogin"],
        ["locking", "Screen Locking", "lock", "kcm_screenlocker"],
        ["wallet", "KDE Wallet", "wallet", "kcm_kwallet"],
        ["recent", "Recent Files", "history", "kcm_recentFiles"],
        ["feedback", "User Feedback", "feedback", "kcm_feedback"],
        ["region", "Region & Language", "language", "kcm_regionandlang"],
        ["spelling", "Spell Check", "spellcheck", "kcm_spellchecking"],
        ["datetime", "Date & Time", "calendar_month", "kcm_clock"],
        ["daynight", "Day-Night Cycle", "contrast", "kcm_nighttime"],
        ["about", "About this System", "info", "kcm_about-distro"],
        ["users", "Users", "group", "kcm_users"],
        ["autostart", "Autostart", "play_circle", "kcm_autostart"],
        ["session", "Session", "logout", "kcm_smserver"]
    ]
    readonly property var settingsTiles: settingsPages.map(p => "kcm:" + p[0])
    function settingsPage(id) { return settingsPages.find(p => "kcm:" + p[0] === id) ?? null }
    // The Settings tiles were once put on every saved set; take them off again, once.
    Component.onCompleted: { trimSettingsTiles(); addWallpaperTile(); dropAirplaneTile() }
    // Airplane mode is for laptops and tablets: it waits in "add tiles". Taken
    // off a saved set once.
    function dropAirplaneTile() {
        if (prefs.values.quickTilesAirplane) return
        const raw = String(prefs.values.quickTiles || "")
        if (raw !== "" && raw !== "-") {
            const kept = raw.split(",").filter(id => id !== "airplane")
            prefs.values.quickTiles = kept.length ? kept.join(",") : "-"
        }
        prefs.values.quickTilesAirplane = true
    }
    function trimSettingsTiles() {
        if (prefs.values.quickTilesTrimmed) return
        const raw = String(prefs.values.quickTiles || "")
        if (raw !== "" && raw !== "-") {
            const kept = raw.split(",").filter(id => !id.startsWith("kcm:"))
            prefs.values.quickTiles = kept.length ? kept.join(",") : "-"
        }
        prefs.values.quickTilesTrimmed = true
    }
    // The wallpaper button became a tile: put it on a saved set, once.
    // Once: PC usage and Running apps join a set saved before they existed, at
    // the end of its first page, moving what was there along.
    function addUsageTiles() {
        if (prefs.values.quickTilesUsage) return
        const raw = String(prefs.values.quickTiles || "")
        if (raw !== "" && raw !== "-") {
            const kept = raw.split(",").filter(id => id !== "usage" && id !== "tasks")
            kept.splice(7, 0, "usage", "tasks")
            prefs.values.quickTiles = kept.join(",")
        }
        prefs.values.quickTilesUsage = true
    }
    // The equalizer too: the first tile of the second page.
    function addEqualizerTile() {
        if (prefs.values.quickTilesEqualizer) return
        const raw = String(prefs.values.quickTiles || "")
        if (raw !== "" && raw !== "-" && !raw.split(",").includes("equalizer")) {
            const list = raw.split(",")
            list.splice(9, 0, "equalizer")
            prefs.values.quickTiles = list.join(",")
        }
        equalizerAdded.start()
    }
    // Apart from the list: two settings written together can lose one.
    Timer { id: equalizerAdded; interval: 400; onTriggered: root.prefs.values.quickTilesEqualizer = true }
    // And the music player, once the equalizer's is in: the two would both
    // change the list from what it was.
    function addMusicTile() {
        if (prefs.values.quickTilesMusic || !prefs.values.quickTilesEqualizer) return
        const raw = String(prefs.values.quickTiles || "")
        if (raw !== "" && raw !== "-" && !raw.split(",").includes("music")) {
            const list = raw.split(",")
            list.splice(list.includes("equalizer") ? list.indexOf("equalizer") + 1 : 9, 0, "music")
            prefs.values.quickTiles = list.join(",")
        }
        musicAdded.start()
    }
    Timer { id: musicAdded; interval: 400; onTriggered: root.prefs.values.quickTilesMusic = true }
    // The notes, after it.
    function addNotesTile() {
        if (prefs.values.quickTilesNotes || !prefs.values.quickTilesMusic) return
        const raw = String(prefs.values.quickTiles || "")
        if (raw !== "" && raw !== "-" && !raw.split(",").includes("notes")) {
            const list = raw.split(",")
            list.splice(list.includes("music") ? list.indexOf("music") + 1 : list.length, 0, "notes")
            prefs.values.quickTiles = list.join(",")
        }
        notesAdded.start()
    }
    Timer { id: notesAdded; interval: 400; onTriggered: root.prefs.values.quickTilesNotes = true }
    function addWallpaperTile() {
        addUsageTiles()
        addEqualizerTile()
        addMusicTile()
        addNotesTile()
        if (prefs.values.quickTilesWallpaper) return
        const raw = String(prefs.values.quickTiles || "")
        if (raw !== "" && raw !== "-" && !raw.split(",").includes("wallpaper")) prefs.values.quickTiles = raw + ",wallpaper"
        prefs.values.quickTilesWallpaper = true
    }
    function usable(id) { return catalog.includes(id) && (id !== "battery" || !!(battery && battery.isLaptopBattery)) }
    readonly property var tiles: {
        const raw = String(prefs.values.quickTiles || "")
        if (raw === "") return starting.filter(usable)
        return raw.split(",").filter(usable)
    }
    // While editing: the tiles not on the list being edited.
    readonly property var spares: {
        const shown = []
        for (let i = 0; i < editModel.count; i++) shown.push(editModel.get(i).tid)
        return editing ? catalog.filter(id => usable(id) && !shown.includes(id)) : []
    }

    function settings(module) { Launch.run(["kcmshell6", module]); root.dismissed() }
    function refresh() { nightState.running = true; airplaneState.running = true }
    function toggleNightLight() {
        if (!nightEnabled) { settings("kcm_nightlight"); return }
        Quickshell.execDetached(["qdbus6", "org.kde.kglobalaccel", "/component/kwin", "invokeShortcut", "Toggle Night Color"])
        nightRefresh.restart()
    }
    function powerName(profile) {
        return profile === PowerProfile.PowerSaver ? "Power saver" : profile === PowerProfile.Performance ? "Performance" : "Balanced"
    }
    function cyclePower() {
        const order = [PowerProfile.PowerSaver, PowerProfile.Balanced].concat(PowerProfiles.hasPerformanceProfile ? [PowerProfile.Performance] : [])
        PowerProfiles.profile = order[(order.indexOf(PowerProfiles.profile) + 1) % order.length]
    }

    // What a tile shows. Reads the live state, so the tiles follow it.
    function describe(id) {
        const page = settingsPage(id)
        if (page) return { icon: page[2], title: page[1], sub: "Settings", arrow: true }
        const own = customTile(id)
        if (own) return { icon: own.kind === "web" ? "language" : own.kind === "folder" ? "folder" : own.kind === "app" ? "apps" : "draft",
            image: own.icon || (own.appIcon ? Quickshell.iconPath(own.appIcon, true) : ""),
            title: own.title || "Tile", sub: own.sub || "" }
        switch (id) {
        // Ethernet when plugged in, else Wi-Fi: the same icon as the bar.
        case "wifi": {
            if (root.wiredUp) {
                const name = root.wired.network ? root.wired.network.name : ""
                return { icon: "lan", title: "Networks", on: true, arrow: true, sub: name.length > 0 ? name : "Ethernet" }
            }
            return { icon: Networking.wifiEnabled ? "wifi" : "wifi_off", title: "Networks", on: Networking.wifiEnabled && !!root.network, arrow: true,
                sub: !Networking.wifiEnabled ? "Wi-Fi off" : root.network ? root.network.name : "Not connected" }
        }
        case "bluetooth": return { icon: root.bluetoothOn ? "bluetooth" : "bluetooth_disabled", title: "Bluetooth", on: root.bluetoothOn, arrow: true,
            sub: !root.bluetoothOn ? "Off" : root.connectedDevice ? root.connectedDevice.name : "On" }
        case "focus": return { icon: root.prefs.values.focus ? "do_not_disturb_on" : "notifications", title: "Do not disturb", on: root.prefs.values.focus,
            sub: root.prefs.values.focus ? "On" : "Off" }
        case "night": return { icon: "bedtime", title: "Night Light", on: root.nightEnabled && !root.nightInhibited,
            sub: !root.nightEnabled ? "Set up" : root.nightInhibited ? "Off" : "On" }
        case "sound": return { icon: root.audio.icon, title: "Sound", on: !root.audio.muted, arrow: true,
            sub: root.audio.muted ? "Muted" : Math.round(root.audio.volume * 100) + "%" }
        case "mic": {
            const muted = !!(root.microphone && root.microphone.muted)
            return { icon: muted ? "mic_off" : "mic", title: "Microphone", on: !muted, sub: muted ? "Muted" : "On", arrow: true }
        }
        case "airplane": return { icon: "airplanemode_active", title: "Airplane mode", on: root.airplane, sub: root.airplane ? "All connections off" : "Off" }
        case "caffeine": return { icon: "coffee", title: "Caffeine", on: Caffeine.active, sub: Caffeine.active ? "Staying awake" : "Off" }
        case "power": return { icon: PowerProfiles.profile === PowerProfile.PowerSaver ? "eco" : PowerProfiles.profile === PowerProfile.Performance ? "turbo" : "balanced",
            title: "Power mode", on: PowerProfiles.profile !== PowerProfile.Balanced, sub: root.powerName(PowerProfiles.profile) }
        case "battery": return { icon: UPower.onBattery ? "battery_full" : "battery_charging", title: "Battery", arrow: true,
            sub: root.battery ? Math.round(root.battery.percentage * 100) + "%" + (UPower.onBattery ? "" : ", charging") : "" }
        case "screenshot": return { icon: "crop", title: "Screenshot", sub: "Capture the screen" }
        case "clipboard": return { icon: "content_paste", title: "Clipboard", sub: "Things you copied" }
        case "calculator": return { icon: "calculate", title: "Calculator" }
        case "timer": {
            const k = root.keeper
            const busy = !!(k && k.busy)
            return { icon: "timer", title: "Timer", on: busy, arrow: true, sub: busy ? "Running" : "Timer and stopwatch" }
        }
        case "equalizer": return { icon: "equalizer", title: "Equalizer", on: root.prefs.values.equalizer, arrow: true,
            sub: !root.prefs.values.equalizer ? "Off" : root.equalizer && root.equalizer.preset || "Your own setting" }
        case "music": return { icon: "album", title: "Music player", on: !!root.player && root.player.playing,
            sub: root.player && root.player.status !== "stopped" && root.player.now.title || "Play your own music" }
        case "notes": return { icon: "sticky_note_2", title: "Notes", sub: "Write something down" }
        case "tasks": return { icon: "dashboard", title: "Running apps", sub: "See and close" }
        case "usage": return { icon: "monitoring", title: "PC usage", sub: root.stats && root.stats.memoryTotal > 0
            ? "CPU " + Math.round(root.stats.cpu * 100) + "%  RAM " + Math.round(root.stats.memoryUsed / root.stats.memoryTotal * 100) + "%" : "" }
        case "lock": return { icon: "lock", title: "Lock screen" }
        case "emoji": return { icon: "mood", title: "Emoji" }
        case "wallpaper": return { icon: "wallpaper", title: "Wallpaper", arrow: true }
        case "phone": return { icon: "smartphone", title: "KDE Connect", arrow: true }
        }
        return { icon: "apps", title: id }
    }
    // A click on a tile; `side` is the arrow at its end, which opens more.
    function press(id, side) {
        const page = settingsPage(id)
        if (page) { Launch.run(["systemsettings", page[3]]); root.dismissed(); return }
        const own = customTile(id)
        if (own) { openCustom(own); return }
        switch (id) {
        case "wifi": root.detail = "wifi"; return   // the Networks list, wired and Wi-Fi
        case "bluetooth": root.detail = "bluetooth"; return   // the device list, with its own on/off switch
        case "focus": root.prefs.values.focus = !root.prefs.values.focus; return
        case "night": root.toggleNightLight(); return
        case "sound": root.detail = "sound"; return   // volume, outputs and apps
        case "mic": root.detail = "mic"; return   // volume, which microphone, apps listening
        case "airplane": root.setAirplane(!root.airplane); return
        case "caffeine": Caffeine.toggle(); return
        case "power": root.cyclePower(); return
        case "battery": root.detail = "battery"; return
        case "timer": if (root.keeper) root.detail = "timer"; else root.pageRequested("timer"); return
        case "wallpaper": root.detail = "wallpaper"; return
        case "screenshot": case "clipboard": case "emoji": case "music": case "notes": root.pageRequested(id); return
        case "usage": case "tasks": case "equalizer": root.detail = id; return   // open in here too
        case "calculator": root.detail = "calculator"; return   // opens in here, like the timer
        case "phone": Launch.run(["kdeconnect-app"]); root.dismissed(); return
        case "lock": root.dismissed(); Quickshell.execDetached(["loginctl", "lock-session"]); return
        }
    }

    // The pencil: the tiles become one list to drag about, with the rest below.
    ListModel { id: editModel }
    function startEditing() {
        editModel.clear()
        for (const id of tiles) editModel.append({ tid: id })
        editing = true
    }
    function saveTiles() {
        const ids = []
        for (let i = 0; i < editModel.count; i++) ids.push(editModel.get(i).tid)
        root.prefs.values.quickTiles = ids.length ? ids.join(",") : "-"
    }
    function addTile(id) { editModel.append({ tid: id }); saveTiles() }
    function removeTile(index) { editModel.remove(index); saveTiles() }
    function resetTiles() {
        root.prefs.values.quickTiles = ""
        editModel.clear()
        for (const id of starting.filter(usable)) editModel.append({ tid: id })
    }

    Process {
        id: nightState
        command: ["qdbus6", "org.kde.KWin", "/org/kde/KWin/NightLight", "org.freedesktop.DBus.Properties.GetAll", "org.kde.KWin.NightLight"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.nightEnabled = /^enabled: true$/m.test(text)
                root.nightInhibited = /^inhibited: true$/m.test(text)
            }
        }
    }
    Timer { id: nightRefresh; interval: 300; onTriggered: root.refresh() }

    // One tile: an icon, a name and what it is set to. Lit when on.
    component Tile: Rectangle {
        id: tile
        required property string tid
        property bool editing: false
        readonly property var info: root.describe(tid)
        readonly property bool lit: !!info.on && !editing
        readonly property color ink: lit ? root.ink : theme.colors.primaryText
        width: root.tileWidth
        height: root.tileHeight
        radius: 24
        color: lit ? (mouse.containsMouse ? Qt.lighter(root.highlight, 1.08) : root.highlight)
            : mouse.containsMouse && !editing ? root.cardHover : root.card
        opacity: info.off ? 0.5 : 1
        Behavior on color { ColorAnimation { duration: theme.animation.normal } }
        Glyph { id: icon; x: 16; anchors.verticalCenter: parent.verticalCenter; code: tile.info.icon; size: 18; color: tile.ink; opacity: tileImage.status === Image.Ready ? 0 : 1 }
        // A custom tile's own picture, in the icon's place.
        Image {
            id: tileImage
            anchors.centerIn: icon
            width: 24; height: 24
            visible: status === Image.Ready
            // A path from your pictures, or an app's icon as Quickshell gives it.
            source: !tile.info.image ? "" : tile.info.image.startsWith("/") ? "file://" + tile.info.image : tile.info.image
            sourceSize: Qt.size(48, 48)
            fillMode: Image.PreserveAspectFit
            smooth: true
            cache: false
        }
        Column {
            anchors.left: icon.right; anchors.leftMargin: 10
            anchors.right: parent.right; anchors.rightMargin: tile.editing ? 32 : tile.info.arrow ? 30 : 12
            anchors.verticalCenter: parent.verticalCenter
            StyledText { width: parent.width; elide: Text.ElideRight; text: tile.info.title; color: tile.ink; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
            StyledText {
                width: parent.width
                visible: text !== ""
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: tile.info.sub || ""
                color: tile.lit ? Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.72) : theme.colors.secondaryText
                font.pixelSize: theme.typography.label
            }
        }
        Glyph {
            visible: !!tile.info.arrow && !tile.editing
            anchors.right: parent.right; anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            code: "chevron_right"; size: 11; color: tile.ink
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            enabled: !tile.editing
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.press(tile.tid, false)
        }
        // The arrow end opens the list or app behind the tile.
        MouseArea {
            visible: !!tile.info.arrow && !tile.editing
            anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
            width: 36
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.press(tile.tid, true)
        }
    }

    // The wheel turns a page, once per notch. Some mice send a notch in small
    // steps (this one in eighths), so the steps add up until they make one;
    // turning the other way starts the count again.
    property real wheelSum: 0
    function wheelPage(wheel, page, pages, go) {
        wheel.accepted = true
        const d = Math.abs(wheel.angleDelta.x) > Math.abs(wheel.angleDelta.y) ? wheel.angleDelta.x : wheel.angleDelta.y
        if (d === 0) return
        if (Math.sign(d) !== Math.sign(wheelSum) || !wheelIdle.running) wheelSum = 0
        wheelSum += d
        wheelIdle.restart()
        if (wheelPause.running || Math.abs(wheelSum) < 100) return
        const step = wheelSum < 0 ? 1 : -1
        wheelSum = 0
        go(Math.max(0, Math.min(pages - 1, page + step)))
        wheelPause.restart()
    }
    Timer { id: wheelIdle; interval: 250 }          // a pause forgets a part-turned notch

    // A round badge on a tile while editing: take it off, or put it on.
    component Badge: Rectangle {
        id: badge
        property string code
        signal clicked()
        width: 22; height: 22; radius: 11
        color: badgeMouse.containsMouse ? Qt.lighter(root.highlight, 1.1) : root.highlight
        Glyph { anchors.centerIn: parent; code: badge.code; size: 11; color: root.ink }
        MouseArea { id: badgeMouse; anchors.fill: parent; anchors.margins: -4; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: badge.clicked() }
    }

    Column {
        id: main
        width: root.column
        spacing: root.gap
        opacity: Math.max(0, 1 - root.reveal * 2)
        x: -32 * root.reveal
        enabled: !root.detail

        // Volume, where the phone keeps its brightness bar.
        Rectangle {
            id: volume
            visible: !root.editing
            width: parent.width
            height: 52
            radius: height / 2
            color: root.card
            readonly property real level: root.audio.volume
            Rectangle {
                id: fill
                width: Math.max(volume.height, volume.width * volume.level)
                height: parent.height
                radius: height / 2
                color: root.audio.muted ? root.cardHover : root.highlight
                Behavior on width { enabled: !slide.pressed; NumberAnimation { duration: theme.animation.fast } }
            }
            StyledText {
                anchors.right: parent.right; anchors.rightMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                visible: fill.width < volume.width - 70
                text: root.audio.muted ? "Muted" : Math.round(volume.level * 100) + "%"
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
                font.weight: Font.DemiBold
            }
            MouseArea {
                id: slide
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function set(x) { root.audio.setVolume(Math.max(0, Math.min(1, x / volume.width))) }
                onPressed: mouse => set(mouse.x)
                onPositionChanged: mouse => { if (pressed) set(mouse.x) }
                onWheel: wheel => root.audio.setVolume(Math.max(0, Math.min(1, volume.level + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
            }
            // The icon rides the end of the bar; clicking it mutes.
            Rectangle {
                x: fill.width - width - 6
                anchors.verticalCenter: parent.verticalCenter
                width: 40; height: 40; radius: 20
                color: muteMouse.containsMouse ? Qt.rgba(root.ink.r, root.ink.g, root.ink.b, 0.12) : "transparent"
                Glyph { anchors.centerIn: parent; code: root.audio.icon; size: 17; color: root.audio.muted ? theme.colors.primaryText : root.ink }
                MouseArea { id: muteMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.audio.toggleMute() }
            }
        }

        // The tiles, nine to a page.
        Item {
            visible: !root.editing
            width: parent.width
            height: pager.height
            ListView {
                id: pager
                width: parent.width
                height: root.tileHeight * 3 + root.gap * 2
                orientation: ListView.Horizontal
                snapMode: ListView.SnapOneItem
                highlightRangeMode: ListView.StrictlyEnforceRange
                highlightMoveDuration: theme.animation.slow
                boundsBehavior: Flickable.StopAtBounds
                // A quick flick turns the page, even a short one.
                flickDeceleration: 650
                maximumFlickVelocity: 12000
                clip: true
                model: Math.max(1, Math.ceil(root.tiles.length / 9))
                delegate: Grid {
                    id: page
                    required property int index
                    width: pager.width
                    height: pager.height
                    columns: 3
                    spacing: root.gap
                    Repeater {
                        model: root.tiles.slice(page.index * 9, page.index * 9 + 9)
                        Tile { required property string modelData; tid: modelData }
                    }
                }
            }
            // The wheel turns the page, once per notch.
            MouseArea {
                anchors.fill: pager
                acceptedButtons: Qt.NoButton
                onWheel: wheel => root.wheelPage(wheel, pager.currentIndex, pager.count, p => pager.currentIndex = p)
            }
            Timer { id: wheelPause; interval: 320 }
        }

        // Editing: drag a tile onto another's place; the badge takes it off.
        // Arranging shows three rows, like the tiles themselves; adding shows up
        // to six. More turns into pages, side by side.
        Column {
            id: editColumn
            visible: root.editing
            width: parent.width
            spacing: root.gap
            // The way back, like the settings pages. Back keeps the changes.
            // Reset sits up here, so the tiles get the room.
            PageHeader {
                id: editHeader
                width: parent.width; title: "Edit tiles"; switchable: false
                onBack: { root.saveTiles(); root.editing = false }
                StyledText {
                    anchors.right: resetButton.left; anchors.rightMargin: theme.spacing.md
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Hold to move · swipe for more"
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.label
                }
                Rectangle {
                    id: resetButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: resetText.width + 24; height: 28; radius: 14
                    color: resetMouse.containsMouse ? root.cardHover : root.card
                    StyledText { id: resetText; anchors.centerIn: parent; text: "Reset"; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                    MouseArea { id: resetMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.resetTiles() }
                }
            }
            Item {
                id: editArea
                readonly property int perPage: 9
                readonly property int pages: Math.max(1, Math.ceil(editModel.count / perPage))
                property var held: null   // the tile being dragged
                property int page: 0
                onPagesChanged: page = Math.min(page, pages - 1)
                readonly property int cellWidth: root.tileWidth + root.gap
                readonly property int cellHeight: root.tileHeight + root.gap
                readonly property int pageWidth: root.column + root.gap
                width: parent.width
                height: Math.max(1, Math.ceil(Math.min(editModel.count, perPage) / 3)) * cellHeight - root.gap
                clip: true
                // Held against an edge, the page turns and the tile goes with it:
                // to the first place going right, the last going left. It keeps
                // turning while the tile stays there.
                function nudge(face) {
                    const at = face.mapToItem(editArea, face.width / 2, face.height / 2)
                    const way = at.x > width - 50 ? 1 : at.x < 50 ? -1 : 0
                    if (way === 0) { turn.stop(); return }
                    if (turn.running && turn.way === way) return
                    turn.way = way
                    turn.restart()
                }
                Timer {
                    id: turn
                    property int way: 0
                    interval: 600
                    repeat: true
                    onTriggered: {
                        const face = editArea.held
                        const last = editModel.count - 1
                        const next = editArea.page + way
                        if (!face || next < 0 || next * editArea.perPage > last) { stop(); return }
                        const to = way > 0 ? next * editArea.perPage : Math.min(last, next * editArea.perPage + editArea.perPage - 1)
                        if (to !== face.from) editModel.move(face.from, to, 1)
                        editArea.page = next
                    }
                }
                // A quick drag sideways swipes the pages; the strip follows the pointer.
                property real swipe: 0
                property bool swiping: false
                property real swipeFrom: 0
                // How fast it was moving at the end, so a quick flick turns the page.
                property real swipeSpeed: 0
                property real lastX: 0
                property real lastTime: 0
                function swipeStart(x) { swipeFrom = x; swipe = 0; swipeSpeed = 0; lastX = x; lastTime = Date.now() }
                function swipeMove(x) {
                    const now = Date.now()
                    if (now > lastTime) swipeSpeed = 0.6 * swipeSpeed + 0.4 * (x - lastX) / (now - lastTime)   // pixels a millisecond
                    lastX = x; lastTime = now
                    const dx = x - swipeFrom
                    if (!swiping && Math.abs(dx) < 10) return false
                    swiping = true
                    // Past the first or last page it gives a little, then stops.
                    const edge = (page === 0 && dx > 0) || (page === pages - 1 && dx < 0)
                    swipe = edge ? dx / 4 : dx
                    return true
                }
                function swipeEnd() {
                    if (!swiping) return
                    // Far enough, or flicked (fast, the same way, and still moving).
                    const flung = Math.abs(swipeSpeed) > 0.45 && Math.abs(swipe) > 12 && Math.sign(swipeSpeed) === Math.sign(swipe) && Date.now() - lastTime < 120
                    const step = swipe < -60 || (flung && swipe < 0) ? 1 : swipe > 60 || (flung && swipe > 0) ? -1 : 0
                    swiping = false
                    swipe = 0
                    page = Math.max(0, Math.min(pages - 1, page + step))
                }
                // The gaps between tiles swipe too.
                MouseArea {
                    anchors.fill: parent
                    cursorShape: editArea.swiping ? Qt.ClosedHandCursor : Qt.ArrowCursor
                    onPressed: mouse => editArea.swipeStart(mouse.x)
                    onPositionChanged: mouse => editArea.swipeMove(mouse.x)
                    onReleased: editArea.swipeEnd()
                    onCanceled: editArea.swipeEnd()
                }
                Item {
                    x: -editArea.page * editArea.pageWidth + editArea.swipe
                    Behavior on x { enabled: !editArea.swiping; NumberAnimation { duration: theme.animation.slow; easing.type: Easing.OutCubic } }
                    Repeater {
                        model: editModel
                        delegate: Item {
                            id: slot
                            required property string tid
                            required property int index
                            readonly property int within: index % editArea.perPage
                            x: Math.floor(index / editArea.perPage) * editArea.pageWidth + (within % 3) * editArea.cellWidth
                            y: Math.floor(within / 3) * editArea.cellHeight
                            Behavior on x { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
                            Behavior on y { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
                            width: root.tileWidth
                            height: root.tileHeight
                            z: editArea.held === face ? 10 : 0      // the held tile goes over the rest
                            // Its place moves as the others make room; the held tile stays under the pointer.
                            onXChanged: if (grab.armed) grab.follow(grab.last)
                            onYChanged: if (grab.armed) grab.follow(grab.last)
                            DropArea {
                                anchors.fill: parent
                                // Only the page on show takes a tile; the others sit out of sight.
                                enabled: Math.floor(slot.index / editArea.perPage) === editArea.page
                                onEntered: drag => {
                                    const from = drag.source.from
                                    if (from !== slot.index) editModel.move(from, slot.index, 1)
                                }
                            }
                            Tile {
                                id: face
                                tid: slot.tid
                                editing: true
                                readonly property int from: slot.index
                                // Moved by hand while held, and back into its place after.
                                x: 0; y: 0
                                Behavior on x { enabled: !grab.armed; NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
                                Behavior on y { enabled: !grab.armed; NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
                                scale: grab.armed ? 1.05 : grab.pressed ? 1.02 : 1
                                Behavior on scale { NumberAnimation { duration: theme.animation.fast } }
                                Drag.active: grab.armed
                                Drag.source: face
                                Drag.hotSpot.x: width / 2
                                Drag.hotSpot.y: height / 2
                                // Pressed and moved a little, the tile is picked up and follows
                                // the pointer; no holding still first. (Pages turn by pushing
                                // it against an edge, or by dragging in the gaps.)
                                MouseArea {
                                    id: grab
                                    property bool armed: false
                                    property point start          // where it was pressed, in editArea
                                    property point offset         // the pointer within the tile
                                    anchors.fill: parent
                                    preventStealing: true
                                    cursorShape: armed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                    function at(mouse) { return mapToItem(editArea, mouse.x, mouse.y) }
                                    property point last
                                    function follow(p) {
                                        last = p
                                        // The tile's place in editArea, then in its slot (which moves as tiles swap).
                                        const s = slot.mapToItem(editArea, 0, 0)
                                        face.x = p.x - offset.x - s.x
                                        face.y = p.y - offset.y - s.y
                                    }
                                    function lift() { armed = true; editArea.held = face; root.dragging = true }
                                    function drop() { armed = false; face.x = 0; face.y = 0; editArea.held = null; root.dragging = false }
                                    onPressed: mouse => { start = at(mouse); offset = Qt.point(mouse.x, mouse.y); pickUp.restart() }
                                    onPositionChanged: mouse => {
                                        const p = at(mouse)
                                        if (!armed && Math.hypot(p.x - start.x, p.y - start.y) < 5) return
                                        if (!armed) { pickUp.stop(); lift() }
                                        follow(p)
                                        editArea.nudge(face)
                                    }
                                    onReleased: {
                                        pickUp.stop()
                                        if (armed) { turn.stop(); face.Drag.drop(); drop(); root.saveTiles() }
                                    }
                                    onCanceled: { pickUp.stop(); turn.stop(); drop() }
                                    // Held still, it lifts too, to show it can be moved.
                                    Timer { id: pickUp; interval: 300; onTriggered: grab.lift() }
                                }
                                Badge { x: parent.width - width - 6; y: 6; code: "remove"; onClicked: root.removeTile(slot.index) }
                                states: State {
                                    when: grab.drag.active
                                    ParentChange { target: face; parent: dragLayer }
                                    AnchorChanges { target: face; anchors.left: undefined; anchors.top: undefined }
                                }
                            }
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: wheel => root.wheelPage(wheel, editArea.page, editArea.pages, p => editArea.page = p)
                }
            }
            // The arranged tiles' page dots, on the same line as the words below them.
            Item {
                id: midRow
                width: parent.width
                height: Math.max(editDots.height, addHint.height)
                StyledText {
                    id: addHint
                    visible: root.spares.length > 0
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Click to add tiles"
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.caption
                }
                PageDots { id: editDots; anchors.centerIn: parent; count: editArea.pages; current: editArea.page; onPicked: i => editArea.page = i }
            }
            Item {
                visible: root.spares.length > 0
                width: parent.width
                // Whatever room is left, so editing is as tall as the tiles page.
                height: root.spareRoom
                ListView {
                    id: sparePager
                    anchors.fill: parent
                    orientation: ListView.Horizontal
                    snapMode: ListView.SnapOneItem
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    highlightMoveDuration: theme.animation.slow
                    boundsBehavior: Flickable.StopAtBounds
                    spacing: root.gap
                    clip: true
                    model: Math.ceil(root.spares.length / root.sparePerPage)
                    delegate: Grid {
                        id: sparePage
                        required property int index
                        width: sparePager.width
                        columns: 3
                        spacing: root.gap
                        Repeater {
                            model: root.spares.slice(sparePage.index * root.sparePerPage, sparePage.index * root.sparePerPage + root.sparePerPage)
                            Tile {
                                id: spare
                                required property string modelData
                                tid: modelData
                                editing: true
                                opacity: 0.8
                                Badge { x: parent.width - width - 6; y: 6; code: "add"; onClicked: root.addTile(spare.tid) }
                                MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.PointingHandCursor; onClicked: root.addTile(spare.tid) }
                            }
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: wheel => root.wheelPage(wheel, sparePager.currentIndex, sparePager.count, p => sparePager.currentIndex = p)
                }
            }
            // Always takes its place, so the height does not change with the pages.
            PageDots { id: spareDots; opacity: sparePager.count > 1 ? 1 : 0; count: sparePager.count; current: sparePager.currentIndex; onPicked: i => sparePager.currentIndex = i }
        }

        // Page dots, and the pencil.
        Item {
            visible: !root.editing
            width: parent.width
            height: 30
            Row {
                visible: !root.editing && pager.count > 1
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: pager.count
                    Rectangle {
                        id: dot
                        required property int index
                        readonly property bool current: pager.currentIndex === index
                        anchors.verticalCenter: parent.verticalCenter
                        width: current ? 18 : 6; height: 6; radius: 3
                        color: current ? theme.colors.primaryText : theme.colors.secondaryText
                        Behavior on width { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
                        MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: pager.currentIndex = dot.index }
                    }
                }
            }
            IconButton {
                visible: !root.editing
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 30; implicitHeight: 30
                iconSize: 15
                color: hovered ? root.cardHover : root.card
                code: "edit"
                onClicked: root.startEditing()
            }
        }

        // The week ahead.
        Rectangle {
            id: forecast
            visible: !root.editing && !root.appsShown
            opacity: visible ? 1 : 0
            Behavior on opacity { enabled: forecast.visible && !Motion.reduced; NumberAnimation { duration: theme.animation.normal } }
            readonly property bool ready: root.weather !== null && root.prefs.values.weather && root.weather.ready
            width: parent.width
            // Always the full size, loaded or not, so nothing jumps when it comes.
            height: weekColumn.implicitHeight + theme.spacing.md * 2
            radius: 24
            color: root.card
            Column {
                id: weekColumn
                opacity: forecast.ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
                x: theme.spacing.lg; y: theme.spacing.md
                width: parent.width - x * 2
                spacing: theme.spacing.sm
                Item {
                    width: parent.width
                    height: 40
                    Glyph { id: nowIcon; anchors.verticalCenter: parent.verticalCenter; code: root.weather && root.weather.kind ? root.weather.kind.icon : "cloud"; size: 28; color: theme.colors.primaryText }
                    Column {
                        anchors.left: nowIcon.right; anchors.leftMargin: theme.spacing.md
                        anchors.verticalCenter: parent.verticalCenter
                        StyledText { text: root.weather ? root.weather.degrees + root.weather.unit : ""; color: theme.colors.primaryText; font.pixelSize: 20; font.weight: Font.Bold }
                        StyledText { text: root.weather && root.weather.kind ? root.weather.kind.text : ""; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        Glyph { anchors.verticalCenter: parent.verticalCenter; code: "location_on"; size: 12; color: theme.colors.secondaryText }
                        StyledText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, 160)
                            elide: Text.ElideRight
                            text: root.weather ? root.weather.place : ""
                            color: theme.colors.secondaryText
                            font.pixelSize: theme.typography.caption
                        }
                    }
                }
                // One day's column, unseen, to know the height before the days come.
                Column {
                    id: sampleDay
                    visible: false
                    spacing: 4
                    StyledText { text: "Today"; font.pixelSize: theme.typography.label; font.weight: Font.DemiBold }
                    Glyph { code: "cloud"; size: 18 }
                    StyledText { text: "00°"; font.pixelSize: theme.typography.status; font.weight: Font.Bold }
                    StyledText { text: "00°"; font.pixelSize: theme.typography.label }
                }
                Row {
                    id: week
                    width: parent.width
                    height: sampleDay.implicitHeight
                    readonly property var days: root.weather ? root.weather.days : []
                    Repeater {
                        model: week.days
                        Column {
                            id: day
                            required property var modelData
                            width: week.width / Math.max(1, week.days.length)
                            spacing: 4
                            StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: day.modelData.name; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label; font.weight: Font.DemiBold }
                            Glyph { anchors.horizontalCenter: parent.horizontalCenter; code: day.modelData.kind.icon; size: 18; color: theme.colors.primaryText }
                            StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: day.modelData.high + "°"; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.Bold }
                            StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: day.modelData.low + "°"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                        }
                    }
                }
            }
            // No weather yet: say where to turn it on.
            Row {
                visible: !forecast.ready
                anchors.centerIn: parent
                spacing: theme.spacing.sm
                Glyph { anchors.verticalCenter: parent.verticalCenter; code: "partly_cloudy_day"; size: 18; color: theme.colors.secondaryText }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: !root.prefs.values.weather ? "Turn on the weather in Settings to see the week ahead"
                        : root.weather && root.weather.problem !== "" ? root.weather.problem : "Loading the week's weather…"
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.caption
                }
            }
            MouseArea {
                anchors.fill: parent
                enabled: !forecast.ready && !root.prefs.values.weather
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.pageRequested("settings")
            }
        }

        TrayCard {
            id: tray
            readonly property bool here: root.appsShown && !root.editing
            visible: here
            listed: true
            named: root.prefs.values.activeAppNames
            least: forecast.height
            width: parent.width
            height: implicitHeight
            radius: 24
            color: root.card
            opacity: here ? 1 : 0
            Behavior on opacity { enabled: tray.here && !Motion.reduced; NumberAnimation { duration: theme.animation.normal } }
            onBack: root.appsShown = false
            onUsed: root.dismissed()
            // The last one quit.
            onItemsChanged: if (items.length === 0) root.appsShown = false
        }

        // How many apps are active, as the phone says it, then the buttons.
        Item {
            id: trayRow
            visible: !root.editing
            width: parent.width
            height: 40
            Rectangle {
                id: activePill
                readonly property int count: tray.items.length
                width: parent.width - buttons.width - theme.spacing.sm
                height: 40; radius: 20
                color: activeMouse.containsMouse ? root.cardHover : root.card
                Behavior on color { ColorAnimation { duration: theme.animation.fast } }
                // An i in a ring, only its outline.
                Rectangle {
                    id: activeInfo
                    x: 14; anchors.verticalCenter: parent.verticalCenter
                    width: 18; height: 18; radius: 9
                    color: "transparent"
                    border.width: 1.6; border.color: theme.colors.primaryText
                    Rectangle { x: 8; y: 4.5; width: 2; height: 2; radius: 1; color: theme.colors.primaryText }
                    Rectangle { x: 8; y: 8; width: 2; height: 5.5; radius: 1; color: theme.colors.primaryText }
                }
                StyledText {
                    anchors.left: activeInfo.right; anchors.leftMargin: 11
                    anchors.verticalCenter: parent.verticalCenter
                    text: activePill.count === 0 ? "No active apps" : activePill.count === 1 ? "1 app is active" : activePill.count + " apps are active"
                    color: theme.colors.primaryText
                    font.pixelSize: theme.typography.body
                }
                Glyph {
                    visible: activePill.count > 0
                    anchors.right: parent.right; anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    code: "chevron_right"; size: 16; color: theme.colors.primaryText
                    rotation: root.appsShown ? -90 : 0
                    Behavior on rotation { enabled: !Motion.reduced; NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
                }
                MouseArea { id: activeMouse; anchors.fill: parent; enabled: activePill.count > 0; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.appsShown = !root.appsShown }
            }
            Row {
                id: buttons
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                spacing: theme.spacing.sm
                Repeater {
                    // Timer, wallpaper and screenshot are tiles now.
                    model: [["settings", "settings"], ["power_settings_new", "power"]]
                    IconButton {
                        required property var modelData
                        implicitWidth: 40; implicitHeight: 40
                        iconSize: 16
                        // The power button stands out, as on the phone.
                        active: modelData[1] === "power"
                        color: active ? theme.colors.accent : hovered ? root.cardHover : root.card
                        code: modelData[0]
                        // With Modern settings on, settings open right here, as tiles.
                        // Pixel settings: right here, as tiles. Otherwise Modern or the window, as chosen.
                        onClicked: modelData[1] === "settings" && root.prefs.values.pixelSettings ? root.detail = "settings" : root.pageRequested(modelData[1])
                    }
                }
            }
        }
    }

    // A dragged tile rides here, above the rest.
    Item { id: dragLayer; anchors.fill: parent; z: 20 }

    // Wi-Fi, Bluetooth or battery, in place of the tiles. Only built while open.
    Loader {
        id: details
        width: main.width
        active: root.detail !== "" || root.reveal > 0
        enabled: root.detail !== ""
        opacity: Math.max(0, root.reveal * 2 - 1)
        x: 32 * (1 - root.reveal)
        sourceComponent: root.loaded === "wifi" ? wifiList : root.loaded === "bluetooth" ? bluetoothList
            : root.loaded === "sound" ? soundList : root.loaded === "settings" ? settingsPanel : root.loaded === "timer" ? timerPanel : root.loaded === "calculator" ? calculatorPanel : root.loaded === "usage" ? usagePanel : root.loaded === "tasks" ? tasksPanel : root.loaded === "equalizer" ? equalizerPanel : root.loaded === "wallpaper" ? wallpaperPanel : root.loaded === "mic" ? micList : root.loaded === "battery" ? batteryInfo : null
    }
    readonly property int listHeight: main.implicitHeight - 32 - theme.spacing.md
    // The tiles page's own height (volume, tiles, dots, weather, tray), kept while editing.
    readonly property real restHeight: volume.height + pager.height + 30 + forecast.height + trayRow.height + root.gap * 4
    // Editing: the room left for tiles to add, after the header, the tiles being
    // arranged and the buttons; and how many fit on one page of them.
    readonly property real spareRoom: Math.max(root.tileHeight, restHeight
        - (editHeader.height + editArea.height + midRow.height + spareDots.height + root.gap * 4))
    readonly property int sparePerPage: 3 * Math.max(1, Math.floor((spareRoom + root.gap) / (root.tileHeight + root.gap)))
    Component { id: wifiList; WifiView { listHeight: root.listHeight; onBack: root.detail = ""; onDismissed: root.dismissed() } }
    Component { id: bluetoothList; BluetoothView { listHeight: root.listHeight; onBack: root.detail = ""; onDismissed: root.dismissed() } }
    Component { id: batteryInfo; BatteryView { onBack: root.detail = "" } }
    // Timer and wallpaper open here too, under a header with the way back.
    Component {
        id: timerPanel
        Column {
            readonly property bool typing: timerView.typing   // holds the keyboard while a time is typed
            spacing: theme.spacing.md
            PageHeader { width: parent.width; title: "Timer"; switchable: false; onBack: root.detail = "" }
            TimerView { id: timerView; width: parent.width; keeper: root.keeper; onDismissed: root.dismissed() }
        }
    }
    Component {
        id: calculatorPanel
        Column {
            readonly property bool typing: true   // holds the keyboard, so the keys type into it
            spacing: theme.spacing.md
            PageHeader { width: parent.width; title: "Calculator"; switchable: false; onBack: root.detail = "" }
            CalculatorView { id: calc; width: parent.width; fill: root.listHeight; onDismissed: root.dismissed() }
            Component.onCompleted: calc.forceActiveFocus()
        }
    }
    Component { id: usagePanel; UsageView { stats: root.stats; prefs: root.prefs; backable: true; fill: main.implicitHeight; onBack: root.detail = ""; onPageRequested: page => root.detail = page; onDismissed: root.dismissed() } }
    Component { id: tasksPanel; TasksView { prefs: root.prefs; backable: true; fill: main.implicitHeight; onBack: root.detail = ""; onPageRequested: page => root.detail = page; onDismissed: root.dismissed() } }
    Component { id: equalizerPanel; EqualizerView { prefs: root.prefs; equalizer: root.equalizer; backable: true; fill: main.implicitHeight; onBack: root.detail = ""; onDismissed: root.dismissed() } }
    Component {
        id: wallpaperPanel
        WallpaperView { prefs: root.prefs; backable: true; onBack: root.detail = ""; onDismissed: root.dismissed() }
    }
    Component { id: micList; MicView { onBack: root.detail = "" } }
    // Settings, the Modern way but in tiles like these: a tile for each
    // section, and a section opens in place, the same page as in the
    // Settings window. Back goes to the tiles, then to quick settings.
    Component {
        id: settingsPanel
        Item {
            id: sp
            objectName: "pixelSettings"
            property int section: -1
            implicitHeight: main.implicitHeight
            function open(i) { section = i; body.page = i; body.toTop() }
            function spot() { return { section: section, y: body.scrolled } }
            Component.onCompleted: goBack()
            function goBack() {
                const back = root.returning
                root.returning = null
                const wanted = body.takeWanted()
                if (wanted >= 0) open(wanted)
                else if (back && back.section >= 0) { open(back.section); body.scrollTo(back.y) }
            }
            PageHeader {
                id: spHead
                width: parent.width
                title: sp.section < 0 ? "Settings" : body.pages[sp.section].title
                switchable: false
                onBack: { if (sp.section >= 0) sp.section = -1; else root.detail = "" }
            }
            // The sections in pages side by side, like the tiles of quick settings:
            // swipe, turn the wheel or click a dot. As many rows as fit.
            readonly property int count: body.pages.length
            readonly property int perPage: 3 * Math.max(1, Math.floor((height - spTiles.y - spDots.height) / (root.tileHeight + root.gap)))
            ListView {
                id: spTiles
                visible: sp.section < 0
                y: spHead.height + theme.spacing.md
                width: parent.width
                height: sp.perPage / 3 * (root.tileHeight + root.gap) - root.gap
                orientation: ListView.Horizontal
                snapMode: ListView.SnapOneItem
                highlightRangeMode: ListView.StrictlyEnforceRange
                highlightMoveDuration: theme.animation.slow
                boundsBehavior: Flickable.StopAtBounds
                flickDeceleration: 650
                maximumFlickVelocity: 12000
                clip: true
                model: Math.ceil(sp.count / sp.perPage)
                delegate: Grid {
                    id: sectionPage
                    required property int index
                    width: spTiles.width
                    height: spTiles.height
                    columns: 3
                    spacing: root.gap
                    Repeater {
                        model: body.pages.slice(sectionPage.index * sp.perPage, sectionPage.index * sp.perPage + sp.perPage)
                        Rectangle {
                            id: st
                            required property var modelData
                            required property int index
                            readonly property string sub: body.tileStatus(modelData.title)
                            width: root.tileWidth
                            height: root.tileHeight
                            radius: 24
                            color: stMouse.containsMouse ? root.cardHover : root.card
                            Behavior on color { ColorAnimation { duration: theme.animation.normal } }
                            Glyph { id: stIcon; x: 16; anchors.verticalCenter: parent.verticalCenter; code: st.modelData.icon; size: 18; color: theme.colors.primaryText }
                            Column {
                                anchors.left: stIcon.right; anchors.leftMargin: 10
                                anchors.right: parent.right; anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                StyledText { width: parent.width; elide: Text.ElideRight; text: st.modelData.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
                                StyledText { width: parent.width; visible: text !== ""; elide: Text.ElideRight; text: st.sub; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                            }
                            MouseArea { id: stMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sp.open(sectionPage.index * sp.perPage + st.index) }
                        }
                    }
                }
            }
            MouseArea {
                visible: spTiles.visible
                anchors.fill: spTiles
                acceptedButtons: Qt.NoButton
                onWheel: wheel => root.wheelPage(wheel, spTiles.currentIndex, spTiles.count, p => spTiles.currentIndex = p)
            }
            Item {
                id: spDots
                visible: spTiles.visible
                y: spTiles.y + spTiles.height + root.gap
                width: parent.width
                height: 30
                PageDots { anchors.centerIn: parent; count: spTiles.count; current: spTiles.currentIndex; onPicked: i => spTiles.currentIndex = i }
            }
            SettingsBody {
                id: body
                visible: sp.section >= 0
                embedded: true
                y: spHead.height + theme.spacing.md
                width: parent.width
                height: parent.height - y
                prefs: root.prefs
                notifications: root.notifications
                weather: root.weather
                onDismissed: root.dismissed()
            }
        }
    }
    Component { id: soundList; SoundView { audio: root.audio; backable: true; onBack: root.detail = ""; onPageRequested: page => root.detail = page } }

    // Notifications, on a panel of their own. Clicking one opens it.
    Rectangle {
        visible: root.notificationsShown
        x: root.column + theme.spacing.lg
        width: root.width - x
        height: root.height
        radius: theme.radius.xl
        color: Qt.rgba(root.card.r, root.card.g, root.card.b, root.card.a * 0.55)
        NotificationList {
            anchors.fill: parent
            anchors.margins: theme.spacing.md
            fill: true
            cardColor: root.card
            hoverColor: root.cardHover
            service: root.notifications
            onReplyRequested: n => root.replyRequested(n)
            onOpened: root.dismissed()
        }
    }
}
