pragma ComponentBehavior: Bound;

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications as Desktop
import "../../services"
import "../polkit"
import "../screenshot"
import "../../ui"
import "../../ui/components"
import "../frame"

Scope {
    id: root
    // "idle", one of `pages`, or one of `solos`. The OSD only shows over "idle".
    property string view: "idle"
    // The app launcher while it is open, typed so its members can be checked.
    readonly property LauncherView launcherItem: launcherPage.item as LauncherView
    property string osd: ""
    // Opened by a shortcut: take the keyboard so that Escape closes it.
    property bool keyboard: false
    // Cards that open by hovering and close again soon after leaving.
    readonly property bool hovering: view === "home" || view === "media" || view === "app" || (view === "jobs" && hoverJobs)
    // True while the jobs list is open because the pointer rests on the live activity pill.
    property bool hoverJobs: false
    // The pill, in the bar or on the island.
    readonly property bool overJob: barred ? bar.overJob : idleView.overJob
    // The pointer is on what opened the card.
    readonly property bool onSource: (view === "media" && bar.overMedia) || (view === "home" && (bar.overClock || (root.prefs.values.musicHover === "home" && bar.overMedia))) || (view === "app" && bar.overApp) || (view === "jobs" && overJob)
    onPlayerChanged: if (!player && view === "media") show("idle")
    readonly property var pages: ["launcher", "home", "controls", "calendar", "power"]
    property date now: new Date()
    readonly property bool barred: prefs.style === "bar"
    readonly property bool notched: prefs.style !== "island"   // the bar's panels hang like a notch
    readonly property int topGap: notched ? 0 : theme.notch.gap
    readonly property bool blurred: prefs.values.blurBackground && prefs.values.backgroundTransparency > 0
    // With the full bar, nothing hangs below it until something opens.
    readonly property bool tucked: (barred || away || autoHidden) && mode === "idle"
    // Autohide: the notch and island slip away when idle and return when the
    // pointer touches the top edge. The full bar always stays.
    property bool peeking: false
    // Edit mode: what is on the bar, notch or island can be dragged around.
    // On and off with the switch on the hover card.
    readonly property bool editing: prefs.editing
    property real handled: 0                // when something was last pressed or put down in it
    readonly property bool autoHidden: prefs.values.autohide && !editing && !barred && !away && mode === "idle" && !peeking
    Timer { id: unpeekTimer; interval: 700; onTriggered: if (!edgeHover.hovered && !islandHover.hovered) root.peeking = false }
    // Notes are typed in all the time; pinned, the keyboard is shared.
    readonly property bool jotting: view === "notes" && !staysOpen
    readonly property bool typing: (solos.includes(view) && !!soloPage.item && !!soloPage.item.typing)
        || (view === "controls" && !!controlsPage.item && controlsPage.item.typing)
        || (view === "equalizer" && !!equalizerPage.item && (equalizerPage.item as EqualizerView).typing)
        || (view === "launcher" && !!root.launcherItem && root.launcherItem.typing)
        || (view === "music" && !!musicPage.item && (musicPage.item as MusicView).typing)
    // A pairing question is waiting: do not close by itself.
    // The launcher's context menu may reach past the island, so it needs its own
    // input area, no clipping, and the panel held open while it is up.
    // Peek at desktop on the dock closes whatever is open up here too.
    Connections {
        target: MenuBus
        function onPanelAsked(page) { Qt.callLater(root.show, page) }
        function onDismissAll() { if (root.view !== "idle") root.show("idle") }
        function onDockPressed() { if (root.view !== "idle" && !root.staysOpen) root.show("idle") }
    }
    readonly property bool launcherMenuOpen: view === "launcher" && !!root.launcherItem && root.launcherItem.contextMenuOpen
    readonly property rect launcherMenuRect: !launcherMenuOpen ? Qt.rect(0, 0, 0, 0)
        : root.launcherItem.bgMenuOpen ? root.launcherItem.bgMenuWindowRect : root.launcherItem.appMenuWindowRect
    readonly property bool holding: launcherMenuOpen || (solos.includes(view) && !!soloPage.item && !!soloPage.item.holding)
        || (view === "controls" && !!controlsPage.item && controlsPage.item.holding)
        || (view === "music" && !!musicPage.item && (musicPage.item as MusicView).gripping)
        || (view === "console" && consoleMenu.busy)
    readonly property string mode: view !== "idle" ? view
        : osd !== "" ? "osd" : notifications.toast && !aside ? "toast" : "idle"
    // The notification came while a panel was open: it has a card of its own
    // beside it, and stays there should the panel close (AsideToast.qml).
    property bool aside: false
    // Small panels showing one thing only, opened from the bar or a shortcut.
    readonly property var solos: ["wifi", "bluetooth", "battery", "sound"]
    readonly property bool solo: solos.includes(mode)
    // Follow whatever is playing, and stay on it after pausing so that the
    // next click resumes the same player.
    readonly property var playingPlayer: Mpris.players.values.find(p => p.isPlaying) ?? null
    property var lastPlayer: null
    onPlayingPlayerChanged: if (playingPlayer) lastPlayer = playingPlayer
    readonly property var player: playingPlayer
        ?? (Mpris.players.values.includes(lastPlayer) ? lastPlayer : Mpris.players.values[0] ?? null)

    property bool settingsOpen: false
    readonly property var preferences: prefs
    readonly property var notificationService: notifications
    // Settings is a window of its own. Asking again while it is in front closes
    // it; asking while it is buried brings a fresh one to the front.
    function openSettings() {
        const front = !!settingsLoader.item && (settingsLoader.item as SettingsWindow).focused
        settingsOpen = false
        if (!front) Qt.callLater(() => settingsOpen = true)
    }
    // Build the settings page while idle so opening it does not build the UI too.
    Timer {
        id: settingsPrewarm
        interval: 5000
        repeat: true
        running: true
        onTriggered: {
            if (root.mode === "idle") {
                prefsPage.prewarm = true
                stop()
            }
        }
    }
    Timer {
        id: giveBack
        interval: 150   // after the shell lets go; a program just started takes the focus later
        onTriggered: Quickshell.execDetached(["sh", "-c",
            'k() { qdbus6 org.kde.KWin /Scripting "org.kde.kwin.Scripting.$@" >/dev/null; }; k unloadScript eidos-restore-focus; k loadScript "$1" eidos-restore-focus && k start',
            "sh", Quickshell.shellPath("scripts/restore-focus.js")])
    }
    Timer { id: launcherHold; interval: theme.animation.morph + 60; onTriggered: root.launcherPlaced = false }
    readonly property PixelControlsView pixelPage: controlsPage.item as PixelControlsView
    // PC usage and Running apps can live in quick settings instead of a panel of
    // their own. Gives the page to open, or "" when it was dealt with here.
    // again: asking for the one that is open closes it.
    // Asked for by the hover card: it opens as a panel of its own and where the
    // card is, whatever the settings say about that page.
    property string inPlace: ""
    function redirected(page, again) {
        if (page === inPlace) return page
        const place = ({ usage: prefs.values.usageIn, tasks: prefs.values.tasksIn, equalizer: prefs.values.equalizerIn })[page]
        if (place !== "quick" || !pixelControls) return page
        if (view === "controls" && !hopping && pixelPage) {
            if (again && pixelPage.detail === page) return "idle"
            pixelPage.detail = page
            return ""
        }
        pendingDetail = page
        return "controls"
    }
    // Going from quick settings or the app menu straight to another panel:
    // the open one fades out where it is first, and the new one then grows
    // out of the pill, instead of the two showing through each other while
    // the frame slides across.
    function show(next) {
        // Asked for something else: forget the page quick settings was to open on.
        // Not in showNow: a swap closes the old panel through there first.
        if (next !== "controls") pendingDetail = ""
        next = redirected(next, false)
        if (next === "") return
        // The console's text goes first, then the notch closes behind it.
        if (view === "console" && next === "idle") {
            pendingSwap = ""; swapWait.stop()
            if (!consoleLeave.running) { terminal.hide(false); consoleLeave.restart() }
            return
        }
        consoleLeave.stop()
        // A switch waiting for the open panel to finish: a close cancels it,
        // any other ask replaces what it will open.
        if (pendingSwap !== "") {
            if (next === "idle") { pendingSwap = ""; swapWait.stop() }
            else if (next !== view) { pendingSwap = next; return }
            else { pendingSwap = ""; swapWait.stop(); return }
        }
        // Every way into settings (the quick settings gear, the home card, the
        // launcher's Edit…) opens the Modern panel when Modern settings is on.
        if (next === "settings" && prefs.values.modernSettings) next = "prefspanel"
        // Pixel settings: quick settings opens on its settings tiles.
        else if (next === "settings" && prefs.values.pixelSettings && pixelControls) {
            if (view === "controls" && controlsPage.item) { controlsPage.item.detail = "settings"; return }
            pendingDetail = "settings"
            next = "controls"
        }
        if (!hopping && view !== "idle" && next !== "idle" && next !== "settings" && next !== view
                && (["launcher", "controls"].includes(view) || ["launcher", "controls"].includes(next))) {
            requestSwap(next, anchorX)
            return
        }
        // Just closed, and the other one asked for while its contents are still
        // fading: wait for them to go too, so the two never show together.

        if (hopping && next !== "idle") { hopTo = next; return }   // a second ask while fading: open that one
        if (hopping) { hopping = false; hopTimer.stop() }
        showNow(next)
    }
    function showNow(next) {
        consoleBounce.complete()   // so closing still morphs
        if (next === "settings") {
            openSettings()
            next = "idle"
        }
        leaveTimer.stop()
        // One panel opened from another keeps knowing that the mouse was there.
        if (next === "idle") { if (!hopping) visited = false }
        else visited = visited || pointerIn
        slipped = next !== "idle" && visited && !pointerIn
        keyboard = false
        hoverJobs = false
        // The panel may have held the keyboard: give it back to the window behind.
        if (next === "idle" && view !== "idle") { if (!prefs.picking) giveBack.restart(); closedFrom = view }
        if (next !== "idle") { giveBack.stop(); openedAt = Date.now() }
        if (view === "launcher" && next !== "launcher") { launcherPlaced = true; launcherHold.restart() }
        // Some panels have a place of their own on the bar, however they are opened.
        const from = ({ controls: prefs.values.quickFrom, usage: prefs.values.usageFrom, tasks: prefs.values.tasksFrom, equalizer: prefs.values.equalizerFrom, music: prefs.values.musicFrom, notes: prefs.values.notesFrom })[next]
        if (from && next !== inPlace && barred && !away && from !== "mouse") anchorX = from === "left" ? 0 : from === "right" ? roomX : -1
        if (next !== "idle") inPlace = ""
        view = next
        osd = ""
        // Opening a page means the popup has been noticed.
        if (next !== "idle" && !aside) notifications.hideToast()
        if (next === "launcher") Qt.callLater(() => root.launcherItem?.reset())
        if (next === "clipboard") Qt.callLater(() => (clipboardPage.item as ClipboardView)?.reset())
        if (next === "emoji") Qt.callLater(() => (emojiPage.item as EmojiView)?.reset())
        if (next === "wallpaper") Qt.callLater(() => (wallpaperPage.item as WallpaperView)?.reset())
        if (next === "timer") Qt.callLater(() => (timerPage.item as TimerView)?.reset())
        if (next === "calculator") Qt.callLater(() => (calculatorPage.item as CalculatorView)?.reset())
        if (next === "power") Qt.callLater(() => (powerPage.item as PowerView)?.reset())
        if (next === "prefspanel") Qt.callLater(() => (prefsPage.item as SettingsNotchView)?.reset())
        if (next === "controls") Qt.callLater(() => { controlsPage.item?.refresh(); root.openPendingDetail() })
        if (next === "calendar" && calendarPage.item) (calendarPage.item as CalendarView).reset()
        if (next === "app") { activeApp.hold(); activeApp.refresh() }
    }
    // For pages built on demand: inside them a bare `prefs` means their own.
    readonly property var clipboardService: clipboard
    readonly property var prefsService: prefs
    readonly property var updatesService: updates
    readonly property var activeAppService: activeApp
    readonly property var workspacesService: workspaces
    readonly property var statsService: systemStats
    readonly property var audioService: audio
    readonly property var keepAwakeProcess: keepAwake
    readonly property var microphoneService: microphone
    readonly property var brightnessService: brightness
    // Where on the full bar the open panel hangs; -1 is the middle. It is kept
    // while closing, so the panel leaves from where it was.
    property real anchorX: -1
    // The launcher can be pinned to the middle. That placement is held while its
    // frame closes, so it shrinks back where it opened instead of jumping to the
    // pointer that closed it.
    property bool launcherPlaced: false
    // A click on the bar opens under the pointer, and a second click closes.
    // The Size slider in Look: the pill and the bar are laid out at their chosen
    // size (their zoom), so text and icons grow with them and stay sharp.
    // While its height is dragged windows stay as they are: they make room at the end.
    property real scaleDragged: 0
    readonly property real savedScale: Math.max(0.8, Math.min(1.6, Number(prefs.values.topScale) || 1))
    readonly property real topScale: scaleDragged || savedScale
    onSavedScaleChanged: scaleDragged = 0
    readonly property int savedHeight: Math.round(theme.notch.idleHeight * savedScale)
    readonly property int idleHeight: Math.round(theme.notch.idleHeight * topScale)
    readonly property int idleWidth: Math.round(theme.notch.idleWidth * topScale)
    readonly property real idleContentWidth: idleView.implicitWidth
    function fromBar(page, x) {
        page = redirected(page, true)
        if (page === "") return
        if (page === "idle") { show(page); return }
        panelScreen = null
        const at = x
        // Waiting to switch: the latest click is the one that counts, and a
        // click on the panel that is open keeps it.
        if (pendingSwap !== "") {
            if (page === view) { pendingSwap = ""; swapWait.stop() }
            else { pendingSwap = page; pendingAt = at }
            return
        }
        // (Hovering has often opened the app's card already: leave that one open.)
        if (view === page && !hopping) { if (page !== "app") show("idle"); return }
        // From quick settings or the app menu to another panel, or from any
        // panel to one somewhere else on the bar: a switch.
        if (view !== "idle" && view !== page
                && (["launcher", "controls"].includes(view) || ["launcher", "controls"].includes(page)
                    || (anchorX >= 0 && Math.abs(at - anchorX) > 40))) {
            requestSwap(page, at)
            return
        }
        // Back to the panel that is fading out: it simply stays.
        if (view === page && hopping) { hopping = false; hopTimer.stop(); return }
        // Another panel is open somewhere else on the bar: it fades out where it
        // is, rather than jumping across while still showing, and the new one
        // grows out of the bar at the new spot.
        if (hopping || (view !== "idle" && anchorX >= 0 && Math.abs(at - anchorX) > 40)) {
            swapTo(page, at)
            return
        }
        anchorX = at
        show(page)
    }
    property bool hopping: false
    // Straight from one panel to another: the old one goes at once, the frame
    // jumps to the pill at the new spot unseen, and the new one grows out of
    // the bar. Nothing waits on a timer, so clicks however fast never catch a
    // half-finished switch; the last one always wins.
    // The rule: a panel always finishes opening before another replaces it.
    // A switch asked for sooner waits until then.
    property real openedAt: 0
    readonly property int openTime: theme.animation.morph + 40
    property string pendingSwap: ""
    property real pendingAt: 0
    function requestSwap(next, at) {
        const left = openTime - (Date.now() - openedAt)
        if (left > 15) {
            pendingSwap = next
            pendingAt = at
            swapWait.interval = left
            swapWait.restart()
            return
        }
        swapTo(next, at)
    }
    Timer {
        id: swapWait
        onTriggered: {
            const next = root.pendingSwap
            root.pendingSwap = ""
            if (next !== "" && next !== root.view && root.view !== "idle") root.swapTo(next, root.pendingAt)
        }
    }
    function swapTo(next, at) {
        hopping = false
        hopTimer.stop()
        snap = true
        showNow("idle")
        anchorX = at
        snap = false
        showNow(next)
    }
    property string closedFrom: ""

    // --- the console: the notch is its frame, the text comes from a process of
    // its own that draws over it (services/Terminal.qml) ---
    readonly property bool consolePinned: view === "console" && prefs.values.consoleKeepOpen
    readonly property bool staysOpen: consolePinned || (view === "music" && prefs.values.musicKeepOpen) || (view === "notes" && prefs.values.notesKeepOpen)
    readonly property int consoleStrip: 34
    readonly property int consoleEdge: 16
    property bool consoleDragging: false
    property bool consoleBig: false
    // Letting go of an edge: the left, right and bottom edges all swing out by
    // this much and settle back. The text stays where it is.
    property real consoleKick: 0
    SequentialAnimation {
        id: consoleBounce
        NumberAnimation { target: root; property: "consoleKick"; to: 16; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "consoleKick"; to: 0; duration: 380; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
    }
    // Two settings written together do not both read back at once: the height
    // follows a moment later. The dragged size counts until they are in, or the
    // frame would jump back to its old height first.
    Timer { id: dragSaved; interval: 200; onTriggered: root.consoleDragging = false }
    property real dragW: 0
    property real dragH: 0
    property real dragFromW: 0
    property real dragFromH: 0
    readonly property real consoleMaxW: (shownScreen ? shownScreen.width : 1920) - 80
    readonly property real consoleMaxH: (shownScreen ? shownScreen.height : 1080) - idleHeight - 60
    function consoleFit(size, least, most) { return Math.round(Math.max(Math.min(least, most), Math.min(most, size))) }
    readonly property int consoleW: consoleBig ? consoleMaxW : consoleFit(consoleDragging ? dragW : prefs.values.consoleWidth > 0 ? (consoleMaxW + 80) * prefs.values.consoleWidth / 100 : prefs.consoleWide, 480, consoleMaxW)
    readonly property int consoleH: consoleBig ? consoleMaxH : consoleFit(consoleDragging ? dragH : prefs.values.consoleHeight > 0 ? (consoleMaxH + idleHeight + 60) * prefs.values.consoleHeight / 100 : prefs.consoleTall, 220, consoleMaxH)
    // On the bar it can hang from either end or the pointer (Settings > Console).
    // Against a screen edge, that side stays put and only the other one moves.
    readonly property real roomX: shownScreen ? shownScreen.width : 1920
    readonly property int consoleWall: consoleDragging ? dragWall : !barred || anchorX < 0 ? 0
        : anchorX - consoleW / 2 <= 0 ? -1 : anchorX + consoleW / 2 >= roomX ? 1 : 0
    property int dragWall: 0
    // Where the text goes: the settled frame, not the one still growing.
    function consolePlace() {
        const x = !barred || anchorX < 0 ? (roomX - consoleW) / 2 : Math.max(0, Math.min(roomX - consoleW, anchorX - consoleW / 2))
        return { screen: shownScreen ? shownScreen.name : "", x: Math.round(x) + consoleEdge,
            y: topInset + (barred && !away ? idleHeight : topGap) + consoleStrip,
            w: consoleW - consoleEdge * 2, h: consoleH - consoleStrip - consoleEdge }
    }
    function sendPlace(kind) { terminal.send(Object.assign({ type: kind }, consolePlace())) }
    // x: where the bar was clicked; -1 from the keyboard, which has no spot of its own.
    function toggleConsole(x = -1) {
        if (!prefs.values.consoleEnabled) return
        if (!barred) { toggle("console"); return }
        const from = prefs.values.consoleFrom
        fromBar("console", from === "left" ? 0 : from === "right" ? (screen ? screen.width : 1920) : from === "mouse" ? x : -1)
    }
    property bool wasConsole: false
    function followConsole() {
        if (view === "console") terminal.open(consolePlace())
        else if (wasConsole) { terminal.hide(true); consoleBig = false; consoleDragging = false }
        wasConsole = view === "console"
    }
    Timer { id: consoleLeave; interval: 110; onTriggered: if (root.view === "console") root.showNow("idle") }
    Terminal {
        id: terminal
        prefs: root.prefsService
        light: theme.colors.light
        background: theme.colors.notch
        showing: root.view === "console"
        onBlurred: if (root.view === "console" && !consoleMenu.open && !root.consolePinned && !root.shooting) root.show("idle")
        onGone: if (root.view === "console") root.show("idle")
    }
    readonly property var terminalService: terminal
    ConsoleMenu {
        id: consoleMenu
        screen: root.shownScreen
        terminal: root.terminalService
        prefs: root.prefsService
        onSettingsAsked: { root.prefsService.wantedPage = "Console"; root.show("settings") }
    }

    // --- the music player: sized by its edges like the console. Its width and
    // the height of its playlist are kept, so folding a part away shrinks it. ---
    Player {
        id: musicPlayer
        equalizer: root.equalizerService
        looking: root.view === "music"
        onGone: if (root.view === "music") root.show("idle")
        onRaised: if (root.view !== "music") { root.anchorX = -1; root.show("music") }
    }
    readonly property var playerService: musicPlayer
    // A click on the cover: bring up what plays, wherever it plays from.
    property real sourceX: -1
    function openSource(x = -1) {
        sourceX = x
        const own = !!player && player.dbusName.endsWith(".eidos_player")
        if (hovering && !own) show("idle")
        playerSource.open(player)
        if (!own) coverSpot.rest()
    }
    PlayerSource { id: playerSource; onOwn: root.toggleMusic(root.sourceX) }
    // x: where the bar was pressed. Opens and closes it, at its place on the bar.
    function toggleMusic(x = -1) {
        if (!barred) { toggle("music"); return }
        const from = prefs.values.musicFrom
        fromBar("music", from === "left" ? 0 : from === "right" ? roomX : from === "mouse" ? x : -1)
    }
    // A click on the bar, notch or island with Ctrl, Shift or Alt held (KeyClicks).
    // x is -1 from the notch and island, which have one place.
    function keyClick(page, x) {
        if (page === "screenshot") { show("idle"); takeScreenshot() }
        else if (page === "terminal") toggleConsole(x)
        else if (page === "music") toggleMusic(x)
        else if (page === "settings") toggle("settings")
        else if (barred) fromBar(page, x)
        else toggle(page)
    }
    // A click on the bar's time and date. The first one leaves the card that
    // resting on the clock has just opened; the next closes it.
    property bool homeByHover: false
    function clockTapped(x) {
        const page = prefs.values.clockClick || "home"
        if (page === "none") return
        if (page === "home") {
            if (view === "home" && homeByHover) homeByHover = false
            else fromBar("home", -1)
        }
        else if (["screenshot", "record", "lock"].includes(page)) fromHome(page)
        else if (page === "terminal" && !prefs.values.consoleEnabled) return
        else keyClick(page, x)
    }
    // A button on the hover card. A picture waits for the card to be gone.
    function fromHome(page) {
        if (page === "screenshot" || page === "record") { show("idle"); homeShot.what = page; homeShot.restart(); return }
        if (page === "source") { openSource(); return }
        if (page === "lock") { show("idle"); Quickshell.execDetached(["loginctl", "lock-session"]); return }
        page = ({ terminal: "console", settings: "prefspanel" })[page] ?? page
        inPlace = page
        if (page !== "console" && page !== "music") show(page)
        else if (barred) fromBar(page, -1)
        else toggle(page)
    }
    Timer { id: homeShot; property string what: ""; interval: theme.animation.morph + 80; onTriggered: what === "record" ? root.shotAs("record") : root.takeScreenshot() }
    // The card's size, by its edges in edit mode: its width, and the height of the part above the buttons.
    property bool homeDragging: false
    property real homeDragW: 0
    property real homeDragH: 0
    readonly property int homeMost: Math.min(1400, (shownScreen ? shownScreen.width : 1920) - 32)
    // Its usual size is also its smallest.
    readonly property int homeLeastW: 744
    readonly property int homeLeastH: 126
    readonly property var homeSaved: { const s = String(prefs.values.homeSize).split("x").map(Number); return { w: s[0] || homeLeastW, h: s[1] || homeLeastH } }
    property bool homeWide: true            // set by the classic card itself
    readonly property int homeWidth: !prefs.values.homeModern ? Math.min(homeWide ? 612 : 340, homeMost) : homeDragging ? homeDragW : consoleFit(homeSaved.w, Math.min(homeLeastW, homeMost), homeMost)
    // No taller than what is in it can fill at that width.
    function homeTallest(w) { return Math.max(homeLeastH, Math.round(w * 0.27)) }
    readonly property int homeHero: homeDragging ? homeDragH : consoleFit(homeSaved.h, homeLeastH, homeTallest(homeWidth))
    Timer { id: homeDragSaved; interval: 200; onTriggered: root.homeDragging = false }
    readonly property bool consoleRunning: terminal.running
    readonly property bool musicRunning: musicPlayer.running
    property bool musicDragging: false
    property bool musicBig: false            // the playlist down to the bottom of the screen
    property real musicDragW: 0
    property real musicDragL: 0
    readonly property var musicSaved: { const s = String(prefs.values.musicSize).split("x").map(Number); return { w: s[0] || musicLeast, list: s[1] || 300 } }
    readonly property int musicW: consoleFit(musicDragging ? musicDragW : musicSaved.w, musicLeast, consoleMaxW)
    readonly property int musicLeast: 666     // any thinner and its buttons run out of room
    readonly property int musicMain: 178
    readonly property int musicEq: 222 + (prefs.values.equalizer && musicPlayer.eq.on ? 16 : 0)
    readonly property int musicFolded: consoleStrip + musicMain + (prefs.values.musicEqualizer ? 8 + musicEq : 0) + consoleEdge
    readonly property int musicMostList: consoleMaxH - musicFolded - 8
    readonly property int musicList: musicBig ? musicMostList : consoleFit(musicDragging ? musicDragL : musicSaved.list, 186, musicMostList)
    readonly property int musicH: musicFolded + (prefs.values.musicPlaylist ? 8 + musicList : 0)
    readonly property int musicWall: musicDragging ? dragWall : !barred || anchorX < 0 ? 0
        : anchorX - musicW / 2 <= 0 ? -1 : anchorX + musicW / 2 >= roomX ? 1 : 0
    Timer { id: musicDragSaved; interval: 200; onTriggered: root.musicDragging = false }
    // --- the notes: the board has one size, each note its own.
    Notes { id: notesStore }
    readonly property var notesService: notesStore
    property bool notesDragging: false
    property bool notesBig: false
    property real notesDragW: 0
    property real notesDragH: 0
    readonly property var noteSize: {
        const n = notesStore.current
        if (!n) return { w: 660, h: 446 }
        const s = String(prefs.values.noteSize).split("x").map(Number)
        return { w: n.w || s[0] || 560, h: n.h || s[1] || 420 }
    }
    onNoteSizeChanged: if (!notesStore.current) notesBig = false
    readonly property int notesW: notesBig ? consoleMaxW : consoleFit(notesDragging ? notesDragW : noteSize.w, 400, consoleMaxW)
    readonly property int notesH: notesBig ? consoleMaxH : consoleFit(notesDragging ? notesDragH : noteSize.h, 240, consoleMaxH)
    readonly property int notesWall: notesDragging ? dragWall : !barred || anchorX < 0 ? 0
        : anchorX - notesW / 2 <= 0 ? -1 : anchorX + notesW / 2 >= roomX ? 1 : 0
    Timer { id: notesDragSaved; interval: 200; onTriggered: root.notesDragging = false }
    // Whether there is an icon for it.
    readonly property bool musicShown: musicPlayer.running && prefs.values.musicIcon
    readonly property bool consoleShown: terminal.running && prefs.values.consoleEnabled && prefs.values.consoleIcon
    // A page other than `except` whose contents are still on their way out.
    function stillSinking(except) {
        const pages = { toast: toastPage, home: homePage, media: mediaPage, controls: controlsPage, launcher: launcherPage,
            prefspanel: prefsPage, app: appPage, clipboard: clipboardPage, emoji: emojiPage, wallpaper: wallpaperPage,
            calculator: calculatorPage, timer: timerPage, monitor: monitorPage, calendar: calendarPage, power: powerPage, usage: usagePage, tasks: tasksPage, equalizer: equalizerPage, music: musicPage, notes: notesPage }
        for (const name in pages) if (name !== except && !pages[name].open && pages[name].settle > 0.01) return true
        return false
    }
    property int hopWaits: 0
    property bool snap: false       // size changes jump, without the morph
    property string hopTo: ""
    property real hopX: 0
    Timer {
        id: hopTimer
        interval: root.hopWaits > 0 ? 30 : theme.animation.fast + 30   // the island has faded out by then
        onTriggered: {
            // Should the old contents still be showing (a busy moment), give
            // them a little longer, up to a quarter of a second more.
            if (root.stillSinking(root.hopTo) && root.hopWaits < 8) { root.hopWaits++; restart(); return }
            root.hopWaits = 0
            // Unseen now: close it and jump to the pill at the new spot at
            // once, then the new panel grows out of the bar as usual.
            root.snap = true
            if (root.view !== "idle") root.showNow("idle")
            root.anchorX = root.hopX
            root.snap = false
            root.hopping = false
            root.showNow(root.hopTo)
            if (root.hopKeyboard) { root.hopKeyboard = false; root.keyboard = true; root.takeFocus() }
        }
    }
    // The colour or folder window opened from a panel: the panel steps aside, so
    // it does not lie over that window or take the first click, and comes back
    // to the same place once a choice is made.
    property var aheadOf: null
    function pageOf(name) { return name === "controls" ? controlsPage.item : name === "prefspanel" ? prefsPage.item : null }
    Connections {
        target: root.prefs
        function onPickingChanged() {
            if (root.prefs.picking) {
                if (root.view === "idle") return      // from the Settings window
                root.aheadOf = { view: root.view, x: root.anchorX, spot: root.pageOf(root.view)?.spot?.() ?? null }
                stepAside.restart()
                return
            }
            stepAside.stop()
            const back = root.aheadOf
            root.aheadOf = null
            if (!back || root.view !== "idle" || root.hopping) return
            root.inPlace = back.view      // where it was, not where the settings say
            root.anchorX = back.x
            root.showNow(back.view)
            if (back.spot) Qt.callLater(() => root.pageOf(back.view)?.goTo?.(back.spot))
        }
    }
    // The window takes a moment to appear.
    Timer { id: stepAside; interval: 300; onTriggered: if (root.aheadOf && root.view === root.aheadOf.view) root.showNow("idle") }
    // A page of quick settings to open on (Pixel settings), once it is built.
    property string pendingDetail: ""
    function openPendingDetail() {
        if (pendingDetail === "" || !controlsPage.item || view !== "controls") return
        controlsPage.item.detail = pendingDetail
        pendingDetail = ""
    }
    Connections { target: controlsPage; function onItemChanged() { root.openPendingDetail() } }
    function toggle(next) {
        next = redirected(next, true)
        if (next === "") return
        if (next === "idle") { show(next); return }
        if (next === "settings" && prefs.values.modernSettings) next = "prefspanel"
        else if (next === "settings") { show(next); return }
        if (view !== next) { anchorX = -1; panelScreen = null }   // keyboard shortcuts open in the middle, on the main monitor
        show(view === next ? "idle" : next)
        // While the old panel fades out first, the new one takes the keyboard when it opens.
        hopKeyboard = hopping
        keyboard = view !== "idle"
        takeFocus()
    }
    function takeFocus() {
        if (keyboard && view !== "launcher" && view !== "power" && view !== "clipboard" && view !== "emoji" && view !== "wallpaper" && view !== "timer") Qt.callLater(island.forceActiveFocus)
    }
    property bool hopKeyboard: false
    // A pinned app's shortcut. An empty place opens the menu to fill it.
    function openPinned(slot) {
        const id = prefs.values.pinnedApps.split(",")[slot]
        const app = id ? DesktopEntries.byId(id) : null
        if (!app) { toggle("launcher"); return }
        Launch.app(app)
        show("idle")
    }
    function step(delta) {
        const index = pages.indexOf(view)
        if (index >= 0) show(pages[(index + delta + pages.length) % pages.length])
    }
    function flash(kind) {
        if (view !== "idle") return
        anchorX = -1
        osd = kind
        osdTimer.restart()
    }

    Theme { id: theme }

    LazyLoader {
        id: settingsLoader
        active: root.settingsOpen
        SettingsWindow {
            prefs: root.preferences
            notifications: root.notificationService
            weather: weatherData
            meetings: root.microphoneService.meetings
            onDismissed: root.settingsOpen = false
        }
    }
    Binding { target: Accent; property: "fromWallpaper"; value: root.prefs.values.wallpaperAccent }
    Binding { target: Accent; property: "background"; value: root.prefs.values.background === "wallpaper" ? Accent.darkTint : root.prefs.values.background }
    Binding { target: Accent; property: "backgroundTransparency"; value: root.prefs.values.backgroundTransparency }
    // The Font card in Look.
    Binding { target: Fonts; property: "topCustom"; value: !!root.prefs.values.topFontCustom }
    Binding { target: Fonts; property: "topFamily"; value: String(root.prefs.values.topFontFamily || "") }
    Binding { target: Fonts; property: "topWeight"; value: Number(root.prefs.values.topFontWeight ?? -1) }
    Binding { target: Fonts; property: "topItalic"; value: !!root.prefs.values.topFontItalic }
    Binding { target: Fonts; property: "topUnderline"; value: !!root.prefs.values.topFontUnderline }
    Binding { target: Fonts; property: "topStrike"; value: !!root.prefs.values.topFontStrike }
    Binding { target: Fonts; property: "topCaps"; value: String(root.prefs.values.topFontCaps || "") }
    Binding { target: Fonts; property: "topSize"; value: Number(root.prefs.values.topFontSize) || 1 }
    Binding { target: Fonts; property: "topSpacing"; value: Number(root.prefs.values.topFontSpacing) || 0 }
    Binding { target: Accent; property: "cardCustom"; value: String(root.prefs.values.cardColor || "").length > 0 }
    Binding { target: Accent; property: "cardColor"; value: root.prefs.values.cardColor === "wallpaper" ? Accent.darkTint : (root.prefs.values.cardColor || "transparent") }
    Binding { target: Accent; property: "cardTransparency"; value: root.prefs.values.cardTransparency || 0 }
    // Pixel style's own card colour, for what opens inside its quick settings.
    Binding { target: Accent; property: "pixelCardCustom"; value: String(root.prefs.values.pixelCardColor || "").length > 0 }
    Binding { target: Accent; property: "pixelCardColor"; value: root.prefs.values.pixelCardColor === "wallpaper" ? Accent.darkTint : (root.prefs.values.pixelCardColor || "transparent") }
    Binding { target: Accent; property: "pixelCardTransparency"; value: root.prefs.values.pixelCardTransparency || 0 }
    required property var prefs
    Audio { id: audio; onFeedback: root.flash("volume") }
    // Keep awake: while this runs, the screen does not dim, lock or sleep on its
    // own. It ends with Eidos, so a restart is back to normal.
    Process {
        id: keepAwake
        command: ["setpriv", "--pdeathsig", "TERM", "kde-inhibit", "--power", "--screenSaver",
            "setpriv", "--pdeathsig", "TERM", "sleep", "infinity"]
    }
    Microphone { id: microphone; privacy.wanted: root.prefs.values.privacyDots; activity.wanted: root.prefs.values.liveActivities; meetings.link: root.prefs.values.calendarLink }
    Equalizer { id: equalizer; prefs: root.prefsService }
    readonly property var equalizerService: equalizer
    Clipboard { id: clipboard; memoryOnly: root.prefs.values.clipboardMemory; clearOnLock: root.prefs.values.clipboardClearOnLock }
    Brightness { id: brightness; onFeedback: root.flash("brightness") }
    Workspaces { id: workspaces }
    // Only the spread-out bar shows it.
    ActiveApp { id: activeApp; wanted: root.prefs.values.liveActivities || (root.prefs.style === "bar" && root.prefs.values.barSpread) || (root.prefs.values.slimBars && monitorService.others.length > 0) }
    // Window tiling, off until Meta+Alt+T.
    Tiling {}
    TilingSplits { id: tilingSplits }
    SplitHandle { tiling: tilingSplits }
    Notifications { id: notifications; prefs: root.prefsService }
    // Nothing is read unless a panel that shows the meters is open.
    SystemStats {
        id: systemStats
        prefs: root.prefsService
        active: root.prefs.values.monitor && root.prefs.anyMeter && (root.mode === "controls" && root.prefs.values.monitorControls
                                         || root.mode === "launcher" && root.prefs.values.monitorLauncher
            || root.barred && root.prefs.values.monitorBar) || root.mode === "home" || detail
        // The usage panel is open, on its own or in quick settings.
        detail: root.mode === "usage" || (root.mode === "controls" && root.pixelControls && !!root.pixelPage && root.pixelPage.detail === "usage")
    }
    Updates { id: updates }
    Weather { id: weatherData; prefs: root.prefsService }
    // Opens itself when the timer runs out, so it cannot be missed.
    Timekeeper {
        id: timekeeper
        prefs: root.prefsService
        // Its panel, unless something else is open: then the notification has a Stop too.
        onFinished: if (root.view === "idle" || root.hovering) root.show("timer")
        onSilenced: if (root.view === "timer" && !root.barred && !root.pointerIn) { root.visited = true; leaveTimer.restart() }
    }
    // The app menu is wider while the meters run down its side.
    // Wider when notifications have their own column.
    readonly property bool pixelControls: prefs.values.quickStyle === "pixel"
    readonly property int controlsWidth: pixelControls ? (prefs.values.notifications ? 920 : 520)
        : prefs.values.notifications && prefs.values.notificationsAside ? 765 : 440
    // The Modern app menu sizes itself to its page: columns and rows are settings.
    readonly property int modernLauncherWidth: {
        const tile = prefs.values.launcherIconSize || 64
        const columns = Math.max(1, prefs.values.launcherFavColumns || 8)
        const meters = prefs.values.monitor && prefs.anyMeter && prefs.values.monitorLauncher
            && !prefs.monitorOnBar && !prefs.values.monitorAtBottom ? 64 + theme.spacing.sm : 0
        return columns * (tile + theme.spacing.xl) + meters + theme.spacing.lg * 2
    }
    readonly property int launcherWidth: {
        const wanted = prefs.values.launcherStyle === "modern"
            ? (root.launcherItem ? root.launcherItem.panelWidth : modernLauncherWidth)
            : prefs.values.monitor && prefs.anyMeter && prefs.values.monitorLauncher
            && !prefs.monitorOnBar && !prefs.values.monitorAtBottom ? 584 : 512
        // Never wider than the screen it opens on.
        const room = root.shownScreen ? root.shownScreen.width - 48 : wanted
        return Math.min(wanted, room)
    }
    // The classic card is narrower when its right side has nothing to show.
    readonly property int calendarWidth: prefs.agenda ? 769 : 336
    // The popup leaves by itself, but not while pointed at; urgent ones stay.
    Timer {
        id: toastTimer
        interval: 1000 * (Number(root.prefs.values.notificationStay) || 5)
        running: !!notifications.toast && root.prefs.values.notificationStay !== "never" && notifications.toast.urgency !== Desktop.NotificationUrgency.Critical && !(root.aside ? asideToast.hovered : islandHover.hovered) && !notifications.replying
        onTriggered: notifications.hideToast()
    }
    Connections {
        target: notifications
        function onToastChanged() {
            root.aside = !!notifications.toast && (root.view !== "idle" || root.aside) && root.prefs.values.notificationBeside !== "off"
            if (root.view === "idle" && notifications.toast) root.anchorX = -1
            if (toastTimer.running) toastTimer.restart()
        }
    }
    LazyLoader {
        active: root.prefs.values.corners || root.prefs.values.cornersTopOnly
        ScreenCorners { topOnly: root.prefs.values.cornersTopOnly }
    }
    // Checks every second, so the clock is right straight after sleep, but only
    // hands a new time to the views when the minute changes: they show no seconds.
    Timer {
        interval: 1000; running: true; repeat: true
        onTriggered: {
            const time = new Date()
            if (Math.floor(time / 60000) !== Math.floor(root.now / 60000)) root.now = time
        }
    }
    Timer { id: osdTimer; interval: 1200; onTriggered: root.osd = "" }
    // In edit mode the card is where that is switched off: a click, or a longer
    // rest, so that it does not come in the way of dragging.
    function editTapped() { enterTimer.stop(); anchorX = -1; show("home") }
    Timer { id: enterTimer; interval: root.editing ? 1300 : Number(root.prefs.values.homeDelay) || 120; onTriggered: if (!(root.editing && (carried.busy || Date.now() - root.handled < 1200)) && !coverSpot.resting && root.prefs.values.hoverOpen && (root.barred ? bar.overClock : islandHover.hovered) && (root.mode === "idle" || (root.hovering && bar.overClock)) && (root.barred || !idleView.overControls)) { root.anchorX = -1; root.show("home"); root.homeByHover = true } }
    Timer {
        id: mediaTimer
        interval: 200
        onTriggered: {
            if (root.editing || coverSpot.resting || !root.prefs.values.hoverOpen || !root.player || !(root.mode === "idle" || root.view === "home" || (root.barred && root.hovering))) return
            if (root.barred ? !bar.overMedia : !idleView.overTrack) return
            if (root.prefs.values.musicHover === "none") return
            if (root.prefs.values.musicHover === "home") {
                if (root.view !== "home") { root.anchorX = -1; root.show("home"); coverSpot.hold() }
                return
            }
            root.anchorX = root.barred ? bar.mediaX() : -1
            root.show("media")
            coverSpot.hold()
        }
    }
    Timer {
        id: jobTimer
        interval: 250
        onTriggered: {
            if (root.editing || !root.prefs.values.hoverOpen || !root.overJob || !(root.mode === "idle" || root.hovering)) return
            root.anchorX = root.barred ? bar.jobX() : -1
            root.show("jobs")
            root.hoverJobs = true
        }
    }
    Timer {
        id: appTimer
        interval: 250
        onTriggered: {
            if (root.editing || !root.prefs.values.hoverOpen || !bar.overApp || !(root.mode === "idle" || root.hovering)) return
            root.anchorX = bar.appX()
            root.show("app")
        }
    }
    // On the notch and island every panel closes the moment the pointer leaves it.
    // On the bar none does: there a click elsewhere closes, or another panel.
    readonly property bool pointerIn: islandHover.hovered || onSource || (view === "console" && terminal.over)
    // A panel opened with a shortcut waits for the pointer to come first.
    property bool visited: false
    // Something is half done: a password, a name, a drag, a question.
    readonly property bool entering: typing && view !== "launcher" && !(view === "controls" && root.pixelPage?.detail === "calculator")
    readonly property bool halfway: entering || holding || staysOpen || consoleDragging || musicDragging || notesDragging || homeDragging || (view === "home" && editing && (homePage.item as HomeView)?.busy === true) || (view === "notes" && !!notesPage.item && (notesPage.item as NotesView).busy) || shooting || (view === "timer" && timekeeper.ringing)
    // The panel got smaller, or gave way to a smaller one, and left a mouse that
    // did not move beside it. That is no leaving: coming closer keeps it open,
    // moving away closes it at once.
    property bool slipped: false
    property point nearest: Qt.point(0, 0)      // where the mouse was closest to it, on the screen
    property real shrankAt: 0
    onPointerInChanged: {
        if (pointerIn) { visited = true; slipped = false; leaveTimer.stop(); return }
        if (view !== "idle" && !hovering && Date.now() - shrankAt < 400) slipped = true
        leaveTimer.restart()
    }
    function awayBy(at) {
        const x = (outside.width - window.width) / 2 + island.x, y = root.topInset + island.y
        return Math.hypot(Math.max(x - at.x, 0, at.x - x - island.width), Math.max(y - at.y, 0, at.y - y - island.height))
    }
    function mouseBeside(x, y) {
        if (!slipped) return
        const at = Qt.point(x, y), gone = awayBy(at) - awayBy(nearest)
        if (gone < 0) nearest = at
        else if (gone > 10) { slipped = false; leaveTimer.restart() }
    }
    Timer {
        id: leaveTimer
        // Just long enough to cross from the console's frame to its text.
        interval: root.view === "console" ? 250 : 140
        onTriggered: {
            if (root.barred || root.pointerIn || !root.visited || root.view === "idle") return
            if (root.view === "console" && !terminal.tellsOver) return
            if (root.staysOpen || root.slipped) return
            // Looked at again until it is done.
            if (root.halfway || root.hopping) restart()
            else root.show("idle")
        }
    }

    Polkit {
        prefs: root.prefsService
        screen: root.screen
    }
    // The card comes with its own sound; ten seconds later a normal notification follows.
    Connections {
        target: root.microphoneService.meetings
        function onReminded() { if (root.prefs.values.notificationSound && !root.prefs.values.focus) notifications.playSound("marimba") }
        function onFollowUp(title, when) { Quickshell.execDetached(["notify-send", "-a", "Eidos", "-i", "calendar", "Meeting " + when, title]) }
    }
    Screenshot {
        id: screenshot
        prefs: root.prefsService
        onShutter: if (root.prefs.values.screenshotSound) notifications.playSound(root.prefs.values.shutterSound)
    }
    // A capture is running: an open panel must not close itself while it is
    // being photographed.
    readonly property bool shooting: screenshot.step !== "off"
    // An open panel stays open, so that it is in the picture.
    function takeScreenshot() {
        // Settings can hand the keys back to Spectacle.
        screenshotDelay.kde = prefs.values.screenshotTool === "kde"
        screenshotDelay.what = ""
        screenshotDelay.interval = 1
        screenshotDelay.restart()
    }
    // The screenshot shortcuts. "instant" is whole screen, copied and saved with
    // no picker; the rest open the picker already in that mode.
    function shotAs(what) {
        if (prefs.values.screenshotTool === "kde") { takeScreenshot(); return }
        screenshotDelay.kde = false
        screenshotDelay.what = what
        screenshotDelay.interval = 1
        screenshotDelay.restart()
    }
    Timer {
        id: screenshotDelay
        property bool kde: false
        property string what: ""
        // Spectacle, when Settings hands the keys back to it.
        onTriggered: kde ? Launch.run(["spectacle"])
            : what === "" ? screenshot.toggle(root.screen)
            : screenshot.openAs(what, root.screen)
    }

    IpcHandler {
        target: "notch"
        function screenshot(): void { root.takeScreenshot() }
        function shotArea(): void { root.shotAs("area") }
        function shotWindow(): void { root.shotAs("window") }
        function shotScreen(): void { root.shotAs("instant") }
        function shotTimer(): void { root.shotAs("timer") }
        function shotRecord(): void { root.shotAs("record") }
        // Starts a recording, or stops the one that is running.
        function record(): void { root.shotAs("record") }
        function home(): void { root.toggle("home") }
        function controls(): void { root.toggle("controls") }
        function launcher(): void { root.toggle("launcher") }
        function calendar(): void { root.toggle("calendar") }
        // Opens a panel on another monitor, e.g. `monitor HDMI-A-1 calendar` or `monitor HDMI-A-1 monitor`.
        function monitor(name: string, page: string): void {
            const screen = monitorService.others.find(s => s.name === name)
            if (screen) root.fromSlim(screen, page, screen.width / 2)
        }
        function power(): void { root.toggle("power") }
        function clipboard(): void { root.toggle("clipboard") }
        function emoji(): void { root.toggle("emoji") }
        function wallpaper(): void { root.toggle("wallpaper") }
        function timer(): void { root.toggle("timer") }
        function calculator(): void { root.toggle("calculator") }
        function usage(): void { root.toggle("usage") }
        function tasks(): void { root.toggle("tasks") }
        function notes(): void { root.toggle("notes") }
        function equalizer(): void { root.toggle("equalizer") }
        function music(): void { root.toggleMusic() }
        function terminal(): void { root.toggleConsole() }
    function stopwatch(): void { root.toggle("timer") }
        function app1(): void { root.openPinned(0) }
        function app2(): void { root.openPinned(1) }
        function app3(): void { root.openPinned(2) }
        function app4(): void { root.openPinned(3) }
        function app5(): void { root.openPinned(4) }
        function app6(): void { root.openPinned(5) }
        function app7(): void { root.openPinned(6) }
        function app8(): void { root.openPinned(7) }
        function appmenu(): void { if (activeApp.app) root.toggle("app") }
        // Sent by the shell hook in terminal/ when a command starts and ends.
        function jobStart(id: string, command: string): void { microphone.activity.start(id, command, activeApp.window) }
        function activity(): void { if (microphone.activity.shown.length) root.toggle("jobs") }
        function jobEnd(id: string, status: int): void { microphone.activity.end(id, status) }
        function wifi(): void { root.toggle("wifi") }
        function bluetooth(): void { root.toggle("bluetooth") }
        function battery(): void { root.toggle("battery") }
        function sound(): void { root.toggle("sound") }
        function shortcuts(): void { root.toggle("shortcuts") }
        function awake(): void { keepAwake.running = !keepAwake.running }
        function search(query: string): void {
            root.anchorX = -1
            root.show("launcher")
            Qt.callLater(() => root.launcherItem?.setQuery(query))
        }
        function settings(): void { root.toggle("settings") }
        function settingsNotch(): void { root.toggle("prefspanel") }
        function timerStop(): void { timekeeper.silence() }
        function edit(): void { root.prefs.editing = !root.prefs.editing }
        function close(): void { root.show("idle") }
        // Cycle notch, dynamic island and bar, e.g. from a shortcut.
        function style(): void {
            const styles = ["notch", "island", "bar"]
            root.prefs.values.style = styles[(styles.indexOf(root.prefs.style) + 1) % styles.length]
        }
    }

    // Sleep takes the screen away for a moment, leaving only a nameless stand-in.
    // The panels hide until a real screen is back and then attach to it again.
    Monitors { id: monitorService; prefs: root.prefsService }
    readonly property var screen: monitorService.primary
    // The panels open on the main monitor, or on another one when asked from
    // its slim bar. They go back to the main monitor once closed.
    property var panelScreen: null
    readonly property var shownScreen: panelScreen !== null && monitorService.others.includes(panelScreen) ? panelScreen : screen
    readonly property int topInset: away ? slimBars.barHeight : 0
    readonly property bool away: shownScreen !== screen
    property string monitorName: ""
    onViewChanged: { if (view !== "console") consoleMenu.shut(); if (view !== "home") homeByHover = false; if (view === "idle") returnTimer.restart(); else returnTimer.stop(); followConsole() }
    Timer {
        id: returnTimer
        interval: theme.animation.morph + 200
        onTriggered: root.panelScreen = null
    }
    function fromSlim(screen, page, x) {
        returnTimer.stop()
        if (view === page && shownScreen === screen && (page !== "monitor" || monitorName === screen.name)) { show("idle"); return }
        panelScreen = screen
        monitorName = screen.name
        anchorX = x
        show(page)
    }
    SlimBars {
        id: slimBars
        monitors: monitorService
        prefs: root.prefsService
        activeApp: root.activeAppService
        now: root.now
        onPageRequested: (screen, page, x) => root.fromSlim(screen, page, x)
        // The console and screenshots have a screen of their own to open on.
        onKeyClicked: (screen, page, x) => page === "terminal" || page === "screenshot" ? root.keyClick(page, -1) : root.fromSlim(screen, page, x)
    }

    // Reserves the strip at the top so maximized windows stay below the island.
    PanelWindow {
        screen: root.screen
        visible: root.screen !== null && ((root.prefs.values.reserveSpace && !root.prefs.values.autohide) || root.barred)   // a bar must not cover windows
        anchors { top: true; left: true; right: true }
        implicitHeight: root.savedHeight + root.topGap
        exclusiveZone: root.savedHeight + root.topGap
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Bottom
    }

    AsideToast {
        id: asideToast
        home: root.shownScreen
        open: root.view !== "idle"
        service: notifications
        on: root.aside && !!notifications.toast
        side: root.prefsService.values.notificationBeside
        hangs: root.prefsService.values.notificationShape === "notch" || (root.prefsService.values.notificationShape !== "island" && root.notched)
        edge: root.away ? root.topInset : root.barred ? root.idleHeight : 0
        panel: island
        inset: root.topInset
        roof: root.away ? root.topInset : root.barred ? root.idleHeight : root.topGap
    }

    // While a panel is open, a click anywhere else closes it. This covers the
    // screen invisibly, with holes where the panel and the bar are, so it does
    // not matter which of the two windows is on top.
    PanelWindow {
        id: outside
        screen: root.shownScreen
        // Always mapped: only whether it takes clicks changes. Hiding and
        // showing it rebuilt a full-screen window on every panel switch, and
        // KWin animated each one away over the panels.
        visible: root.shownScreen !== null
        // On the notch and island the home card follows the pointer by itself unless a shortcut opened it.
        readonly property bool catching: root.view !== "idle" && !root.staysOpen && (!root.hovering || root.keyboard || root.barred)
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "eidos-outside"
        mask: Region {
            item: outsideArea
            Region {
                intersection: Intersection.Subtract
                x: Math.round((outside.width - window.width) / 2 + island.x)
                y: Math.round(island.y + root.topInset)
                width: Math.round(island.width)
                height: Math.round(island.height)
            }
            Region {
                intersection: Intersection.Subtract
                x: Math.round((outside.width - window.width) / 2 + root.launcherMenuRect.x)
                y: Math.round(root.launcherMenuRect.y + root.topInset)
                width: Math.round(root.launcherMenuRect.width)
                height: Math.round(root.launcherMenuRect.height)
            }
            Region {
                intersection: Intersection.Subtract
                width: outside.width
                height: root.away ? slimBars.barHeight : root.idleHeight
            }
            // The dock: clicks there reach it, so they are not spent closing this.
            Region {
                intersection: Intersection.Subtract
                readonly property bool here: MenuBus.dockScreen === root.shownScreen
                x: here ? Math.round(MenuBus.dockRect.x) : 0
                y: here ? Math.round(MenuBus.dockRect.y) : 0
                width: here ? Math.round(MenuBus.dockRect.width) : 0
                height: here ? Math.round(MenuBus.dockRect.height) : 0
            }
            // While an app menu's right-click menu is open, the island's own
            // window takes the whole screen instead (see menuCatcher), so
            // this one takes nothing and cannot sit on top of the menu.
            Region {
                intersection: Intersection.Subtract
                width: root.launcherMenuOpen ? outside.width : 0
                height: root.launcherMenuOpen ? outside.height : 0
            }
        }

        MouseArea {
            id: outsideArea
            width: outside.catching ? parent.width : 0
            height: outside.catching ? parent.height : 0
            enabled: outside.catching
            acceptedButtons: Qt.AllButtons
            onPressed: root.show("idle")
            hoverEnabled: !root.barred
            onEntered: root.mouseBeside(mouseX, mouseY)
            onPositionChanged: event => root.mouseBeside(event.x, event.y)
            // Off to the dock or another screen.
            onExited: if (root.slipped && !root.pointerIn) exitCheck.restart()
            Timer { id: exitCheck; interval: 60; onTriggered: if (root.slipped && !root.pointerIn && !outsideArea.containsMouse) { root.slipped = false; leaveTimer.restart() } }
        }
    }

    // What edit mode is carrying, over everything and out of the pointer's way.
    PanelWindow {
        screen: root.shownScreen
        visible: root.editing && root.shownScreen !== null
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region { item: heightGrip.visible ? heightGrip : null }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "eidos-carried"
        HeightGrip {
            id: heightGrip
            // The bar's whole lower edge, also under an open card. Not while something is carried.
            visible: held || ((root.barred || root.mode === "idle") && !root.away && !carried.busy)
            wide: root.barred
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.barred ? parent.width : 96
            y: (root.barred ? 0 : root.topGap) + root.idleHeight - 5
            value: root.savedScale
            shown: root.topScale
            unit: theme.notch.idleHeight
            onDragged: value => root.scaleDragged = value
            onEnded: {
                const next = root.scaleDragged
                if (!next || next === root.savedScale) root.scaleDragged = 0
                else root.prefsService.values.topScale = next
            }
        }
        ArrangeGhost { id: carried; zoom: root.topScale; offsetY: root.barred ? 0 : root.topInset }
    }

    // The full bar, always on the main monitor.
    PanelWindow {
        screen: root.screen
        visible: root.screen !== null && root.barred
        anchors { top: true; left: true; right: true }
        // Room under the bar for the rounded screen corners.
        implicitHeight: root.idleHeight + Math.ceil(18 * root.topScale)
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        // Only the bar takes the pointer; the corners let it through.
        mask: Region { width: bar.width; height: root.idleHeight }
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "eidos-bar"
        BackgroundEffect.blurRegion: root.blurred ? barBlur : null

        BarRegion {
            id: barBlur
            width: Math.round(bar.width)
            height: Math.round(bar.height)
            corners: root.prefs.values.corners
        }

        BarView {
            id: bar
            width: parent.width
            height: root.idleHeight
            zoom: root.topScale
            prefs: root.prefsService
            workspaces: root.workspacesService
            microphone: root.microphoneService
            audio: root.audioService
            player: root.player
            pending: notifications.count
            keeper: timekeeper
            now: root.now
            stats: systemStats
            appIcon: activeApp.icon
            appWindows: activeApp.windows.length
            onOverAppChanged: {
                if (overApp) { leaveTimer.stop(); appTimer.restart() }
                else { appTimer.stop(); if (!islandHover.hovered) leaveTimer.restart() }
            }
            onPageRequested: (page, x) => root.fromBar(page, x)
            onMusicHeld: x => root.toggleMusic(x)
            onSourceRequested: x => root.openSource(x)
            onKeyClicked: (page, x) => root.keyClick(page, x)
            consoles: root.consoleShown || (root.editing && prefs.values.consoleEnabled && prefs.values.consoleIcon)
            consolesNow: root.consoleShown
            editing: root.editing
            ghost: carried
            onEditTapped: root.editTapped()
            onClockTapped: x => root.clockTapped(x)
            onHandled: root.handled = Date.now()
            consoleBusy: terminal.busy > 0
            musics: root.musicShown || (root.editing && prefs.values.musicIcon)
            musicsNow: root.musicShown
            onMusicRequested: x => root.toggleMusic(x)
            onConsoleRequested: (click, x) => { if (click || prefs.values.consoleMiddleClick) root.toggleConsole(x) }
            onOverClockChanged: {
                if (overClock) { leaveTimer.stop(); enterTimer.restart() }
                else { enterTimer.stop(); if (!islandHover.hovered) leaveTimer.restart() }
            }
            onOverMediaChanged: {
                if (overMedia) { leaveTimer.stop(); mediaTimer.restart() }
                else { mediaTimer.stop(); if (!islandHover.hovered) leaveTimer.restart() }
            }
            onOverJobChanged: {
                if (overJob) { leaveTimer.stop(); jobTimer.restart() }
                else { jobTimer.stop(); if (!islandHover.hovered) leaveTimer.restart() }
            }
        }
    }

    PanelWindow {
        id: window
        screen: root.shownScreen
        visible: root.shownScreen !== null
        anchors { top: true; left: root.barred; right: root.barred }
        // The linter does not know the layer window's margins
        // qmllint disable missing-property
        margins.top: root.topInset
        // qmllint enable missing-property
        // The layer surface covers the whole screen and never changes size, so
        // opening a wide or tall app menu does not resize it on every frame of
        // the animation. Only the island inside it moves; the mask below keeps
        // the rest of the surface click-through.
        implicitWidth: root.shownScreen ? root.shownScreen.width : 1920
        implicitHeight: root.shownScreen ? root.shownScreen.height : 1080
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        // Only the island and the bar take input; the rest is click-through.
        mask: Region {
            item: root.tucked ? edge : island
            Region {
                x: Math.round(root.launcherMenuRect.x)
                y: Math.round(root.launcherMenuRect.y)
                width: Math.round(root.launcherMenuRect.width)
                height: Math.round(root.launcherMenuRect.height)
            }
            // While an app menu's right-click menu is open, all of the screen
            // but the bar and the dock. A menu hanging past the edge of the app
            // menu then takes clicks wherever it is drawn, with no worked-out
            // rectangle to fall behind; a click anywhere else lands on
            // menuCatcher and closes it.
            // (A flat list, applied in order; the island goes back on at the end
            // in case the dock's hole cut into a tall app menu.)
            Region {
                width: root.launcherMenuOpen ? window.width : 0
                height: root.launcherMenuOpen ? window.height : 0
            }
            Region {
                intersection: Intersection.Subtract
                width: root.launcherMenuOpen ? window.width : 0
                height: root.launcherMenuOpen && root.barred && !root.away ? root.idleHeight : 0
            }
            Region {
                intersection: Intersection.Subtract
                readonly property bool here: root.launcherMenuOpen && MenuBus.dockScreen === root.shownScreen
                x: here ? Math.round(MenuBus.dockRect.x) : 0
                y: here ? Math.round(MenuBus.dockRect.y - root.topInset) : 0
                width: here ? Math.round(MenuBus.dockRect.width) : 0
                height: here ? Math.round(MenuBus.dockRect.height) : 0
            }
            Region { item: root.launcherMenuOpen ? island : null }
        }
        // Under the island: while a right-click menu of the app menu is open,
        // a click away from it and the app menu closes them, as the outside
        // window does the rest of the time.
        MouseArea {
            id: menuCatcher
            anchors.fill: parent
            enabled: root.launcherMenuOpen
            acceptedButtons: Qt.AllButtons
            onPressed: root.show("idle")
        }

        // A thin strip along the top edge that brings the hidden island back.
        Item {
            id: edge
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.autoHidden ? Math.max(root.idleWidth, root.idleContentWidth) + 48 : 0
            height: root.autoHidden ? 4 : 0
            HoverHandler {
                id: edgeHover
                onHoveredChanged: {
                    if (hovered) { unpeekTimer.stop(); root.peeking = true }
                    else unpeekTimer.restart()
                }
            }
        }
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "eidos-notch"
        BackgroundEffect.blurRegion: !root.blurred || root.tucked ? null : root.notched ? notchBlur : islandBlur

        // Blur follows the shape that is drawn: the pill or card, or the notch with its flares.
        Region {
            id: islandBlur
            x: Math.round(island.x)
            y: Math.round(island.y)
            width: Math.round(island.width)
            height: Math.round(island.height)
            radius: Math.round(surface.radius)
        }
        Region {
            id: notchBlur
            x: Math.round(island.x) + theme.notch.flare
            y: Math.round(island.y)
            width: Math.round(island.width) - theme.notch.flare * 2
            height: Math.round(island.height)
            bottomLeftRadius: Math.round(notchShape.bottomRadius)
            bottomRightRadius: Math.round(notchShape.bottomRadius)
            CornerRegion {
                size: theme.notch.flare
                x: notchBlur.x - size
                y: notchBlur.y
            }
            CornerRegion {
                size: theme.notch.flare
                x: notchBlur.x + notchBlur.width
                y: notchBlur.y
                centreRight: true
            }
        }
        // The console's own window takes the keys, not its frame.
        WlrLayershell.keyboardFocus: root.view === "console" ? WlrKeyboardFocus.None
            : root.view === "launcher" || root.view === "calculator" || root.view === "clipboard" || root.view === "emoji" || root.view === "power" || root.view === "prefspanel" || root.typing || root.jotting || root.keyboard ? WlrKeyboardFocus.Exclusive
            : root.mode === "toast" && !!toastPage.item && (toastPage.item as ToastView).canReply ? WlrKeyboardFocus.OnDemand
            : root.view === "idle" || root.hovering ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand

        RectangularShadow {
            // Fades with the panel: while one panel fades out for another, a
            // shadow left behind would shrink and jump across on its own.
            visible: !root.notched && island.opacity > 0
            opacity: island.opacity
            anchors.fill: island
            radius: surface.radius
            blur: 24
            offset.y: 6
            color: "#66000000"
        }

        FocusScope {
            id: island
            property real wasWide: 0
            property real wasTall: 0
            onWidthChanged: { if (width < wasWide) root.shrankAt = Date.now(); wasWide = width }
            onHeightChanged: { if (height < wasTall) root.shrankAt = Date.now(); wasTall = height }
            anchors.top: parent.top
            // Autohide slides it up out of view; the bar and other screens only fade.
            anchors.topMargin: (root.autoHidden ? -(height + 8) : 0) + (root.barred && !root.away ? root.idleHeight : root.topGap)
            opacity: root.tucked || root.hopping ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: root.hopping ? theme.animation.fast : root.autoHidden ? theme.animation.morph : theme.animation.normal; easing.type: Easing.InOutCubic } }
            Behavior on anchors.topMargin { NumberAnimation { duration: theme.animation.morph; easing.type: Easing.InOutCubic } }
            // The notch flares outwards at the top; content stays between the flares.
            readonly property int side: root.notched ? theme.notch.flare : 0
            // Centred, or under the clicked spot on the bar. At a screen edge the
            // panel sits flush against it. The app menu can be pinned instead.
            readonly property string placement: root.mode === "launcher" || (root.launcherPlaced && root.mode === "idle") ? (root.prefsService.values.launcherPlacement || "mouse") : "mouse"
            x: Math.round(placement === "center" ? (parent.width - width) / 2
                : placement === "left" ? -side
                : placement === "right" ? parent.width - width + side
                : !(root.barred || root.away) || root.anchorX < 0 ? (parent.width - width) / 2
                : Math.max(-side, Math.min(parent.width - width + side, root.anchorX - width / 2)))
            focus: true

            readonly property var page: root.mode === "home" ? homePage.item
                : root.mode === "media" ? mediaPage.item
                : root.mode === "controls" ? controlsPage.item
                : root.solo ? soloPage.item
                : root.mode === "launcher" ? root.launcherItem
                : root.mode === "clipboard" ? clipboardPage.item
                : root.mode === "emoji" ? emojiPage.item
                : root.mode === "wallpaper" ? wallpaperPage.item
                : root.mode === "timer" ? timerPage.item
                : root.mode === "calculator" ? calculatorPage.item
                : root.mode === "usage" ? usagePage.item
                : root.mode === "tasks" ? tasksPage.item
                : root.mode === "equalizer" ? equalizerPage.item
                : root.mode === "calendar" ? calendarPage.item
                : root.mode === "power" ? powerPage.item
                : root.mode === "prefspanel" ? prefsPage.item
                : root.mode === "monitor" ? monitorPage.item
                : root.mode === "toast" ? toastPage.item
                : root.mode === "app" ? appPage.item
                : root.mode === "jobs" ? jobsPage.item
                : root.mode === "shortcuts" ? shortcutsPage.item : null
            width: side * 2 + ({ idle: Math.max(root.idleWidth, root.idleContentWidth), osd: 320, toast: 400, home: root.homeWidth, media: Math.max(400, root.idleContentWidth), launcher: root.launcherWidth, clipboard: 512, emoji: 440, wallpaper: 520, timer: 400, calculator: 360, usage: 560, tasks: 560, equalizer: 560, controls: root.controlsWidth,
                console: root.consoleW + root.consoleKick * (root.consoleWall ? 1 : 2), music: root.musicW + root.consoleKick * (root.musicWall ? 1 : 2), notes: root.notesW + root.consoleKick * (root.notesWall ? 1 : 2), calendar: root.calendarWidth, power: 404, prefspanel: 660, monitor: 136 + theme.spacing.lg * 2, wifi: 440, bluetooth: 440, battery: 440, sound: 440, app: 264, jobs: 320, shortcuts: 400 })[root.mode]
            height: root.mode === "console" ? root.consoleH + root.consoleKick : root.mode === "music" ? root.musicH + (root.prefsService.values.musicPlaylist ? root.consoleKick : 0) : root.mode === "notes" ? root.notesH + root.consoleKick : page ? page.implicitHeight + theme.spacing.lg * 2 : root.mode === "osd" ? 44 : root.barred ? theme.notch.flare * 2 : root.idleHeight
            // Every panel, the app menu included, morphs out of the idle pill with
            // the same OutBack overshoot, and collapses back into it the same way.
            Behavior on width {
                enabled: !root.snap && !root.consoleDragging && !root.musicDragging && !root.notesDragging && !root.homeDragging && !consoleBounce.running
                NumberAnimation { duration: theme.animation.morph; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
            }
            Behavior on height {
                enabled: !root.snap && !root.consoleDragging && !root.musicDragging && !root.notesDragging && !root.homeDragging && !consoleBounce.running
                NumberAnimation { duration: theme.animation.morph; easing.type: Easing.OutBack; easing.overshoot: 0.9 }
            }
            Keys.onEscapePressed: root.show("idle")

            HoverHandler {
                id: islandHover
                onPointChanged: if (hovered) { if (root.editing && !root.barred && root.mode === "idle") enterTimer.restart(); coverSpot.follow(); root.nearest = Qt.point((outside.width - window.width) / 2 + point.scenePosition.x, root.topInset + point.scenePosition.y) }
                onHoveredChanged: {
                    if (hovered) unpeekTimer.stop(); else { unpeekTimer.restart(); coverSpot.leave() }
                    if (hovered) { leaveTimer.stop(); enterTimer.restart() }
                    else { enterTimer.stop(); leaveTimer.restart() }
                }
            }

            NotchShape {
                id: notchShape
                visible: root.notched
                anchors.fill: parent
                inverted: false
                fillColor: theme.colors.notch
                flare: theme.notch.flare
                bottomRadius: root.mode === "idle" || root.mode === "osd" ? theme.radius.md : 28
            }
            // Island: a full pill when small, a rounded card when opened.
            Rectangle {
                id: surface
                visible: !root.notched
                anchors.fill: parent
                radius: Math.min(height / 2, 32)
                color: theme.colors.notch
            }

            Item {
                anchors.fill: parent
                anchors.leftMargin: island.side
                anchors.rightMargin: island.side
                clip: !root.launcherMenuOpen

                // Pill and home card. Left: controls. Right: launcher.
                // Scroll: workspaces on the pill, pages on the home card.
                MouseArea {
                    anchors.fill: parent
                    enabled: root.mode === "idle" || (root.view === "home" && !root.editing)
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: event => event.button === Qt.MiddleButton ? (root.prefs.values.consoleMiddleClick ? root.toggleConsole() : undefined)
                        : root.show(event.button === Qt.RightButton ? "launcher"
                        : !root.prefs.values.hoverOpen && root.view === "idle" ? "home" : "controls")
                    onWheel: event => {
                        const delta = event.angleDelta.y > 0 ? -1 : 1
                        if (root.view === "home") root.step(delta)
                        else workspaces.step(delta)
                    }
                }
                // Quick settings: a right-click anywhere on the panel opens
                // the app menu. Buttons only take left clicks, so a right-click
                // falls through to here; tray icons keep their own menus.
                MouseArea {
                    anchors.fill: parent
                    enabled: root.view === "controls"
                    acceptedButtons: Qt.RightButton
                    onClicked: root.show("launcher")
                }

                IdleView {
                    id: idleView
                    microphone: root.microphoneService
                    // Moving from a control on to the clock still expands.
                    onOverControlsChanged: if (!overControls && islandHover.hovered) enterTimer.restart()
                    onOverTrackChanged: if (overTrack) mediaTimer.restart()
                    onOverJobChanged: {
                        if (overJob) { leaveTimer.stop(); jobTimer.restart() }
                        else { jobTimer.stop(); if (!islandHover.hovered) leaveTimer.restart() }
                    }
                    workspaces: root.workspacesService
                    prefs: root.prefsService
                    player: root.player
                    pending: notifications.count
                    keeper: timekeeper
                    onTimerClicked: root.show("timer")
                    onJobsClicked: root.show("jobs")
                    consoles: root.consoleShown || (root.editing && root.prefs.values.consoleEnabled && root.prefs.values.consoleIcon)
                    consolesNow: root.consoleShown
                    editing: root.editing && !root.barred
                    ghost: carried
                    onEditTapped: root.editTapped()
                    onHandled: root.handled = Date.now()
                    consoleBusy: root.terminalService.busy > 0
                    onConsoleClicked: root.toggleConsole()
                    musics: root.musicShown || (root.editing && prefs.values.musicIcon)
                    musicsNow: root.musicShown
                    onMusicClicked: root.toggleMusic()
                    onMusicHeld: root.toggleMusic()
                    onSourceClicked: root.openSource()
                    enabled: root.mode === "idle"
                    width: parent.width
                    height: root.idleHeight
                    zoom: root.topScale
                    now: root.now
                    visible: opacity > 0 && !root.barred   // the bar has its own
                    opacity: root.mode === "idle" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
                }
                LevelBar {
                    anchors.fill: parent
                    anchors.leftMargin: theme.spacing.lg
                    anchors.rightMargin: theme.spacing.lg
                    interactive: false
                    code: root.osd === "brightness" ? "brightness_6" : audio.icon
                    value: root.osd === "brightness" ? brightness.value : audio.volume
                    visible: opacity > 0
                    opacity: root.mode === "osd" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: theme.animation.fast } }
                }
                LazyPage {
                    id: toastPage
                    width: 400 - theme.spacing.lg * 2
                    open: root.mode === "toast"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: ToastView { service: root.notificationService }
                }
                LazyPage {
                    id: homePage
                    width: root.homeWidth - theme.spacing.lg * 2
                    open: root.mode === "home"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: root.prefsService.values.homeModern ? modernHome : classicHome
                }
                ResizeEdges {
                    anchors.fill: parent
                    z: 3
                    visible: root.mode === "home" && root.editing && root.prefsService.values.homeModern && homePage.settle > 0.95
                    strip: 34; edge: root.consoleEdge
                    onDragStarted: {
                        homeDragSaved.stop()
                        root.dragFromW = root.homeDragW = root.homeWidth
                        root.dragFromH = root.homeDragH = root.homeHero
                        root.homeDragging = true
                    }
                    onDragged: (dw, dh) => {
                        root.homeDragW = root.consoleFit(root.dragFromW + dw, Math.min(root.homeLeastW, root.homeMost), root.homeMost)
                        root.homeDragH = root.consoleFit(root.dragFromH + dh, root.homeLeastH, root.homeTallest(root.homeDragW))
                    }
                    onDragEnded: { root.prefsService.values.homeSize = root.homeDragW + "x" + root.homeDragH; homeDragSaved.restart() }
                    onBigAsked: root.prefsService.values.homeSize = ""
                }
                Component {
                    id: modernHome
                    HomeView {
                        player: root.player
                        now: root.now
                        workspaces: root.workspacesService
                        prefs: root.prefsService
                        weather: weatherData
                        keeper: timekeeper
                        open: root.mode === "home"
                        stats: root.statsService
                        consoleRuns: root.consoleRunning
                        musicRuns: root.musicRunning
                        equalizerOn: root.prefsService.values.equalizer
                        meetings: root.microphoneService.meetings
                        hero: root.homeHero
                        editing: root.editing
                        onEditToggled: root.prefs.editing = !root.prefs.editing
                        onPageRequested: page => root.fromHome(page)
                    }
                }
                Component {
                    id: classicHome
                    HomeClassicView {
                        player: root.player
                        now: root.now
                        workspaces: root.workspacesService
                        prefs: root.prefsService
                        weather: weatherData
                        keeper: timekeeper
                        meetings: root.microphoneService.meetings
                        onWideChanged: root.homeWide = wide
                        Component.onCompleted: root.homeWide = wide
                        editing: root.editing
                        onEditToggled: root.prefs.editing = !root.prefs.editing
                        onPageRequested: page => root.show(page)
                    }
                }
                LazyPage {
                    id: mediaPage
                    width: Math.max(400, root.idleContentWidth) - theme.spacing.lg * 2
                    open: root.mode === "media"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: MediaView { player: root.player; onSourceClicked: root.openSource(root.anchorX); onMusicHeld: root.toggleMusic(root.anchorX) }
                }
                LazyPage {
                    id: controlsPage
                    width: root.controlsWidth - theme.spacing.lg * 2
                    open: root.mode === "controls"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: root.pixelControls ? pixelControlsView : defaultControlsView
                }
                Component {
                    id: pixelControlsView
                    PixelControlsView {
                        audio: root.audioService
                        microphone: root.microphoneService
                        stats: root.statsService
                        keeper: timekeeper
                        equalizer: root.equalizerService
                        player: root.playerService
                        notifications: root.notificationService
                        prefs: root.prefsService
                        weather: weatherData
                        onPageRequested: page => page === "screenshot" ? root.takeScreenshot() : root.show(page)
                        onDismissed: root.show("idle")
                        onReplyRequested: n => { root.show("idle"); root.notificationService.reply(n) }
                    }
                }
                Component {
                    id: defaultControlsView
                    ControlsView {
                        stats: root.statsService
                        audio: root.audioService
                        brightness: root.brightnessService
                        notifications: root.notificationService
                        awake: root.keepAwakeProcess
                        prefs: root.prefsService
                        weather: weatherData
                        now: root.now
                        onPageRequested: page => page === "screenshot" ? root.takeScreenshot() : root.show(page)
                        onDismissed: root.show("idle")
                        onReplyRequested: n => { root.show("idle"); root.notificationService.reply(n) }
                    }
                }
                LazyPage {
                    id: launcherPage
                    width: root.launcherWidth - theme.spacing.lg * 2
                    open: root.mode === "launcher"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: LauncherView {
                        stats: root.statsService
                        prefs: root.prefsService
                        floatingMenus: true
                        // The same folders as the dock's app menu: Add to Folder,
                        // folder pages and Create Folder all share one list.
                        folderSupport: true
                        surfaceWidth: window.width
                        surfaceHeight: window.height
                        onDismissed: root.show("idle")
                        // The same way as the dock's Edit… and the shortcut: the
                        // Modern panel when Modern settings is on, else the window.
                        onSettingsRequested: root.toggle("settings")
                    }
                }
                // Keep a wide or tall app menu inside the screen.
                Binding {
                    target: root.launcherItem
                    property: "maxHeight"
                    value: root.shownScreen
                        ? root.shownScreen.height - 48
                          - (root.barred && !root.away ? root.idleHeight : root.topGap)
                          - theme.spacing.lg * 2
                        : 0
                    when: root.launcherItem !== null
                }
                Binding {
                    target: root.launcherItem
                    property: "maxWidth"
                    value: root.shownScreen ? root.shownScreen.width - 48 : 0
                    when: root.launcherItem !== null
                }
                LazyPage {
                    id: prefsPage
                    width: 660 - theme.spacing.lg * 2
                    open: root.mode === "prefspanel"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: SettingsNotchView {
                        prefs: root.prefsService
                        notifications: root.notificationService
                        weather: weatherData
                        meetings: root.microphoneService.meetings
                        panelOpen: root.mode === "prefspanel"
                        onDismissed: root.show("idle")
                    }
                }
                LazyPage {
                    id: appPage
                    width: 264 - theme.spacing.lg * 2
                    open: root.mode === "app"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: AppMenuView {
                        apps: root.activeAppService
                        onDismissed: root.show("idle")
                    }
                }
                LazyPage {
                    id: shortcutsPage
                    width: 400 - theme.spacing.lg * 2
                    open: root.mode === "shortcuts"
                    sourceComponent: ShortcutsView {}
                }
                LazyPage {
                    id: jobsPage
                    width: 320 - theme.spacing.lg * 2
                    open: root.mode === "jobs"
                    sourceComponent: JobsView {
                        activity: root.microphoneService.activity
                        apps: root.activeAppService
                        onDismissed: root.show("idle")
                    }
                }
                // These are built when opened and freed after, to save memory.
                LazyPage {
                    id: clipboardPage
                    width: 512 - theme.spacing.lg * 2
                    open: root.mode === "clipboard"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    cache: false
                    sourceComponent: ClipboardView {
                        clipboard: root.clipboardService
                        now: root.now
                        onDismissed: root.show("idle")
                    }
                }
                LazyPage {
                    id: emojiPage
                    width: 440 - theme.spacing.lg * 2
                    open: root.mode === "emoji"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    cache: false
                    sourceComponent: EmojiView {
                        prefs: root.prefsService
                        onDismissed: root.show("idle")
                    }
                }
                LazyPage {
                    id: wallpaperPage
                    width: 520 - theme.spacing.lg * 2
                    open: root.mode === "wallpaper"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    cache: false
                    sourceComponent: WallpaperView {
                        prefs: root.prefsService
                        onDismissed: root.show("idle")
                    }
                }
                LazyPage {
                    id: usagePage
                    width: 560 - theme.spacing.lg * 2
                    open: root.mode === "usage"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: UsageView {
                        prefs: root.prefsService
                        stats: root.statsService
                        open: root.mode === "usage"
                        onPageRequested: page => root.show(page)
                        onDismissed: root.show("idle")
                    }
                }
                LazyPage {
                    id: tasksPage
                    width: 560 - theme.spacing.lg * 2
                    open: root.mode === "tasks"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: TasksView {
                        prefs: root.prefsService
                        open: root.mode === "tasks"
                        onPageRequested: page => root.show(page)
                        onDismissed: root.show("idle")
                    }
                }
                LazyPage {
                    id: equalizerPage
                    width: 560 - theme.spacing.lg * 2
                    open: root.mode === "equalizer"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: EqualizerView {
                        prefs: root.prefsService
                        equalizer: root.equalizerService
                        open: root.mode === "equalizer"
                        onDismissed: root.show("idle")
                    }
                }
                LazyPage {
                    id: calculatorPage
                    width: 360 - theme.spacing.lg * 2
                    open: root.mode === "calculator"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: CalculatorView { onDismissed: root.show("idle") }
                }
                LazyPage {
                    id: timerPage
                    width: 400 - theme.spacing.lg * 2
                    open: root.mode === "timer"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    cache: false
                    sourceComponent: TimerView {
                        keeper: timekeeper
                        onDismissed: root.show("idle")
                    }
                }
                LazyPage {
                    id: monitorPage
                    width: 136
                    open: root.mode === "monitor"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: MonitorView { monitors: monitorService; name: root.monitorName }
                }
                LazyPage {
                    id: calendarPage
                    width: root.calendarWidth - theme.spacing.lg * 2
                    open: root.mode === "calendar"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    cache: false
                    sourceComponent: CalendarView {
                        now: root.now
                        prefs: root.prefsService
                        meetings: root.microphoneService.meetings
                        onDismissed: root.show("idle")
                    }
                }
                LazyPage {
                    id: powerPage
                    width: 404 - theme.spacing.lg * 2
                    open: root.mode === "power"
                    // A panel on its way out vanishes once another opens: never two at once.
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    cache: false
                    sourceComponent: PowerView {
                        updates: root.updatesService
                        onDismissed: root.show("idle")
                    }
                }
                LazyPage {
                    id: notesPage
                    readonly property bool settled: settle === 1 && !root.notesDragging && !consoleBounce.running
                    y: 0
                    width: root.notesW
                    height: root.notesH
                    // From the board to a note's own size, together with the frame.
                    Behavior on width { enabled: notesPage.settled; NumberAnimation { duration: theme.animation.morph; easing.type: Easing.OutCubic } }
                    Behavior on height { enabled: notesPage.settled; NumberAnimation { duration: theme.animation.morph; easing.type: Easing.OutCubic } }
                    open: root.mode === "notes"
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: NotesView {
                        notes: root.notesService
                        prefs: root.prefsService
                        open: root.mode === "notes"
                        edge: root.consoleEdge
                        wall: root.notesWall
                        onDismissed: root.show("idle")
                        onDragStarted: {
                            notesDragSaved.stop()
                            consoleBounce.complete()
                            root.dragWall = root.notesWall
                            if (root.dragWall) root.anchorX = root.dragWall < 0 ? 0 : root.roomX
                            root.dragFromW = root.notesDragW = root.notesW
                            root.dragFromH = root.notesDragH = root.notesH
                            root.notesDragging = true
                            root.notesBig = false
                        }
                        onDragged: (dw, dh) => {
                            const most = root.dragWall || !root.barred || root.anchorX < 0 ? root.consoleMaxW
                                : Math.min(root.consoleMaxW, 2 * Math.min(root.anchorX, root.roomX - root.anchorX))
                            root.notesDragW = root.consoleFit(root.dragFromW + dw, 400, most)
                            root.notesDragH = root.consoleFit(root.dragFromH + dh, 240, root.consoleMaxH)
                        }
                        onDragEnded: {
                            // This note's size, and what the next new one starts with.
                            if (root.notesService.current) root.notesService.change(root.notesService.open, { w: root.notesDragW, h: root.notesDragH })
                            root.prefsService.values.noteSize = root.notesDragW + "x" + root.notesDragH
                            notesDragSaved.restart()
                            if (!Motion.reduced) consoleBounce.restart()
                        }
                        onBigAsked: root.notesBig = !root.notesBig
                    }
                }
                LazyPage {
                    id: musicPage
                    y: 0
                    width: root.musicW
                    height: root.musicH
                    open: root.mode === "music"
                    visible: settle > 0 && (open || root.mode === "idle" || root.mode === "osd")
                    sourceComponent: MusicView {
                        player: root.playerService
                        equalizer: root.equalizerService
                        prefs: root.prefsService
                        open: root.mode === "music"
                        strip: root.consoleStrip
                        edge: root.consoleEdge
                        wall: root.musicWall
                        mainHeight: root.musicMain
                        eqHeight: root.musicEq
                        onHideAsked: root.show("idle")
                        onQuitAsked: { root.show("idle"); root.playerService.quit() }
                        onDragStarted: {
                            musicDragSaved.stop()
                            consoleBounce.complete()
                            root.dragWall = root.musicWall
                            if (root.dragWall) root.anchorX = root.dragWall < 0 ? 0 : root.roomX
                            root.dragFromW = root.musicDragW = root.musicW
                            root.dragFromH = root.musicDragL = root.musicList
                            root.musicDragging = true
                            root.musicBig = false
                        }
                        onDragged: (dw, dh) => {
                            const most = root.dragWall || !root.barred || root.anchorX < 0 ? root.consoleMaxW
                                : Math.min(root.consoleMaxW, 2 * Math.min(root.anchorX, root.roomX - root.anchorX))
                            root.musicDragW = root.consoleFit(root.dragFromW + dw, root.musicLeast, most)
                            root.musicDragL = root.consoleFit(root.dragFromH + dh, 186, root.musicMostList)
                        }
                        onDragEnded: {
                            root.prefsService.values.musicSize = root.musicDragW + "x" + root.musicDragL
                            musicDragSaved.restart()
                            if (!Motion.reduced) consoleBounce.restart()
                        }
                        onBigAsked: root.musicBig = !root.musicBig
                    }
                }
                // The console's frame. Its text is drawn by another window on top.
                Loader {
                    anchors.fill: parent
                    active: root.prefsService.values.consoleEnabled && (root.mode === "console" || opacity > 0)
                    visible: opacity > 0
                    enabled: root.mode === "console"
                    opacity: root.mode === "console" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: theme.animation.fast } }
                    sourceComponent: ConsoleView {
                        terminal: root.terminalService
                        prefs: root.prefsService
                        strip: root.consoleStrip
                        edge: root.consoleEdge
                        wall: root.consoleWall
                        onHideAsked: root.show("idle")
                        onMenuAsked: (id, x, y) => consoleMenu.show((outside.width - window.width) / 2 + x, root.topInset + y, id, false, false)
                        onDragStarted: {
                            dragSaved.stop()
                            consoleBounce.complete()
                            root.dragWall = root.consoleWall
                            // Opened under the pointer but pushed to an edge: it belongs there now.
                            if (root.dragWall) root.anchorX = root.dragWall < 0 ? 0 : root.roomX
                            root.dragFromW = root.dragW = root.consoleW
                            root.dragFromH = root.dragH = root.consoleH
                            root.consoleDragging = true
                            root.consoleBig = false
                        }
                        onDragged: (dw, dh) => {
                            // Hanging free, it grows until it meets the nearest screen edge.
                            const most = root.dragWall || !root.barred || root.anchorX < 0 ? root.consoleMaxW
                                : Math.min(root.consoleMaxW, 2 * Math.min(root.anchorX, root.roomX - root.anchorX))
                            root.dragW = root.consoleFit(root.dragFromW + dw, 480, most)
                            root.dragH = root.consoleFit(root.dragFromH + dh, 220, root.consoleMaxH)
                            root.sendPlace("clip")
                        }
                        onDragEnded: {
                            const v = root.prefsService.values
                            v.consoleWidth = Math.round(root.dragW / (root.consoleMaxW + 80) * 10000) / 100
                            v.consoleHeight = Math.round(root.dragH / (root.consoleMaxH + root.idleHeight + 60) * 10000) / 100
                            dragSaved.restart()
                            root.sendPlace("fit")
                            if (!Motion.reduced) consoleBounce.restart()
                        }
                        onBigAsked: { root.consoleBig = !root.consoleBig; root.sendPlace("jump") }
                    }
                }
                // On top of the pill and the cards that open by resting on it.
                KeyClicks {
                    anchors.fill: parent
                    z: 5
                    enabled: !root.barred && !root.editing && ["idle", "home", "media", "osd"].includes(root.mode)
                    prefs: root.prefsService
                    onAsked: page => root.keyClick(page, -1)
                }
                // A card opened by resting on the cover: a click where the cover
                // was still means the cover, until the pointer moves on.
                MouseArea {
                    id: coverSpot
                    property bool held: false
                    // On the screen, as the panel around it moves and grows.
                    property point at: Qt.point(0, 0)
                    x: at.x - island.x - width / 2
                    y: at.y - island.y - height / 2
                    function here() { return Qt.point(islandHover.point.scenePosition.x, islandHover.point.scenePosition.y) }
                    // Once clicked, the card does not come back until the pointer moves on.
                    property bool resting: false
                    function rest() { if (root.barred || !islandHover.hovered) return; at = here(); resting = true }
                    // The pill shrinking under a still pointer says it left for a moment.
                    function leave() { gone.restart() }
                    Timer { id: gone; interval: 700; onTriggered: if (!islandHover.hovered) coverSpot.resting = false }
                    function hold() { if (root.barred) return; at = here(); held = true }
                    function follow() {
                        if (!held && !resting) return
                        const p = here()
                        if (Math.abs(p.x - at.x) <= 12 && Math.abs(p.y - at.y) <= 12) return
                        held = false
                        if (resting) { resting = false; if (idleView.overTrack) mediaTimer.restart(); else enterTimer.restart() }
                    }
                    z: 4
                    width: 28; height: 28
                    enabled: held && (root.view === "media" || root.view === "home")
                    cursorShape: Qt.PointingHandCursor
                    pressAndHoldInterval: 400
                    onPressAndHold: root.toggleMusic()
                    onClicked: root.openSource()
                }
                // Loaded only while open, so scanning stops when they close.
                Loader {
                    id: soloPage
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: theme.spacing.lg
                    width: 440 - theme.spacing.lg * 2
                    active: root.solos.includes(root.view)
                    // The frame opens first, then what is inside rises into it.
                    transform: Translate { id: rise }
                    onLoaded: enter.restart()
                    sourceComponent: root.view === "wifi" ? wifiOnly : root.view === "bluetooth" ? bluetoothOnly
                        : root.view === "battery" ? batteryOnly : root.view === "sound" ? soundOnly : null
                }
                SequentialAnimation {
                    id: enter
                    PropertyAction { target: soloPage; property: "opacity"; value: 0 }
                    PropertyAction { target: rise; property: "y"; value: 18 }
                    PauseAnimation { duration: 90 }
                    ParallelAnimation {
                        NumberAnimation { target: soloPage; property: "opacity"; to: 1; duration: theme.animation.slow; easing.type: Easing.OutCubic }
                        NumberAnimation { target: rise; property: "y"; to: 0; duration: theme.animation.slow; easing.type: Easing.OutCubic }
                    }
                }
                Component { id: wifiOnly; WifiView { backable: false; onBack: root.show("idle"); onDismissed: root.show("idle") } }
                Component { id: bluetoothOnly; BluetoothView { backable: false; onDismissed: root.show("idle") } }
                Component { id: batteryOnly; BatteryView { backable: false } }
                Component { id: soundOnly; SoundView { audio: root.audioService; onBack: root.show("idle"); onPageRequested: page => root.toggle(page) } }
            }
        }
    }
}
