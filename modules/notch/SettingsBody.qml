pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import "../../ui"
import "../../ui/components"
import "../../ui/Shortcuts.js" as Shortcuts

// Everything in Settings: sections on the left, their options on the right.
// Shown in its own window (SettingsWindow) and, without the list of sections,
// inside the Modern settings panel that opens from the notch (SettingsNotchView),
// so both always offer the same settings.
Item {
    id: window
    // Inside the Modern panel: no list of sections and no big title; the
    // panel shows its own tiles, search and title.
    property bool embedded: false
    // How tall the options are, so the Modern panel can grow to fit them.
    readonly property real contentHeight: scroll.contentHeight
    function toTop() { scroll.contentY = 0 }
    readonly property real scrolled: scroll.contentY
    // Once the page has its height again.
    function scrollTo(y) { Qt.callLater(() => { scroll.contentY = Math.max(0, Math.min(y, scroll.contentHeight - scroll.height)) }) }
    // A short line under each section's tile in the Modern panels that follows the settings as they change.
    function tileStatus(title) {
        const v = prefs.values
        switch (title) {
        case "Look": return prefs.style.charAt(0).toUpperCase() + prefs.style.slice(1)
        case "Show or hide": return [v.clock, v.media, v.workspaces, v.notifications].filter(x => x).length + " of 4 shown"
        case "PC usage": return !v.monitor ? "Off" : [v.monitorCpu, v.monitorGpu, v.monitorRam, v.monitorDisk, v.monitorNetwork, v.monitorUptime].filter(x => x).length + " of 6 shown"
        case "Running apps": return v.tasksSort === "name" ? "Sorted by name" : v.tasksSort === "cpu" ? "Busiest first" : "Biggest first"
        case "Launcher": return v.launcherStyle === "modern" ? "Modern" : "Eidos"
        case "Quick settings": return v.quickStyle === "pixel" ? "Pixel style" : "Default"
        case "Console": return !v.consoleEnabled ? "Off" : v.consoleKeepOpen ? "Pinned" : "On"
        case "Dock": return !v.dockEnabled ? "Off"
            : ({ top: "Always on top", auto: "Auto hide", bottom: "Always on bottom", lift: "Hybrid", hybrid: "Hybrid bounce" })[v.dockVisibility] || "On"
        case "Alt + Tab": return v.altTab === "kde" ? "KDE's own" : v.altTab === "drop" ? "Drop down" : "Cards"
        case "Overview": return v.overview === "kde" ? "KDE's own" : "Eidos"
        case "Lock screen": return prefs.lockScreen === "island" ? "Island" : "Classic"
        case "Screenshots": return v.screenshotTool === "kde" ? "Spectacle" : "Eidos"
        case "Screen recording": return (v.recordSize === "screen" ? "Full size" : v.recordSize === "2160" ? "4K" : v.recordSize + "p") + ", " + v.recordFps + " fps"
        case "Equalizer": return v.equalizer ? "On" : "Off"
        case "Hover card": return v.homeModern ? "New design" : "Classic design"
        case "Music player": return v.musicEqualizer && v.musicPlaylist ? "Everything shown" : v.musicPlaylist ? "With playlist" : v.musicEqualizer ? "With equalizer" : "Small"
        case "Notifications": return v.notificationStay === "never" ? "Stay until closed" : "Close after " + v.notificationStay + " s"
        case "Notes": return v.notesKeepOpen ? "Pinned" : ({ plain: "Plain", lines: "Lined", dots: "Dotted", grid: "Squared" })[v.notesPaper] + " paper"
        case "Timer": return ({ "0": "Rings once", "60": "Rings 1 minute", "120": "Rings 2 minutes", "180": "Rings 3 minutes", "-1": "Rings until stopped" })[v.timerRing] || ""
        case "Sounds": return v.notificationSound ? "On" : "Muted"
        case "Mouse and windows": return v.autohide ? "Hides when idle" : "Always visible"
        case "Calendar": return v.calendarLink ? "Linked" : "No link yet"
        case "Weather": return v.weather ? (v.weatherCity || "No city yet") : "Off"
        case "Clipboard": return v.clipboardMemory ? "Memory only" : "Saved"
        case "Password box": return v.polkitBox ? "Eidos" : "KDE's"
        case "Backup": return v.lastBackup ? "Last " + Qt.formatDate(new Date(v.lastBackup), "d MMM") : "None yet"
        case "About": return "Eidos " + version
        }
        return ""
    }

    required property var prefs
    required property var notifications
    property var weather: null
    property var meetings: null
    signal dismissed()
    readonly property bool focused: stage.Window.active
    property int page: 0

    Theme { id: theme; host: window }

    readonly property var sounds: [
        { file: "notification", label: "Lo-fi" },
        { file: "glass", label: "Glass" },
        { file: "pop", label: "Pop" },
        { file: "marimba", label: "Marimba" },
        { file: "chime", label: "Chime" }
    ]
    readonly property var shutters: [
        { file: "shutter", label: "Soft click" },
        { file: "camera", label: "Camera" },
        { file: "lofi-tape", label: "Lo-fi tape" },
        { file: "lofi-keys", label: "Lo-fi keys" },
        { file: "lofi-vinyl", label: "Lo-fi vinyl" },
        { file: "lofi-drop", label: "Lo-fi drop" }
    ]

    readonly property var backgrounds: [
        { value: "#000000", label: "Black" },
        { value: "#141417", label: "Graphite" },
        { value: "#0D1526", label: "Navy" },
        { value: "#0B1C17", label: "Forest" },
        { value: "#1B1024", label: "Plum" },
        { value: "#220E14", label: "Wine" },
        { value: "wallpaper", label: "Accent" },
        { value: "custom", label: "Custom" }
    ]
    // The time the lock screen pictures show: 14:41, in the chosen clock style.
    readonly property var sampleTime: Qt.formatTime(new Date(2026, 0, 1, 14, 41), prefs.values.clock24 ? "HH:mm" : "hh:mm ap").split(" ")[0].split(":")
    readonly property bool customBackground: !backgrounds.some(b => b.value === prefs.values.background)
    function pickBackground(value) {
        if (value === "custom") prefs.pickColour("background", "Choose a background colour", Accent.background)
        else prefs.values.background = value
    }
    // Card colours: the automatic shade first, then the background presets.
    readonly property var cardColours: [{ value: "", label: "Default" }].concat(backgrounds)
    readonly property bool customCard: !cardColours.some(b => b.value === String(prefs.values.cardColor || ""))
    function pickCard(value) {
        if (value === "custom") prefs.pickColour("cardColor", "Choose a card colour", theme.colors.card)
        else prefs.values.cardColor = value
    }

    // The colours offered for the dock's running indicator. Empty means the
    // theme colour, which is the accent for the focused app.
    readonly property var dotColours: [
        { value: "", label: "Theme" },
        { value: "#FFFFFF", label: "White" },
        { value: "#000000", label: "Black" },
        { value: "#E5484D", label: "Red" },
        { value: "#F5D90A", label: "Yellow" },
        { value: "#30A46C", label: "Green" },
        { value: "#3E63DD", label: "Blue" },
        { value: "custom", label: "Custom" }
    ]
    readonly property bool customDotColour: {
        const v = String(prefs.values.dockDotColor || "")
        return v.length > 0 && !dotColours.some(c => c.value === v)
    }
    function pickDotColour(value) {
        if (value === "custom") prefs.pickColour("dockDotColor", "Choose a running indicator colour", Accent.color)
        else prefs.values.dockDotColor = value
    }
    // Same picker for the three dock-title colours; target names the pref.
    function pickTitleColour(target, value) {
        if (value === "custom") prefs.pickColour(target, "Choose a dock title colour", Accent.color)
        else prefs.values[target] = value
    }

    // needs: switches that must be on. style: only shown for that style.
    // pixel: only for Pixel quick settings. unlessIn: hidden while that setting puts it in quick settings.
    // offBar: hidden while the bar already shows the meters.
    HomeButtons { id: everything; prefs: window.prefs }
    readonly property var clockMenu: [["home", "Main hover panel", "schedule"]].concat(everything.catalog.map(b => [b.id, b.full ?? b.name, b.icon]), [["none", "Nothing", "close"]])
    readonly property var pages: [
        { title: "Look", icon: "brightness_6", about: "Choose how the top of your screen looks.", options: [
            { key: "barSpread", icon: "monitor", label: "Use the whole width of the bar", hint: "Off puts everything together in the middle", style: "bar" },
            { key: "groupLines", icon: "drag_indicator", label: "Lines between groups", hint: "A faint line between the music, clock, icons and microphone. Off leaves only space" },
            { key: "slimBars", icon: "monitor", label: "Slim bar on other monitors", hint: "Shows the app, date and brightness on a second screen. Off leaves it bare" },
            { key: "corners", icon: "crop", label: "Round screen corners", hint: "Makes the corners of the screen curved" },
            { key: "cornersTopOnly", icon: "window", label: "Top round screen (Bar only)", hint: "Rounds the top corners only. No rounded corners at the bottom of the screen" },
            // Three ways to show settings, all with the same sections (this file):
            // Modern, Pixel, or with both off this window.
            { key: "modernSettings", icon: "settings", label: "Modern settings", hint: "Opens settings out of the notch. Both this and Pixel off opens a window" },
            { key: "pixelSettings", icon: "balanced", label: "Pixel settings", hint: "Opens settings inside Pixel quick settings, as tiles. Needs Pixel style quick settings" },
            { key: "minimizeBottom", icon: "download", label: "Minimize to the bottom", hint: "Windows shrink into the bottom centre of the screen. Both off uses KDE's own" },
            { key: "minimizeTop", icon: "arrow_upward", label: "Minimize to the top", hint: "Windows shrink into the top centre of the screen. Both off uses KDE's own" },
            { key: "reduceMotion", icon: "timer", label: "Reduce motion", hint: "Panels and buttons move the plain, older way" },
            { key: "wallpaperAccent", icon: "brightness_6", label: "Match colours to your wallpaper", hint: "Off uses the colour set in KDE" },
            { key: "pinsAtSide", icon: "keep", label: "Favourite apps beside the app menu", hint: "Off puts them above the list of apps" } ] },
        { title: "Show or hide", icon: "visibility", about: "Pick what you want to see at the top.", options: [
            { key: "media", icon: "music_note", label: "Music and video player", hint: "Shows what is playing. Hold its cover to open the Eidos music player" },
            { key: "mediaTitle", icon: "notes", label: "Name of the song or video", needs: ["media"] },
            { key: "mediaButtons", icon: "play_arrow", label: "Previous, play and next buttons", needs: ["media"] },
            { key: "clock", icon: "schedule", label: "Clock" },
            { key: "clock24", icon: "schedule", label: "24-hour clock", hint: "Shows 14:30 instead of 2:30 PM", needs: ["clock"] },
            { key: "workspaces", icon: "apps", label: "Desktop dots", hint: "One dot for each virtual desktop. Click to switch" },
            { key: "liveActivities", icon: "download", label: "Downloads and long commands", hint: "Progress, then Done or Failed" },
            { key: "privacyDots", icon: "visibility", label: "Camera and screen sharing dots", hint: "Shows which app is using them" },
            { key: "notifications", icon: "notifications", label: "Notifications", hint: "How many are waiting, and the list of them" },
            { key: "notificationsAside", icon: "notifications", label: "Notifications beside quick settings", hint: "Off puts them under the buttons", needs: ["notifications"] },
            // On the bar itself. (Processor, network and the rest have a page of their own: PC usage.)
            // (Networks, Bluetooth, sound and battery: click them in the bar picture above.)
            { key: "barNotifications", icon: "notifications", label: "Notification bell on the bar", hint: "How many are waiting", style: "bar", needs: ["notifications"] }
            ] },
        // `under`: a detail of the switch named there, shown on the bar while that one is on.
        { title: "PC usage", icon: "monitoring", about: "How busy your processor, graphics card, memory, disk and network are. Turn one on to choose what it shows on the bar.", options: [
            { key: "monitor", icon: "monitoring", label: "Show PC usage", hint: "Off hides it everywhere" },
            { key: "monitorBar", icon: "monitor", label: "On the top bar", hint: "Always in view, so the menus leave it out", needs: ["monitor"], style: "bar" },
            { key: "monitorCpu", icon: "memory", label: "Processor", hint: "How busy it is, and its temperature", needs: ["monitor"] },
            { key: "monitorCpuUse", icon: "monitoring", label: "How busy it is", under: "monitorCpu" },
            { key: "monitorCpuTemp", icon: "thermostat", label: "Temperature", under: "monitorCpu" },
            { key: "monitorCpuSpeed", icon: "speed", label: "Clock speed", hint: "The fastest core, in GHz", under: "monitorCpu" },
            { key: "monitorGpu", icon: "graphics", label: "Graphics card", hint: "NVIDIA or AMD", needs: ["monitor"] },
            { key: "monitorGpuUse", icon: "monitoring", label: "How busy it is", under: "monitorGpu" },
            { key: "monitorGpuTemp", icon: "thermostat", label: "Temperature", under: "monitorGpu" },
            { key: "monitorGpuMemory", icon: "ram", label: "Video memory", hint: "How much is in use", under: "monitorGpu" },
            { key: "monitorGpuPower", icon: "bolt", label: "Power", hint: "In watts", under: "monitorGpu" },
            { key: "monitorGpuFan", icon: "fan", label: "Fan speed", hint: "Many cards stop their fans when cool", under: "monitorGpu" },
            { key: "monitorGpuSpeed", icon: "speed", label: "Clock speed", hint: "In GHz", under: "monitorGpu" },
            { key: "monitorRam", icon: "ram", label: "Memory", hint: "How full it is", needs: ["monitor"] },
            { key: "monitorRamUse", icon: "monitoring", label: "How full it is", hint: "In percent", under: "monitorRam" },
            { key: "monitorRamSize", icon: "ram", label: "Amount in use", hint: "In GB", under: "monitorRam" },
            { key: "monitorRamTemp", icon: "thermostat", label: "Temperature", hint: "Newer memory only", under: "monitorRam" },
            { key: "monitorRamSwap", icon: "swap_vert", label: "Swap", hint: "Used when memory runs out", under: "monitorRam" },
            { key: "monitorDisk", icon: "hard_drive", label: "Disk", hint: "The drive your system is on", needs: ["monitor"] },
            { key: "monitorDiskFree", icon: "storage", label: "Free space", under: "monitorDisk" },
            { key: "monitorDiskUse", icon: "monitoring", label: "How full it is", hint: "In percent", under: "monitorDisk" },
            { key: "monitorDiskTemp", icon: "thermostat", label: "Temperature", under: "monitorDisk" },
            { key: "monitorDiskSpeed", icon: "swap_vert", label: "Reading and writing", hint: "R and W, how fast right now", under: "monitorDisk" },
            { key: "monitorNetwork", icon: "wifi", label: "Network speed", hint: "Download and upload", needs: ["monitor"] },
            { key: "monitorNetDown", icon: "download", label: "Download", under: "monitorNetwork" },
            { key: "monitorNetUp", icon: "arrow_upward", label: "Upload", under: "monitorNetwork" },
            { key: "monitorUptime", icon: "schedule", label: "Time since start", hint: "How long the PC has been on", needs: ["monitor"] },
            { key: "monitorLabels", icon: "label", label: "Names", hint: "Before each group", choices: [["words", "Words"], ["icons", "Icons"], ["none", "None"]], needs: ["monitor"], onBar: true },
            { key: "usageIn", icon: "dashboard", label: "Opens in", hint: "When you click the readings", choices: [["panel", "Own panel"], ["quick", "Quick settings"]], pixel: true, needs: ["monitor"], onBar: true },
            { key: "usageFrom", unlessIn: "usageIn", icon: "window", label: "Opens from", hint: "Mouse opens it where you click the bar", choices: [["mouse", "Mouse"], ["left", "Left"], ["middle", "Middle"], ["right", "Right"]], needs: ["monitor"], onBar: true },
            { key: "monitorEvery", icon: "update", label: "Update every", hint: "In seconds", choices: [["1", "1"], ["2", "2"], ["5", "5"], ["10", "10"]], needs: ["monitor"] },
            { key: "monitorFahrenheit", icon: "thermostat", label: "Temperatures in Fahrenheit", needs: ["monitor"] },
            { key: "monitorWarn", icon: "warning", label: "Turn red as a warning", hint: "When something is too hot or nearly full", needs: ["monitor"] },
            { key: "monitorControls", icon: "settings", label: "In quick settings", hint: "The panel with Wi-Fi and volume", offBar: true, needs: ["monitor"] },
            { key: "monitorLauncher", icon: "apps", label: "In the app menu", offBar: true, needs: ["monitor"] },
            { key: "monitorAtBottom", icon: "arrow_upward", label: "At the bottom of the app menu", offBar: true, hint: "Off puts it at the side", needs: ["monitor", "monitorLauncher"] } ] },
        { title: "Running apps", icon: "dashboard", about: "The apps that are open, how much each one uses, and a way to close them. Open it with Ctrl + Shift + Esc, or by right clicking the PC readings on the bar.", options: [
            { key: "tasksConfirm", icon: "feedback", label: "Ask before quitting", hint: "Off closes an app at the first click. Anything not saved in it is lost" },
            { key: "tasksSort", icon: "sort", label: "Sort by", hint: "Clicking a column's name does the same", choices: [["name", "Name"], ["cpu", "CPU"], ["memory", "Memory"]] },
            { key: "tasksIn", icon: "dashboard", label: "Opens in", hint: "From the shortcut or a right click", choices: [["panel", "Own panel"], ["quick", "Quick settings"]], pixel: true },
            { key: "tasksFrom", unlessIn: "tasksIn", icon: "window", label: "Opens from", hint: "Mouse opens it where you click the bar", style: "bar", choices: [["mouse", "Mouse"], ["left", "Left"], ["middle", "Middle"], ["right", "Right"]] },
            { key: "tasksServices", icon: "info", label: "Mention background processes", hint: "How many there are and the memory they use" } ] },
        { title: "Launcher", icon: "apps", about: "The app menu that opens from the top of your screen.", options: [] },
        { title: "Hover card", icon: "schedule", about: "What opens when the mouse rests on the clock. On a blank spot a left click opens quick settings, a right click the app menu. The dot under AM or PM is edit mode: there you can also size the card by its edges, and move, hide and size its buttons.", options: [
            { key: "homeModern", icon: "star", label: "New design", hint: "Off brings back the small, plain card" },
            { key: "homeSide", icon: "dashboard", label: "Beside the clock", hint: "Mix shows the week's weather while nothing plays. Weather has to be on, on its own page", choices: [["music", "Music"], ["auto", "Mix"], ["weather", "Weather"], ["none", "Nothing"]], needs: ["homeModern"] },
            { key: "homeRecord", icon: "album", label: "Turning record", hint: "It slides out of the cover while music plays", needs: ["homeModern"] },
            { key: "homeGlow", icon: "palette", label: "Colour from the cover", hint: "Its colours glow behind the song", needs: ["homeModern"] },
            { key: "homeRows", icon: "notes", label: "Rows of buttons", hint: "Automatic makes two with more than 12", choices: [["auto", "Automatic"], ["1", "One"], ["2", "Two"]], needs: ["homeModern"] },
            { key: "homeDots", icon: "more_horiz", label: "Page dots", hint: "Under the buttons, when they take more than one page", needs: ["homeModern"] },
            { key: "homeNames", icon: "text_fields", label: "Names under the buttons", needs: ["homeModern"] },
            { key: "hoverOpen", icon: "mouse", label: "Open when the mouse rests on it", hint: "Off opens it with a click. Also for the music and app cards" },
            { key: "musicHover", icon: "music_note", label: "When the mouse rests on the song", hint: "The small music card, this card, or nothing", choices: [["music", "Music card"], ["home", "This card"], ["none", "Nothing"]], needs: ["hoverOpen"] },
            { key: "homeDelay", icon: "timer", label: "Opens after", hint: "How long the mouse has to rest on the clock", choices: [["120", "At once"], ["400", "Short wait"], ["800", "Long wait"]], needs: ["hoverOpen"] } ] },
        { title: "Quick settings", icon: "balanced", about: "The panel with Wi-Fi and volume, opened from the top or with Windows + N. In Pixel style, the pencil under the tiles adds, removes and arranges them.", options: [
            { key: "activeAppNames", icon: "text_fields", label: "Names of the active apps", hint: "Off shows only their icons, bigger. Point at one for its name, right click for its menu", pixel: true } ] },
        { title: "Console", icon: "terminal", about: "A terminal that opens out of the notch. Clicking elsewhere hides it and what runs in it carries on; its × ends it. Needs the qmltermwidget package.", options: [
            { key: "consoleEnabled", icon: "terminal", label: "Use the console", hint: "Off hides it everywhere" },
            { key: "consoleMiddleClick", icon: "mouse", label: "Middle click to open", hint: "On an empty part of the bar or notch. Windows + Enter works too", needs: ["consoleEnabled"] },
            { key: "consoleFrom", icon: "window", label: "Opens from", hint: "Mouse opens it where you click the bar", style: "bar", choices: [["mouse", "Mouse"], ["left", "Left"], ["middle", "Middle"], ["right", "Right"]], needs: ["consoleEnabled"] },
            { key: "consoleKeepOpen", icon: "keep", label: "Keep it open", hint: "Even when I click elsewhere or the mouse leaves. The same as the pin on the console", needs: ["consoleEnabled"] },
            { key: "consoleIcon", icon: "visibility", label: "Show an icon", hint: "Only while a console is running. A green dot means it is busy", needs: ["consoleEnabled"] },
            { key: "consoleIconSide", icon: "swap_horiz", label: "Icon position", hint: "Middle is beside the clock", choices: [["left", "Left"], ["middle", "Middle"], ["right", "Right"]], needs: ["consoleEnabled", "consoleIcon"] },
            { key: "consoleNotify", icon: "notifications", label: "Tell me when a long command finishes", hint: "Over 30 seconds, while the console is hidden", needs: ["consoleEnabled"] },
            { key: "consoleCopySelect", icon: "copy", label: "Copy when I select text", hint: "Off uses Ctrl + Shift + C", needs: ["consoleEnabled"] },
            { key: "consolePasteMiddle", icon: "content_paste", label: "Middle click pastes", hint: "Inside the console, the text selected last", needs: ["consoleEnabled"] },
            { key: "consoleWarnPaste", icon: "feedback", label: "Ask before pasting several lines", hint: "With Ctrl + Shift + V, when they would run straight away", needs: ["consoleEnabled"] },
            { key: "consoleWelcome", icon: "info", label: "Welcome screen", hint: "Eidos, your distribution's logo and this computer, in every new tab. Off shows your shell's own greeting", needs: ["consoleEnabled"] },
            { key: "consoleBlink", icon: "text_fields", label: "Blinking cursor", needs: ["consoleEnabled"] } ] },
        { title: "Dock", icon: "dash", about: "The rewritten dock: modes, launch zones, background, size and what sits on it.", options: [] },
        { title: "Alt + Tab", icon: "keyboard", about: "What you see while switching windows with Alt + Tab.", options: [] },
        { title: "Overview", icon: "window", about: "What opens when you push the mouse into the top left corner of the screen, or press Windows + W.", options: [] },
        { title: "Lock screen", icon: "lock", about: "What you see while your screen is locked. A change shows the next time you lock.", options: [] },
        { title: "Screenshots", icon: "crop", about: "What opens when you press Print Screen or Windows + Shift + S. Once you have chosen an area, the buttons under it blur, pixelate, highlight or cover parts of it.", soundKey: "shutterSound", options: [
            { key: "screenshotSound", icon: "volume_up", label: "Play a sound when you capture", hint: "Click a sound below to choose it", eidosOnly: true } ] },
        { title: "Screen recording", icon: "record", about: "Videos of your screen. The same shortcut starts and stops one. Needs gpu-screen-recorder, and Eidos as the screenshot tool.", options: [
            { key: "recordSize", icon: "aspect_ratio", label: "Size", hint: "Never bigger than the screen", eidosOnly: true, choices: [["screen", "Full"], ["2160", "4K"], ["1440", "1440p"], ["1080", "1080p"], ["720", "720p"]] },
            { key: "recordQuality", icon: "high_quality", label: "Quality", hint: "Higher makes bigger files", eidosOnly: true, choices: [["medium", "Medium"], ["high", "High"], ["very_high", "Higher"], ["ultra", "Best"]] },
            { key: "recordFps", icon: "speed", label: "Pictures per second", hint: "60 or more for games", eidosOnly: true, choices: [["30", "30"], ["60", "60"], ["120", "120"]] },
            { key: "recordSound", icon: "volume_up", label: "Computer's sound", hint: "What you hear while recording", eidosOnly: true },
            { key: "recordMic", icon: "mic", label: "Microphone", hint: "Your voice too", eidosOnly: true },
            { key: "recordCursor", icon: "mouse", label: "Show the mouse pointer", eidosOnly: true } ] },
        { title: "Equalizer", icon: "equalizer", about: "Shapes everything you hear: more bass, clearer voices, or your own mix. The presets and sliders are in the panel, opened from Sound or its Pixel tile. Surround sound is mixed down to two speakers while it is on.", options: [
            { key: "equalizer", icon: "equalizer", label: "Use the equalizer", hint: "Off leaves the sound untouched" },
            { key: "equalizerSparks", icon: "bolt", label: "Electricity", hint: "When you choose a preset. Reduce motion turns it off too" },
            { key: "equalizerIn", icon: "dashboard", label: "Opens in", choices: [["panel", "Own panel"], ["quick", "Quick settings"]], pixel: true },
            { key: "equalizerFrom", unlessIn: "equalizerIn", icon: "window", label: "Opens from", hint: "Mouse opens it where you click the bar", style: "bar", choices: [["mouse", "Mouse"], ["left", "Left"], ["middle", "Middle"], ["right", "Right"]] } ] },
        { title: "Music player", icon: "album", about: "Plays the music on your computer, and web radio. To open it, press and hold the cover or music icon at the top of the screen, or use its Pixel tile or shortcut. Clicking elsewhere hides it and the music goes on; its × ends it. Drag its edges to size it. Its equalizer changes only what it plays. The controls for Spotify, browsers and other players stay as they are. Needs mpv, and ffmpeg for song names and covers.", options: [
            { key: "musicEqualizer", icon: "equalizer", label: "Show its equalizer", hint: "The same as the button on the player" },
            { key: "musicPlaylist", icon: "queue_music", label: "Show the playlist", hint: "The same as the button on the player" },
            { key: "musicSpectrum", icon: "monitoring", label: "Spectrum analyzer", hint: "Squares that rise and fall with the music. Needs cava. Reduce motion turns it off too" },
            { key: "musicGlow", icon: "palette", label: "Colour from the cover", hint: "Its colours glow behind the song that plays" },
            { key: "musicKeepOpen", icon: "keep", label: "Keep it open", hint: "Even when I click elsewhere or the mouse leaves. The same as the pin on the player. Handy for dropping files on it" },
            { key: "musicIcon", icon: "visibility", label: "Show an icon", hint: "Only while the player is running" },
            { key: "musicIconSide", icon: "swap_horiz", label: "Icon position", hint: "Middle is beside the clock", choices: [["left", "Left"], ["middle", "Middle"], ["right", "Right"]], needs: ["musicIcon"] },
            { key: "musicFrom", icon: "window", label: "Opens from", hint: "Mouse opens it where you click the bar", style: "bar", choices: [["mouse", "Mouse"], ["left", "Left"], ["middle", "Middle"], ["right", "Right"]] } ] },
        { title: "Notifications", icon: "notifications", about: "How new notifications pop up. Urgent ones always stay until you close them.", options: [
            { key: "notificationStay", icon: "timer", label: "Close after", hint: "In seconds. Resting the mouse on one keeps it open", choices: [["5", "5"], ["10", "10"], ["20", "20"], ["60", "60"], ["never", "Never"]] },
            { key: "notificationBeside", icon: "swap_horiz", label: "While a panel is open", hint: "Pops up beside it. Auto picks the side with more room", choices: [["auto", "Auto"], ["left", "Left"], ["right", "Right"], ["off", "Off"]] },
            { key: "notificationShape", icon: "rectangle", label: "Shape beside a panel", hint: "Notch hangs from the top, Island floats. Auto matches your top bar style", choices: [["auto", "Auto"], ["notch", "Notch"], ["island", "Island"]] } ] },
        { title: "Sounds", icon: "volume_up", soundKey: "sound", about: "The sound a new notification makes.", options: [
            { key: "notificationSound", icon: "volume_up", label: "Play a sound for notifications", hint: "Click a sound below to choose it" } ] },
        { title: "Notes", icon: "sticky_note_2", about: "A board of notes on coloured paper. Click one to write in it, and drag its edges to size it: each keeps its own size. They are saved as you type. Backups have them too, and putting one back never removes a note you wrote since. They are kept in ~/.local/share/eidos/notes.json", options: [
            { key: "notesPaper", icon: "notes", label: "Paper", hint: "For new notes. Each can be changed at its bottom right", choices: [["plain", "Plain"], ["lines", "Lines"], ["dots", "Dots"], ["grid", "Squares"]] },
            { key: "notesKeepOpen", icon: "keep", label: "Keep them open", hint: "Even when I click elsewhere or the mouse leaves. The same as the pin on the panel" },
            { key: "notesFrom", icon: "window", label: "Opens from", hint: "Mouse opens it where you click the bar", style: "bar", choices: [["mouse", "Mouse"], ["left", "Left"], ["middle", "Middle"], ["right", "Right"]] } ] },
        { title: "Timer", icon: "timer", about: "What happens when a timer is up. Stop turns the alarm off: in the timer panel, in the notification, or by clicking the ringing timer at the top of the screen.", options: [
            { key: "timerRing", icon: "notifications_active", label: "Keeps ringing for", choices: [["0", "Once"], ["60", "1 min"], ["120", "2 min"], ["180", "3 min"], ["-1", "Until I stop it"]] },
            { key: "timerVolume", icon: "volume_up", label: "Loudness", hint: "On top of your speaker volume", choices: [["0.35", "Soft"], ["0.7", "Medium"], ["1", "Loud"]] } ] },
        { title: "Mouse and windows", icon: "mouse", about: "How Eidos behaves with your mouse and windows.", options: [
            { key: "clockClick", icon: "schedule", label: "Click on the time and date (bar only)", hint: "What it opens. Click again to close it", menu: clockMenu },
            { key: "hoverOpen", icon: "mouse", label: "Open when the mouse rests on it", hint: "The clock and player open without a click" },
            { key: "autohide", icon: "visibility", label: "Hide when not in use", hint: "Push the mouse to the top edge to bring it back. Not for the bar" },
            { key: "reserveSpace", icon: "window", label: "Keep windows below the top", hint: "Big windows won't hide under it. Bar always does this" } ] },
        { title: "Weather", icon: "partly_cloudy_day", about: "The temperature in the Home card. Only the city name is sent, to Open-Meteo. Nothing is sent while this is off.", cityKey: "weatherCity", options: [
            { key: "weather", icon: "partly_cloudy_day", label: "Show the weather", hint: "In the Home card, beside the clock" },
            { key: "weatherFahrenheit", icon: "partly_cloudy_day", label: "Use Fahrenheit", hint: "Off shows Celsius" } ] },
        { title: "Calendar", icon: "calendar_month", about: "Shows your events in the calendar panel, and the next meeting 10 minutes before it starts, with a Join button. Paste the private iCal address of your calendar, or the path of an .ics file. It is read from where it points and nothing else is sent.", cityKey: "calendarLink", textIcon: "link", textHint: "https://…/basic.ics", secret: true, options: [
            { key: "calendarAgenda", icon: "schedule", label: "Show the day's agenda", hint: "Click a day in the calendar to see its events hour by hour", needs: ["calendarLink"] },
            { key: "calendarDots", icon: "calendar_month", label: "Mark days with events", hint: "Up to three dots under the day", needs: ["calendarLink"] } ] },
        { title: "Clipboard", icon: "content_paste", about: "The things you copied, shown with Windows + V. Kept for a day, pinned ones until you unpin them. Passwords from password managers are never kept.", options: [
            { key: "clipboardMemory", icon: "memory", label: "Keep unpinned items in memory only", hint: "Never saved to disk, and gone when you log out. Pinned items are always kept on disk. Switching moves what is there now" },
            { key: "clipboardClearOnLock", icon: "lock", label: "Clear when the screen locks", hint: "Unpinned items are removed. Pinned items stay" } ] },
        { title: "Password box", icon: "lock", about: "The box that asks for your password when a program needs more rights.", options: [
            { key: "polkitBox", icon: "lock", label: "Use the Eidos password box", hint: "Off gives you KDE's box back. If Eidos stops, KDE's box returns by itself" } ] },
        { title: "Keyboard shortcuts", icon: "keyboard", about: "Click a key combination to change it. Choose what a click with Ctrl, Shift or Alt opens, and add your own with a command.", options: [] },
        { title: "Backup", icon: "history", about: "Keep a copy of your settings, and put it back.", options: [] },
        { title: "About", icon: "person", about: "", options: [] }
    ]
    // install.sh writes the release it was installed from; running straight from
    // the project folder there is none.
    readonly property string version: versionFile.loaded ? versionFile.text().trim().replace(/^v/, "") : "development"
    FileView { id: versionFile; path: Quickshell.shellPath("version"); printErrors: false }
    readonly property string repository: "github.com/Appaxaap/Eidos"
    // The name the launcher greets, taken from whoever is signed in.
    readonly property string userName: {
        const name = String(Quickshell.env("USER") || "")
        return name.length > 0 ? name.charAt(0).toUpperCase() + name.slice(1) : "there"
    }
    // Every shortcut Eidos registers, with the keys it starts with.
    readonly property var shortcutDefaults: [
        ["launcher", "App menu", "Meta,Meta+Space"],
        ["controls", "Quick settings", "Meta+N"],
        ["settings", "These settings", "Meta+Shift+N"],
        ["power", "Shut down, restart, sleep", "Meta+X"],
        ["clipboard", "Things you copied", "Meta+V"],
        ["emoji", "Emoji", "Meta+."],
        ["wallpaper", "Wallpaper", "Meta+Shift+W"],
        ["stopwatch", "Timer and stopwatch", "Meta+Shift+T"],
        ["terminal", "Console", "Meta+Return"],
        ["tasks", "Running apps", "Ctrl+Shift+Escape"],
        ["usage", "PC usage", "Meta+Shift+U"],
        ["equalizer", "Equalizer", "Meta+Shift+E"],
        ["music", "Music player", "Meta+Shift+M"],
        ["notes", "Notes", "Meta+Shift+J"],
        ["screenshot", "Take a screenshot", "Print,Meta+Shift+S"],
        ["shotScreen", "Whole screen, copied and saved", "Meta+Shift+P"],
        ["shotArea", "Drag an area", "Meta+Shift+C"],
        ["shotWindow", "Active window", "Meta+Shift+O"],
        ["shotTimer", "In 5 seconds", "Meta+Shift+D"],
        ["shotRecord", "Record the screen", "Meta+Shift+V"],
        ["app1", "Open favourite app 1", "Meta+Alt+1"],
        ["app2", "Open favourite app 2", "Meta+Alt+2"],
        ["app3", "Open favourite app 3", "Meta+Alt+3"],
        ["app4", "Open favourite app 4", "Meta+Alt+4"],
        ["app5", "Open favourite app 5", "Meta+Alt+5"],
        ["app6", "Open favourite app 6", "Meta+Alt+6"],
        ["app7", "Open favourite app 7", "Meta+Alt+7"],
        ["app8", "Open favourite app 8", "Meta+Alt+8"]
    ]
    // The ones that also show on the page of what they open: the same keys, in two places.
    readonly property var pageShortcuts: ({ "Launcher": ["launcher"], "Quick settings": ["controls"], "Console": ["terminal"], "Running apps": ["tasks"], "PC usage": ["usage"],
        "Equalizer": ["equalizer"], "Timer": ["stopwatch"], "Notes": ["notes"], "Music player": ["music"], "Clipboard": ["clipboard"], "Screenshots": ["screenshot", "shotScreen", "shotArea", "shotWindow", "shotTimer"], "Screen recording": ["shotRecord"] })
    // The keys the user chose, "function|accel" pairs split by semicolons.
    function overrideMap() {
        const map = {}
        String(window.prefs.values.shortcutOverrides || "").split(";").forEach(pair => {
            const i = pair.indexOf("|")
            if (i > 0) map[pair.slice(0, i)] = pair.slice(i + 1)
        })
        return map
    }
    function accelOf(fn) {
        const map = window.overrideMap()
        if (map[fn] !== undefined) return map[fn]
        const row = window.shortcutDefaults.find(r => r[0] === fn)
        return row ? row[2] : ""
    }
    function writeOverrides(map) {
        window.prefs.values.shortcutOverrides = Object.keys(map).map(k => k + "|" + map[k]).join(";")
        window.applyShortcuts()
    }
    function setAccel(fn, accel) {
        const map = window.overrideMap()
        const row = window.shortcutDefaults.find(r => r[0] === fn)
        const defaults = row ? row[2].split(",").filter(a => a !== "") : []
        // Keys the user added before, kept so a new key adds to them.
        const extra = map[fn] === undefined ? []
            : map[fn].split(",").filter(a => a !== "" && defaults.indexOf(a) === -1)
        const keys = defaults.concat(extra)
        if (accel !== "" && keys.indexOf(accel) === -1) keys.push(accel)
        const merged = keys.join(",")
        if (merged === defaults.join(",")) delete map[fn]
        else map[fn] = merged
        window.writeOverrides(map)
    }
    function resetAccel(fn) {
        const map = window.overrideMap()
        delete map[fn]
        window.writeOverrides(map)
    }
    // Hands the keys to KDE, which is where they are actually registered.
    function applyShortcuts() {
        Quickshell.execDetached(["/usr/bin/python3", Quickshell.shellPath("scripts/install-shortcuts.py"),
            "--overrides", String(window.prefs.values.shortcutOverrides || ""),
            "--custom", String(window.prefs.values.customShortcuts || "")])
    }
    // Shortcuts the user made: "name|accel|command" entries, split by semicolons.
    property var customList: []
    function loadCustom() {
        window.customList = String(window.prefs.values.customShortcuts || "").split(";")
            .filter(e => e.length > 0).map(e => {
                const bits = e.split("|")
                return { name: bits[0] || "", accel: bits[1] || "", command: bits[2] || "" }
            })
    }
    function saveCustom() {
        window.prefs.values.customShortcuts = window.customList
            .filter(c => c.name !== "" || c.accel !== "" || c.command !== "")
            .map(c => c.name + "|" + c.accel + "|" + c.command).join(";")
        window.applyShortcuts()
    }
    function editCustom(index, field, value) {
        const list = window.customList.slice()
        if (!list[index]) return
        const item = Object.assign({}, list[index])
        item[field] = String(value).replace(/[;|]/g, "")
        list[index] = item
        window.customList = list
        window.saveCustom()
    }
    function addCustom() {
        const list = window.customList.slice()
        list.push({ name: "", accel: "", command: "" })
        window.customList = list
    }
    function removeCustom(index) {
        const list = window.customList.slice()
        list.splice(index, 1)
        window.customList = list
        window.saveCustom()
    }
    // Which shortcut is waiting for its new keys: a function id, or "custom:<index>".
    property string capturing: ""
    readonly property var keyNames: ({
        0x01000009: "Print", 0x20: "Space", 0x01000001: "Tab", 0x01000000: "Escape",
        0x01000004: "Return", 0x01000003: "Backspace", 0x01000007: "Delete",
        0x01000010: "Home", 0x01000011: "End", 0x01000016: "PageUp", 0x01000017: "PageDown",
        0x01000012: "Left", 0x01000013: "Up", 0x01000014: "Right", 0x01000015: "Down",
        0x01000006: "Insert", 0x01000008: "Pause", 0x01000035: "Menu",
        0x2A: "Asterisk", 0x2B: "Plus", 0x2D: "Minus", 0x2C: "Comma", 0x2E: "Period", 0x2F: "Slash",
        0x3B: "Semicolon", 0x27: "Quote", 0x5B: "BracketLeft", 0x5D: "BracketRight",
        0x5C: "Backslash", 0x60: "Grave", 0x3D: "Equal"
    })
    function accelFromEvent(e) {
        const k = e.key
        if (k === Qt.Key_Meta || k === Qt.Key_Shift || k === Qt.Key_Control || k === Qt.Key_Alt) return ""
        const mods = []
        if (e.modifiers & Qt.MetaModifier) mods.push("Meta")
        if (e.modifiers & Qt.ControlModifier) mods.push("Ctrl")
        if (e.modifiers & Qt.AltModifier) mods.push("Alt")
        if (e.modifiers & Qt.ShiftModifier) mods.push("Shift")
        if (e.modifiers & Qt.KeypadModifier) mods.push("Num")
        let name = ""
        if (k >= Qt.Key_A && k <= Qt.Key_Z) name = String.fromCharCode(k)
        else if (k >= Qt.Key_0 && k <= Qt.Key_9) name = String.fromCharCode(k)
        else if (k >= Qt.Key_F1 && k <= Qt.Key_F12) name = "F" + (k - Qt.Key_F1 + 1)
        else name = window.keyNames[k] || ""
        if (name === "") return ""
        return mods.concat([name]).join("+")
    }
    function finishCapture(accel) {
        const target = window.capturing
        window.capturing = ""
        if (target.indexOf("custom:") === 0) {
            const i = parseInt(target.slice(7))
            const list = window.customList.slice()
            if (list[i]) {
                list[i] = Object.assign({}, list[i], { accel: accel })
                window.customList = list
                window.saveCustom()
            }
            return
        }
        window.setAccel(target, accel)
    }
    Component.onCompleted: window.loadCustom()
    readonly property var current: pages[page]
    // The page that was asked for (Prefs.wantedPage), once; -1 when none was.
    function takeWanted() { const i = prefs.wantedPage === "" ? -1 : pages.findIndex(p => p.title === prefs.wantedPage); prefs.wantedPage = ""; return i }
    property string query: ""
    readonly property bool searching: query.trim() !== ""
    // Every switch whose name or hint contains the search words, from all pages.
    readonly property var matches: {
        const q = query.trim().toLowerCase()
        if (q === "") return []
        return pages.flatMap(p => p.options.map(o => Object.assign({ icon: p.icon }, o)))
            .filter(o => (o.label + " " + (o.hint || "")).toLowerCase().includes(q))
    }
    readonly property var shownOptions: searching ? matches : current.options

    // One shortcut: its name on the left, its keys on the right. Click the keys to change them.
    component ShortcutRow: Rectangle {
        id: row
        property string fn: ""
        property string label: ""
        property string accel: ""
        readonly property bool changed: window.overrideMap()[row.fn] !== undefined
        height: 34
        radius: 10
        color: rowMouse.containsMouse ? theme.colors.notchHover : "transparent"
        StyledText {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.right: resetPill.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: row.label
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.status
        }
        Rectangle {
            id: resetPill
            z: 2
            anchors.right: keyPill.left
            anchors.rightMargin: row.changed ? 6 : 0
            anchors.verticalCenter: parent.verticalCenter
            visible: row.changed
            width: row.changed ? resetText.implicitWidth + 18 : 0
            height: 26
            radius: 13
            color: resetMouse.containsMouse ? theme.colors.notchHover : "transparent"
            StyledText {
                id: resetText
                anchors.centerIn: parent
                text: "Reset"
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
            MouseArea {
                id: resetMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: window.resetAccel(row.fn)
            }
        }
        Rectangle {
            id: keyPill
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            width: keyText.implicitWidth + 22
            height: 26
            radius: 13
            color: theme.colors.notchRaised
            border.width: 1
            border.color: window.capturing === row.fn ? theme.colors.accent : "transparent"
            StyledText {
                id: keyText
                anchors.centerIn: parent
                text: row.accel === "" ? "Set keys" : row.accel.replace(/,/g, " or ")
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
        }
        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: window.capturing = row.fn
        }
    }

    // Catches the next key combination while a shortcut is being changed.
    Rectangle {
        id: catcher
        visible: window.capturing !== ""
        anchors.fill: parent
        color: "#99000000"
        radius: 22
        z: 100
        focus: visible
        onVisibleChanged: if (visible) forceActiveFocus()
        Keys.onPressed: event => {
            event.accepted = true
            if (event.key === Qt.Key_Escape) { window.capturing = ""; return }
            const accel = window.accelFromEvent(event)
            if (accel === "") return
            window.finishCapture(accel)
        }
        Rectangle {
            anchors.centerIn: parent
            width: catcherText.implicitWidth + 56
            height: 68
            radius: 20
            color: theme.colors.card
            StyledText {
                id: catcherText
                anchors.centerIn: parent
                text: "Press the keys you want, or Escape to cancel"
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.status
            }
        }
    }

    Item {
        id: stage
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: window.dismissed()
        Keys.onUpPressed: window.page = Math.max(0, window.page - 1)
        Keys.onDownPressed: window.page = Math.min(window.pages.length - 1, window.page + 1)

        Rectangle {
            id: sidebar
            visible: !window.embedded
            x: 12; y: 12
            width: 224
            height: parent.height - 24
            radius: 22
            color: theme.colors.card

            // The title and search stay put; the list of sections scrolls under them.
            Column {
                id: head
                x: 12
                y: 20
                width: parent.width - 24
                spacing: 2

                StyledText {
                    leftPadding: 14
                    text: "Eidos"
                    color: theme.colors.primaryText
                    font.pixelSize: 22
                    font.weight: Font.Bold
                }
                StyledText {
                    leftPadding: 14
                    bottomPadding: 10
                    text: "Settings"
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.caption
                }
                Rectangle {
                    width: parent.width
                    height: 38
                    radius: 19
                    color: theme.colors.notchRaised
                    Glyph { x: 12; anchors.verticalCenter: parent.verticalCenter; code: "search"; size: 18; color: theme.colors.secondaryText }
                    TextInput {
                        id: field
                        x: 38; width: parent.width - 52
                        anchors.verticalCenter: parent.verticalCenter
                        clip: true
                        color: theme.colors.primaryText
                        font.pixelSize: theme.typography.status
                        font.family: Fonts.text
                        selectionColor: theme.colors.accent
                        onTextChanged: window.query = text
                        Keys.onEscapePressed: { if (text !== "") text = ""; else window.dismissed() }
                        Keys.onDownPressed: stage.forceActiveFocus()
                        StyledText { visible: field.text === "" && !field.activeFocus; text: "Search settings"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
                    }
                }
                Item { width: 1; height: 8 }
            }
            Flickable {
                id: tabs
                x: 12
                flickDeceleration: 650
                maximumFlickVelocity: 12000
                FastWheel { flickable: tabs }
                anchors.top: head.bottom
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                width: parent.width - 24
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentHeight: tabList.height
                // Keeps the chosen section in view when the arrow keys move it.
                function reveal(i) {
                    const top = i * 40, bottom = top + 38
                    if (top < contentY) contentY = top
                    else if (bottom > contentY + height) contentY = bottom - height
                }
                Connections { target: window; function onPageChanged() { tabs.reveal(window.page) } }

                Column {
                    id: tabList
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: window.pages
                        Rectangle {
                            id: tab
                            required property var modelData
                            required property int index
                            readonly property bool chosen: window.page === index
                            width: parent.width
                            height: 38
                            radius: height / 2
                            color: chosen && !window.searching ? theme.colors.accent : tabMouse.containsMouse ? theme.colors.notchHover : "transparent"
                            Glyph {
                                x: 16
                                anchors.verticalCenter: parent.verticalCenter
                                code: tab.modelData.icon
                                size: 19
                                color: tab.chosen && !window.searching ? theme.colors.background : theme.colors.primaryText
                            }
                            StyledText {
                                x: 46
                                anchors.verticalCenter: parent.verticalCenter
                                text: tab.modelData.title
                                color: tab.chosen && !window.searching ? theme.colors.background : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            MouseArea { id: tabMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { field.text = ""; window.page = tab.index } }
                        }
                    }
                }
            }
            // A thin bar at the edge, only when there is more to scroll to.
            Rectangle {
                visible: tabs.contentHeight > tabs.height
                x: parent.width - 7
                y: tabs.y + tabs.visibleArea.yPosition * tabs.height
                width: 3
                height: tabs.visibleArea.heightRatio * tabs.height
                radius: 2
                color: "#83838C"   // secondaryText
                opacity: tabs.moving ? 0.6 : 0.25
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }
        }

        // Cards slide under a rounded edge, as round as they are. An end that is
        // scrolled all the way is left alone, so nothing resting there is cut.
        ClippingRectangle {
            id: view
            readonly property real above: window.embedded ? Math.max(0, scroll.contentY) : 0
            readonly property real below: window.embedded ? Math.max(0, scroll.contentHeight - scroll.height - scroll.contentY) : 0
            anchors.left: window.embedded ? parent.left : sidebar.right
            anchors.leftMargin: window.embedded ? 0 : 4
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            color: "transparent"
            topLeftRadius: Math.min(20, above / 2); topRightRadius: topLeftRadius
            bottomLeftRadius: Math.min(20, below / 2); bottomRightRadius: bottomLeftRadius
        Flickable {
            id: scroll
            flickDeceleration: 650      // a thrown list glides on, then settles
            maximumFlickVelocity: 12000
            FastWheel { flickable: scroll }
            anchors.fill: parent
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: content.height + theme.spacing.lg * 2

            Column {
                id: content
                x: window.embedded ? 0 : 28
                y: window.embedded ? 0 : 24
                width: scroll.width - (window.embedded ? 0 : 56)
                spacing: theme.spacing.md

                StyledText {
                    visible: !window.embedded
                    text: window.searching ? "Search results" : window.current.title
                    color: theme.colors.primaryText
                    font.pixelSize: 28
                    font.weight: Font.Bold
                }
                StyledText {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    bottomPadding: 6
                    text: window.searching ? (window.matches.length === 0 ? "Nothing matches that." : "") : window.current.about
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.status
                }

                // The three styles, each as a small picture of a screen.
                Row {
                    id: styles
                    visible: window.page === 0 && !window.searching
                    width: parent.width
                    spacing: theme.spacing.md
                    Repeater {
                        model: [["notch", "Notch", "Stuck to the top"], ["island", "Island", "Floats below the top"], ["bar", "Bar", "A strip across the screen"]]
                        Column {
                            id: choice
                            required property var modelData
                            readonly property bool chosen: window.prefs.style === modelData[0]
                            width: (styles.width - styles.spacing * 2) / 3
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 88
                                radius: theme.radius.sm
                                color: choiceMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                border.width: 2
                                border.color: choice.chosen ? theme.colors.accent : "transparent"
                                // The top edge of the screen and what hangs from it.
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    radius: 4
                                    color: "#3a3a44"
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: choice.modelData[0] === "island" ? 5 : 0
                                        width: choice.modelData[0] === "bar" ? parent.width : parent.width * 0.4
                                        height: choice.modelData[0] === "bar" ? 9 : 12
                                        color: theme.colors.notch
                                        topLeftRadius: choice.modelData[0] === "island" ? 6 : choice.modelData[0] === "bar" ? 4 : 0
                                        topRightRadius: topLeftRadius
                                        bottomLeftRadius: choice.modelData[0] === "bar" ? 0 : 6
                                        bottomRightRadius: bottomLeftRadius
                                    }
                                }
                                MouseArea { id: choiceMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.prefs.values.style = choice.modelData[0] }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: choice.modelData[1]
                                color: choice.chosen ? theme.colors.accent : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: choice.modelData[2]
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }
                }

                // How big the notch, island or bar is, with everything on it.
                Rectangle {
                    visible: window.page === 0 && !window.searching
                    width: parent.width
                    height: 100
                    radius: 20
                    color: theme.colors.card
                    StyledText { x: theme.spacing.lg; y: theme.spacing.md; text: "Size"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body }
                    StyledText {
                        anchors.right: parent.right; anchors.rightMargin: theme.spacing.lg; y: theme.spacing.md + 2
                        text: "Text and icons grow with it · double-click for 100%"
                        color: theme.colors.secondaryText
                        font.pixelSize: theme.typography.caption
                    }
                    SizeSlider {
                        x: theme.spacing.lg
                        y: 40
                        width: parent.width - theme.spacing.lg * 2
                        prefs: window.prefs
                        key: "topScale"
                        label: "Height of the notch, island and bar"
                    }
                }

                ArrangeCard { visible: window.page === 0 && !window.searching; prefs: window.prefs }

                // The colour behind the bar and the panels.
                ColourChoiceCard {
                    visible: window.page === 0 && !window.searching
                    width: parent.width
                    prefs: window.prefs
                    key: "background"
                    title: "Background colour"
                    choices: window.backgrounds
                    defaultColor: Accent.background
                    sliderKey: "backgroundTransparency"
                    sliderLabel: "Background transparency"
                }

                // The colour of the cards: the lighter boxes on the panels.
                ColourChoiceCard {
                    visible: window.page === 0 && !window.searching
                    width: parent.width
                    prefs: window.prefs
                    key: "cardColor"
                    title: "Card colour"
                    choices: window.cardColours
                    defaultColor: theme.colors.lift("#0E0E11")
                    sliderKey: "cardTransparency"
                    sliderLabel: "Card transparency"
                    sliderMax: 1
                }

                // The chip on the bar that shows an app is using the microphone.
                ColourChoiceCard {
                    visible: window.page === 0 && !window.searching
                    width: parent.width
                    prefs: window.prefs
                    key: "micChipColor"
                    title: "Microphone chip colour"
                    choices: window.cardColours
                    defaultColor: theme.colors.lift("#25252B")
                    sliderKey: "micChipTransparency"
                    sliderLabel: "Microphone chip transparency"
                    sliderMax: 1
                }

                // What Alt+Tab looks like, each as a small picture.
                Row {
                    id: switchers
                    visible: window.current.title === "Alt + Tab" && !window.searching
                    width: parent.width
                    spacing: theme.spacing.md
                    Repeater {
                        model: [["cards", "Cards", "All windows side by side"], ["drop", "Drop down", "One big preview from the top"], ["kde", "KDE's own", "The one KDE came with"]]
                        Column {
                            id: switcher
                            required property var modelData
                            readonly property string kind: modelData[0]
                            readonly property bool chosen: window.prefs.values.altTab === kind
                            width: (switchers.width - switchers.spacing * 2) / 3
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 100
                                radius: theme.radius.sm
                                color: switcherMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                border.width: 2
                                border.color: switcher.chosen ? theme.colors.accent : "transparent"
                                Rectangle {
                                    id: screen
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    radius: 4
                                    color: "#3a3a44"
                                    // Cards: three previews in the middle.
                                    Rectangle {
                                        visible: switcher.kind === "cards"
                                        anchors.centerIn: parent
                                        width: parent.width - 16; height: 34; radius: 6
                                        color: theme.colors.notch
                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Repeater { model: 3; Rectangle { required property int index; width: (screen.width - 36) / 3; height: 22; radius: 3; color: index === 1 ? theme.colors.accent : "#55555f" } }
                                        }
                                    }
                                    // Drop down: one big preview and icons, from the top.
                                    Rectangle {
                                        visible: switcher.kind === "drop"
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: parent.width * 0.6; height: parent.height - 14
                                        bottomLeftRadius: 8; bottomRightRadius: 8
                                        color: theme.colors.notch
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 6; width: parent.width - 16; height: parent.height - 22; radius: 3; color: "#55555f" }
                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.bottom: parent.bottom; anchors.bottomMargin: 5
                                            spacing: 4
                                            Repeater { model: 4; Rectangle { required property int index; width: 7; height: 7; radius: 2; color: index === 1 ? theme.colors.accent : "#8b8b93" } }
                                        }
                                    }
                                    // KDE's own: the tall list down the side.
                                    Rectangle {
                                        visible: switcher.kind === "kde"
                                        width: parent.width * 0.28; height: parent.height
                                        radius: 4
                                        color: theme.colors.notch
                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Repeater { model: 3; Rectangle { required property int index; width: screen.width * 0.28 - 10; height: 17; radius: 3; color: index === 0 ? theme.colors.accent : "#55555f" } }
                                        }
                                    }
                                }
                                MouseArea {
                                    id: switcherMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { window.prefs.values.altTab = switcher.kind; window.prefs.applySwitcher() }
                                }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: switcher.modelData[1]
                                color: switcher.chosen ? theme.colors.accent : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: switcher.modelData[2]
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }
                }

                // Which quick settings panel opens.
                Row {
                    id: quickStyles
                    visible: window.current.title === "Quick settings" && !window.searching
                    width: parent.width
                    spacing: theme.spacing.md
                    Repeater {
                        model: [["default", "Default", "Wi-Fi, Bluetooth and the clock, with upright sliders"], ["pixel", "Pixel style", "A volume bar, pages of tiles, the week's weather and a notification panel"]]
                        Column {
                            id: quickStyle
                            required property var modelData
                            readonly property bool pixel: modelData[0] === "pixel"
                            readonly property bool chosen: (window.prefs.values.quickStyle || "default") === modelData[0]
                            width: (quickStyles.width - quickStyles.spacing) / 2
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 100
                                radius: theme.radius.sm
                                color: quickMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                border.width: 2
                                border.color: quickStyle.chosen ? theme.colors.accent : "transparent"
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    radius: 6
                                    color: theme.colors.notch
                                    // Default: switches with upright sliders. Pixel: a bar, tiles, and a panel.
                                    Item {
                                        visible: !quickStyle.pixel
                                        anchors.fill: parent
                                        anchors.margins: 7
                                        Rectangle { width: parent.width * 0.62; height: 22; radius: 6; color: "#55555f" }
                                        Row { y: 27; spacing: 4; Repeater { model: 2; Rectangle { width: parent.parent.width * 0.31 - 2; height: 12; radius: 6; color: "#55555f" } } }
                                        Rectangle { y: 44; width: parent.width * 0.62; height: 22; radius: 6; color: "#3f3f48" }
                                        Repeater { model: 2; Rectangle { required property int index; x: parent.width * (0.67 + index * 0.17); width: parent.width * 0.14; height: 39; radius: 6; color: index === 1 ? theme.colors.accent : "#55555f" } }
                                    }
                                    Item {
                                        visible: quickStyle.pixel
                                        anchors.fill: parent
                                        anchors.margins: 7
                                        Rectangle { width: parent.width * 0.55; height: 8; radius: 4; color: "#3f3f48"
                                            Rectangle { width: parent.width * 0.45; height: parent.height; radius: 4; color: theme.colors.accent } }
                                        Grid {
                                            y: 12; columns: 3; spacing: 3
                                            Repeater { model: 9; Rectangle { required property int index; width: (parent.parent.width * 0.55 - 6) / 3; height: 10; radius: 5; color: index === 0 || index === 2 ? theme.colors.accent : "#55555f" } }
                                        }
                                        Rectangle { y: 52; width: parent.width * 0.55; height: parent.height - 52; radius: 5; color: "#3f3f48" }
                                        Rectangle { x: parent.width * 0.6; width: parent.width * 0.4; height: parent.height; radius: 7; color: "#2c2c33" }
                                    }
                                }
                                MouseArea {
                                    id: quickMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: window.prefs.values.quickStyle = quickStyle.modelData[0]
                                }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: quickStyle.modelData[1]
                                color: quickStyle.chosen ? theme.colors.accent : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: quickStyle.modelData[2]
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }
                }

                // Only the bar has more than one place to open from.
                FromCard { visible: window.current.title === "Quick settings" && !window.searching && window.prefs.style === "bar"; prefs: window.prefs; key: "quickFrom" }

                // Pixel style's own colours; greyed while Default is chosen.
                Column {
                    visible: window.current.title === "Quick settings" && !window.searching
                    readonly property bool pixel: window.prefs.values.quickStyle === "pixel"
                    width: parent.width
                    spacing: theme.spacing.md
                    enabled: pixel
                    opacity: pixel ? 1 : 0.4
                    Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
                    ColourChoiceCard {
                        width: parent.width
                        prefs: window.prefs
                        key: "pixelCardColor"
                        sliderKey: "pixelCardTransparency"
                        sliderMax: 1
                        sliderLabel: "Card transparency"
                        title: "Card colour"
                        hint: parent.pixel ? "The tiles, bars and panels" : "Pixel style only"
                        defaultColor: theme.colors.lift("#17171B")
                        choices: [{ value: "", label: "Default" }, { value: "#2A2A30", label: "Slate" }, { value: "#3A3A42", label: "Smoke" },
                            { value: "#1E2A44", label: "Navy" }, { value: "#1F3329", label: "Forest" }, { value: "#33233F", label: "Plum" },
                            { value: "#3F1F29", label: "Wine" }, { value: "wallpaper", label: "Accent" }, { value: "custom", label: "Custom" }]
                    }
                    ColourChoiceCard {
                        width: parent.width
                        prefs: window.prefs
                        key: "pixelHighlight"
                        sliderKey: "pixelHighlightTransparency"
                        sliderMax: 1
                        sliderLabel: "Highlight transparency"
                        title: "Highlight colour"
                        hint: parent.pixel ? "Tiles that are on, and the volume bar" : "Pixel style only"
                        defaultColor: theme.colors.accent
                        choices: [{ value: "", label: "Default" }, { value: "#ECECEF", label: "White" }, { value: "#F4A3B8", label: "Pink" },
                            { value: "#F2B8A0", label: "Peach" }, { value: "#FFD27A", label: "Amber" }, { value: "#B8E0B0", label: "Mint" },
                            { value: "#A7C7FF", label: "Sky" }, { value: "#D6C2FF", label: "Lavender" }, { value: "custom", label: "Custom" }]
                    }
                    // Tiles of your own: a picture, a title, and a file, folder or website.
                    CustomTilesCard { width: parent.width; prefs: window.prefs }
                }

                // What the top left corner opens.
                Row {
                    id: overviews
                    visible: window.current.title === "Overview" && !window.searching
                    width: parent.width
                    spacing: theme.spacing.md
                    Repeater {
                        model: [["eidos", "Eidos", "Your desktops and windows drop down from the top"], ["kde", "KDE's own", "The one KDE came with"]]
                        Column {
                            id: overview
                            required property var modelData
                            readonly property bool eidos: modelData[0] === "eidos"
                            readonly property bool chosen: window.prefs.values.overview === modelData[0]
                            width: (overviews.width - overviews.spacing) / 2
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 100
                                radius: theme.radius.sm
                                color: overviewMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                border.width: 2
                                border.color: overview.chosen ? theme.colors.accent : "transparent"
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    radius: 4
                                    color: "#3a3a44"
                                    // Eidos: one panel from the top. KDE: spread over the whole screen.
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: overview.eidos ? parent.width * 0.75 : parent.width
                                        height: overview.eidos ? parent.height - 12 : parent.height
                                        radius: overview.eidos ? 0 : 4
                                        bottomLeftRadius: 8; bottomRightRadius: 8
                                        color: overview.eidos ? theme.colors.notch : "#26262c"
                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 7
                                            spacing: 4
                                            Repeater { model: 4; Rectangle { required property int index; width: 20; height: 12; radius: 2; color: index === 0 ? theme.colors.accent : "#55555f" } }
                                        }
                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 28
                                            spacing: overview.eidos ? 5 : 9
                                            Repeater { model: 3; Rectangle { required property int index; width: overview.eidos ? 28 : 40; height: overview.eidos || index !== 1 ? 22 : 30; radius: 2; color: "#83838C" } }
                                        }
                                    }
                                }
                                MouseArea {
                                    id: overviewMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { window.prefs.values.overview = overview.modelData[0]; window.prefs.applyOverview() }
                                }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: overview.modelData[1]
                                color: overview.chosen ? theme.colors.accent : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: overview.modelData[2]
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }
                }

                // A Plasma update set ours aside; picking a design brings it back.
                StyledText {
                    visible: window.current.title === "Lock screen" && !window.searching && window.prefs.lockPaused !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: "Plasma was updated to " + window.prefs.lockPaused.split(" ").pop()
                        + ", so KDE's own lock screen is in use for now, in case the update changed parts this one needs. Pick a design to switch back."
                    color: theme.colors.accent
                    font.pixelSize: theme.typography.status
                }

                // The two lock screen designs.
                Row {
                    id: locks
                    visible: window.current.title === "Lock screen" && !window.searching
                    width: parent.width
                    spacing: theme.spacing.md
                    Repeater {
                        model: [["island", "Island", "A big clock. Your password types into the island"], ["classic", "Classic", "Your picture between the hours and minutes"]]
                        Column {
                            id: lock
                            required property var modelData
                            readonly property bool island: modelData[0] === "island"
                            readonly property bool chosen: window.prefs.lockScreen === modelData[0]
                            width: (locks.width - locks.spacing) / 2
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 124
                                radius: theme.radius.sm
                                color: lockMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                border.width: 2
                                border.color: lock.chosen ? theme.colors.accent : "transparent"
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    radius: 4
                                    color: "#3a3a44"
                                    // Island: the pill at the top, the time large under it.
                                    Item {
                                        visible: lock.island
                                        anchors.fill: parent
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 7; width: 46; height: 14; radius: 7
                                            color: "black"
                                            Row {
                                                anchors.centerIn: parent
                                                spacing: 3
                                                Repeater { model: 4; Rectangle { width: 5; height: 5; radius: 3; color: "white" } }
                                            }
                                        }
                                        StyledText { anchors.horizontalCenter: parent.horizontalCenter; y: 28; text: window.sampleTime.join(":"); color: "white"; font.pixelSize: 44; font.weight: Font.Black }
                                    }
                                    // Classic: hours, picture, minutes, then the password.
                                    Item {
                                        visible: !lock.island
                                        anchors.fill: parent
                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 12
                                            spacing: 8
                                            StyledText { text: window.sampleTime[0]; color: "white"; font.pixelSize: 44; font.weight: Font.Light }
                                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; radius: 17; color: theme.colors.accent }
                                            StyledText { text: window.sampleTime[1]; color: "white"; font.pixelSize: 44; font.weight: Font.Light }
                                        }
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 76; width: 80; height: 13; radius: 7; color: "black" }
                                    }
                                }
                                MouseArea {
                                    id: lockMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { window.prefs.values.lockScreen = lock.modelData[0]; window.prefs.applyLockScreen() }
                                }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: lock.modelData[1]
                                color: lock.chosen ? theme.colors.accent : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: lock.modelData[2]
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }
                }

                // Which screenshot tool the keys open.
                Row {
                    id: tools
                    visible: window.current.title === "Screenshots" && !window.searching
                    width: parent.width
                    spacing: theme.spacing.md
                    Repeater {
                        model: [["eidos", "Eidos", "Drag, then copy, save or edit"], ["kde", "KDE's own", "Spectacle, the one KDE came with"]]
                        Column {
                            id: tool
                            required property var modelData
                            readonly property bool chosen: window.prefs.values.screenshotTool === modelData[0]
                            width: (tools.width - tools.spacing) / 2
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 100
                                radius: theme.radius.sm
                                color: toolMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                border.width: 2
                                border.color: tool.chosen ? theme.colors.accent : "transparent"
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    radius: 4
                                    color: "#3a3a44"
                                    // Eidos: a selection with its buttons under it.
                                    Item {
                                        visible: tool.modelData[0] === "eidos"
                                        anchors.fill: parent
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 14; width: parent.width * 0.5; height: 42; color: "#55555f"; border.width: 2; border.color: theme.colors.accent }
                                        Rectangle { x: parent.width * 0.75 - width; y: 61; width: 54; height: 12; radius: 6; color: "black" }
                                    }
                                    // Spectacle: its own window, buttons down the side.
                                    Rectangle {
                                        visible: tool.modelData[0] === "kde"
                                        anchors.centerIn: parent
                                        width: parent.width * 0.7
                                        height: parent.height - 18
                                        radius: 3
                                        color: "black"
                                        Rectangle { x: 5; y: 5; width: parent.width * 0.6; height: parent.height - 10; color: "#55555f" }
                                        Column {
                                            anchors.right: parent.right; anchors.rightMargin: 5
                                            y: 7
                                            spacing: 5
                                            Repeater { model: 4; Rectangle { width: 30; height: 7; radius: 3; color: "#83838C" } }
                                        }
                                    }
                                }
                                MouseArea { id: toolMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.prefs.values.screenshotTool = tool.modelData[0] }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: tool.modelData[1]
                                color: tool.chosen ? theme.colors.accent : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: tool.modelData[2]
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }
                }

                // Where they are saved.
                FolderCard {
                    visible: window.current.title === "Screenshots" && !window.searching
                    width: parent.width
                    prefs: window.prefs
                    key: "screenshotFolder"
                    usual: window.prefs.usualScreenshots
                    label: "Screenshots are saved in"
                }
                FolderCard {
                    visible: window.current.title === "Screen recording" && !window.searching
                    width: parent.width
                    prefs: window.prefs
                    key: "recordFolder"
                    usual: window.prefs.usualRecordings
                    label: "Recordings are saved in"
                }

                // The keys that open what this page is about. Click one to change it.
                Rectangle {
                    id: shotKeys
                    readonly property var keys: window.pageShortcuts[window.current.title] ?? []
                    visible: keys.length > 0 && !window.searching
                    width: parent.width
                    height: shotKeyList.height + theme.spacing.md * 2
                    radius: 20
                    color: theme.colors.card
                    Column {
                        id: shotKeyList
                        x: theme.spacing.md
                        y: theme.spacing.md
                        width: parent.width - x * 2
                        spacing: 2
                        StyledText {
                            text: shotKeys.keys.length > 1 ? "Keyboard shortcuts" : "Keyboard shortcut"
                            color: theme.colors.accent
                            font.pixelSize: theme.typography.caption
                            font.weight: Font.Bold
                            bottomPadding: 4
                        }
                        Repeater {
                            model: window.shortcutDefaults.filter(r => shotKeys.keys.includes(r[0]))
                            Item {
                                required property var modelData
                                width: parent.width
                                height: 34
                                ShortcutRow { anchors.fill: parent; fn: modelData[0]; label: modelData[1]; accel: window.accelOf(modelData[0]) }
                            }
                        }
                        StyledText {
                            visible: text !== ""
                            x: 10; topPadding: 4; width: parent.width - 20
                            wrapMode: Text.Wrap
                            readonly property string clicks: shotKeys.keys.map(k => clickCard.wordsFor(k)).filter(w => w).join(" or ")
                            text: clicks ? "Also: " + clicks + " on the bar, notch or island. Change it under Keyboard shortcuts" : ""
                            color: theme.colors.secondaryText
                            font.pixelSize: theme.typography.caption
                        }
                    }
                }

                // Every shortcut Eidos registers. Click one to change it.
                Rectangle {
                    id: shortcutCard
                    visible: window.current.title === "Keyboard shortcuts" && !window.searching
                    width: parent.width
                    height: shortcutList.height + theme.spacing.md * 2
                    radius: 20
                    color: theme.colors.card
                    Column {
                        id: shortcutList
                        x: theme.spacing.md
                        y: theme.spacing.md
                        width: parent.width - x * 2
                        spacing: 2
                        StyledText {
                            text: "Click a key combination to change it"
                            color: theme.colors.accent
                            font.pixelSize: theme.typography.caption
                            font.weight: Font.Bold
                            bottomPadding: 4
                        }
                        Repeater {
                            model: window.shortcutDefaults
                            Item {
                                required property var modelData
                                width: parent.width
                                height: 34
                                ShortcutRow { anchors.fill: parent; fn: modelData[0]; label: modelData[1]; accel: window.accelOf(modelData[0]) }
                            }
                        }
                    }
                }

                TimerSoundCard { visible: window.current.title === "Timer" && !window.searching; prefs: window.prefs; notifications: window.notifications }
                HomeButtonsCard { visible: window.current.title === "Hover card" && !window.searching && window.prefs.values.homeModern; prefs: window.prefs }
                ColumnsCard { visible: window.current.title === "Music player" && !window.searching; prefs: window.prefs }
                ClickCard { id: clickCard; visible: window.current.title === "Keyboard shortcuts" && !window.searching; prefs: window.prefs }

                // Shortcuts the user made: a name, a command, and the keys that run it.
                Rectangle {
                    id: customCard
                    visible: window.current.title === "Keyboard shortcuts" && !window.searching
                    width: parent.width
                    height: customList.height + theme.spacing.md * 2
                    radius: 20
                    color: theme.colors.card
                    Column {
                        id: customList
                        x: theme.spacing.md
                        y: theme.spacing.md
                        width: parent.width - x * 2
                        spacing: theme.spacing.xs
                        StyledText {
                            text: "Your own shortcuts"
                            color: theme.colors.accent
                            font.pixelSize: theme.typography.caption
                            font.weight: Font.Bold
                            bottomPadding: 4
                        }
                        Repeater {
                            model: window.customList
                            Item {
                                required property var modelData
                                required property int index
                                width: parent.width
                                height: 40
                                Row {
                                    anchors.fill: parent
                                    spacing: theme.spacing.xs
                                    Rectangle {
                                        width: 150; height: 34; radius: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: theme.colors.notchRaised
                                        TextInput {
                                            id: customName
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            verticalAlignment: TextInput.AlignVCenter
                                            clip: true
                                            text: modelData.name
                                            color: theme.colors.primaryText
                                            font.pixelSize: theme.typography.caption
                                            font.family: Fonts.text
                                            selectionColor: theme.colors.accent
                                            onEditingFinished: window.editCustom(index, "name", text)
                                            StyledText {
                                                visible: customName.text === "" && !customName.activeFocus
                                                text: "Name"
                                                color: theme.colors.secondaryText
                                                font.pixelSize: theme.typography.caption
                                            }
                                        }
                                    }
                                    Rectangle {
                                        width: parent.width - 150 - 130 - 34 - theme.spacing.xs * 3
                                        height: 34; radius: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: theme.colors.notchRaised
                                        TextInput {
                                            id: customCommand
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            verticalAlignment: TextInput.AlignVCenter
                                            clip: true
                                            text: modelData.command
                                            color: theme.colors.primaryText
                                            font.pixelSize: theme.typography.caption
                                            font.family: Fonts.text
                                            selectionColor: theme.colors.accent
                                            onEditingFinished: window.editCustom(index, "command", text)
                                            StyledText {
                                                visible: customCommand.text === "" && !customCommand.activeFocus
                                                text: "Command to run"
                                                color: theme.colors.secondaryText
                                                font.pixelSize: theme.typography.caption
                                            }
                                        }
                                    }
                                    Rectangle {
                                        width: 130; height: 34; radius: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: theme.colors.notchRaised
                                        border.width: 1
                                        border.color: window.capturing === "custom:" + index ? theme.colors.accent : "transparent"
                                        StyledText {
                                            anchors.centerIn: parent
                                            text: modelData.accel === "" ? "Set keys" : modelData.accel.replace(/,/g, " or ")
                                            color: theme.colors.secondaryText
                                            font.pixelSize: theme.typography.caption
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: window.capturing = "custom:" + index
                                        }
                                    }
                                    Rectangle {
                                        width: 34; height: 34; radius: 10
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: removeMouse.containsMouse ? theme.colors.notchHover : "transparent"
                                        StyledText {
                                            anchors.centerIn: parent
                                            text: "\u2715"
                                            color: theme.colors.secondaryText
                                            font.pixelSize: theme.typography.caption
                                        }
                                        MouseArea {
                                            id: removeMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: window.removeCustom(index)
                                        }
                                    }
                                }
                            }
                        }
                        Rectangle {
                            width: 160; height: 34; radius: 17
                            color: addMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                            StyledText {
                                anchors.centerIn: parent
                                text: "Add a shortcut"
                                color: theme.colors.primaryText
                                font.pixelSize: theme.typography.caption
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                id: addMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: window.addCustom()
                            }
                        }
                    }
                }

                // Which app menu, and how the favourites page looks.
                Column {
                    id: launcherSection
                    visible: window.current.title === "Launcher" && !window.searching
                    width: parent.width
                    spacing: theme.spacing.md

                    // The two app menus, each as a small picture of the launcher.
                    Row {
                        id: launcherStyles
                        width: parent.width
                        spacing: theme.spacing.md
                        Repeater {
                            model: [["eidos", "Eidos", "A list of apps, with your favourites on top"],
                                    ["modern", "Modern", "A page of favourites, then every app in a grid"]]
                            Column {
                                id: launcherChoice
                                required property var modelData
                                readonly property bool chosen: window.prefs.values.launcherStyle === modelData[0]
                                width: (launcherStyles.width - launcherStyles.spacing) / 2
                                spacing: 6
                                Rectangle {
                                    width: parent.width
                                    height: 88
                                    radius: theme.radius.sm
                                    color: launcherMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                    border.width: 2
                                    border.color: launcherChoice.chosen ? theme.colors.accent : "transparent"
                                    // A small picture of the menu: a list, or a grid of icons.
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        radius: 4
                                        color: "#3a3a44"
                                        // Eidos: rows of apps, favourites first.
                                        Column {
                                            visible: launcherChoice.modelData[0] === "eidos"
                                            anchors.centerIn: parent
                                            width: parent.width - 16
                                            spacing: 6
                                            Repeater {
                                                model: 3
                                                Rectangle {
                                                    required property int index
                                                    width: parent.width
                                                    height: 9
                                                    radius: 3
                                                    color: index === 0 ? theme.colors.accent : "#55555f"
                                                }
                                            }
                                        }
                                        // Modern: a grid of icons.
                                        Grid {
                                            visible: launcherChoice.modelData[0] === "modern"
                                            anchors.centerIn: parent
                                            columns: 4
                                            spacing: 5
                                            Repeater {
                                                model: 12
                                                Rectangle {
                                                    required property int index
                                                    width: 12; height: 12; radius: 3
                                                    color: index === 1 ? theme.colors.accent : "#55555f"
                                                }
                                            }
                                        }
                                    }
                                    MouseArea {
                                        id: launcherMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: window.prefs.values.launcherStyle = launcherChoice.modelData[0]
                                    }
                                }
                                StyledText {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: launcherChoice.modelData[1]
                                    color: launcherChoice.chosen ? theme.colors.accent : theme.colors.primaryText
                                    font.pixelSize: theme.typography.status
                                    font.weight: Font.DemiBold
                                }
                                StyledText {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    wrapMode: Text.Wrap
                                    text: launcherChoice.modelData[2]
                                    color: theme.colors.secondaryText
                                    font.pixelSize: theme.typography.caption
                                }
                            }
                        }
                    }

                    FromCard { prefs: window.prefs; key: "launcherPlacement"; middle: "center" }

                    // The greeting on the favourites page.
                    Rectangle {
                        visible: window.prefs.values.launcherStyle === "modern"
                        width: parent.width
                        height: welcomeInner.y + welcomeInner.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card
                        StyledText { x: theme.spacing.lg; y: theme.spacing.md; text: "Welcome message"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body }
                        Column {
                            id: welcomeInner
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm
                            Rectangle {
                                width: parent.width
                                height: 38
                                radius: 19
                                color: theme.colors.notchRaised
                                border.width: welcome.activeFocus ? 1 : 0
                                border.color: theme.colors.accent
                                Glyph { x: 12; anchors.verticalCenter: parent.verticalCenter; code: "waving_hand"; size: 18; color: theme.colors.secondaryText }
                                TextInput {
                                    id: welcome
                                    x: 38; width: parent.width - 52
                                    anchors.verticalCenter: parent.verticalCenter
                                    clip: true
                                    text: window.prefs.values.launcherWelcome
                                    color: theme.colors.primaryText
                                    font.pixelSize: theme.typography.status
                                    font.family: Fonts.text
                                    selectionColor: theme.colors.accent
                                    onTextEdited: window.prefs.values.launcherWelcome = text
                                    Keys.onEscapePressed: window.dismissed()
                                    StyledText {
                                        visible: welcome.text === "" && !welcome.activeFocus
                                        text: "Hi, " + window.userName
                                        color: theme.colors.secondaryText
                                        font.pixelSize: theme.typography.status
                                    }
                                }
                            }
                            StyledText {
                                width: parent.width
                                wrapMode: Text.WordWrap
                                text: "Leave it empty for the default greeting. Type a space for no greeting at all."
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }

                    // How the favourites page is laid out.
                    Rectangle {
                        visible: window.prefs.values.launcherStyle === "modern"
                        width: parent.width
                        height: favSliders.y + favSliders.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card
                        StyledText { x: theme.spacing.lg; y: theme.spacing.md; text: "Favourites page"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body }
                        Column {
                            id: favSliders
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.xs
                            LauncherSlider {
                                width: parent.width
                                label: "Icon size"
                                suffix: " px"
                                from: 48; to: 128; step: 8
                                value: window.prefs.values.launcherIconSize
                                onMoved: amount => window.prefs.values.launcherIconSize = amount
                            }
                            LauncherSlider {
                                width: parent.width
                                label: "Width"
                                suffix: " columns"
                                from: 4; to: 24; step: 1
                                value: window.prefs.values.launcherFavColumns
                                onMoved: amount => window.prefs.values.launcherFavColumns = amount
                            }
                            LauncherSlider {
                                width: parent.width
                                label: "Height"
                                suffix: " rows"
                                from: 1; to: 12; step: 1
                                value: window.prefs.values.launcherFavRows
                                onMoved: amount => window.prefs.values.launcherFavRows = amount
                            }
                        }
                    }

                    // How the all apps page is laid out.
                    Rectangle {
                        visible: window.prefs.values.launcherStyle === "modern"
                        width: parent.width
                        height: allSliders.y + allSliders.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card
                        StyledText { x: theme.spacing.lg; y: theme.spacing.md; text: "All apps page"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body }
                        Column {
                            id: allSliders
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.xs
                            LauncherSlider {
                                width: parent.width
                                label: "Icon size"
                                suffix: " px"
                                from: 48; to: 128; step: 8
                                value: window.prefs.values.launcherAllIconSize
                                onMoved: amount => window.prefs.values.launcherAllIconSize = amount
                            }
                            LauncherSlider {
                                width: parent.width
                                label: "Width"
                                suffix: " columns"
                                from: 4; to: 24; step: 1
                                value: window.prefs.values.launcherAllColumns
                                onMoved: amount => window.prefs.values.launcherAllColumns = amount
                            }
                            LauncherSlider {
                                width: parent.width
                                label: "Height"
                                suffix: " rows"
                                from: 1; to: 12; step: 1
                                value: window.prefs.values.launcherAllRows
                                onMoved: amount => window.prefs.values.launcherAllRows = amount
                            }
                        }
                    }
                }

                BarPreview {
                    visible: window.prefs.style === "bar" && window.page === window.pages.findIndex(p => p.title === "Show or hide")
                    width: parent.width
                    height: implicitHeight
                    prefs: window.prefs
                }

                Rectangle {
                    visible: window.shownOptions.some(o => !o.pixel || window.prefs.values.quickStyle === "pixel")
                    width: parent.width
                    height: rows.height + theme.spacing.xs * 2
                    radius: 20
                    color: theme.colors.card

                    Column {
                        id: rows
                        x: theme.spacing.xs
                        y: theme.spacing.xs
                        width: parent.width - theme.spacing.xs * 2
                        Repeater {
                            model: window.shownOptions
                            Rectangle {
                                id: option
                                required property var modelData
                                width: rows.width
                                height: optionLine.height
                                visible: (!modelData.style || window.prefs.style === modelData.style) && !(modelData.offBar && window.prefs.monitorOnBar)
                                    && !(modelData.onBar && !window.prefs.monitorOnBar)
                                    && !(modelData.pixel && window.prefs.values.quickStyle !== "pixel")
                                    && !(modelData.unlessIn && window.prefs.values.quickStyle === "pixel" && window.prefs.values[modelData.unlessIn] === "quick")
                                    && (!modelData.under || (window.prefs.monitorOnBar && window.prefs.values[modelData.under]))
                                enabled: (modelData.needs || []).every(key => window.prefs.values[key]) && !(modelData.eidosOnly && window.prefs.values.screenshotTool === "kde")
                                opacity: enabled ? 1 : 0.4
                                radius: 16
                                color: "transparent"
                                function flip() {
                                    const key = modelData.key
                                    // Clicking the row steps to the next place.
                                    if (modelData.choices) {
                                        const all = modelData.choices.map(c => c[0])
                                        window.prefs.values[key] = all[(all.indexOf(window.prefs.values[key]) + 1) % all.length]
                                        return
                                    }
                                    const on = !window.prefs.values[key]
                                    window.prefs.values[key] = on
                                    // The two corner options are alternatives, so one turns the other off.
                                    if (on && key === "corners") window.prefs.values.cornersTopOnly = false
                                    if (on && key === "cornersTopOnly") window.prefs.values.corners = false
                                    // Modern and Pixel settings are alternatives; both off is the window.
                                    if (on && key === "modernSettings") window.prefs.values.pixelSettings = false
                                    if (on && key === "pixelSettings") window.prefs.values.modernSettings = false
                                    // Same for where minimized windows shrink to; KWin is told after.
                                    if (on && key === "minimizeBottom") window.prefs.values.minimizeTop = false
                                    if (on && key === "minimizeTop") window.prefs.values.minimizeBottom = false
                                    if (key === "minimizeBottom" || key === "minimizeTop") window.prefs.applyMinimize()
                                }
                                OptionRow {
                                    id: optionLine
                                    // A detail sits in from its switch.
                                    x: option.modelData.under ? 28 : 0
                                    width: option.width - x
                                    icon: option.modelData.icon || window.current.icon
                                    label: option.modelData.label
                                    hint: option.modelData.hint || ""
                                    checked: !option.modelData.choices && !option.modelData.menu && window.prefs.values[option.modelData.key]
                                    choices: option.modelData.choices || []
                                    value: option.modelData.choices || option.modelData.menu ? window.prefs.values[option.modelData.key] : ""
                                    menu: option.modelData.menu || []
                                    onPicked: value => window.prefs.values[option.modelData.key] = value
                                    onToggled: option.flip()
                                }
                            }
                        }
                    }
                }

                // Console: its size and text.
                Rectangle {
                    visible: window.current.title === "Console" && !window.searching
                    enabled: window.prefs.values.consoleEnabled
                    opacity: enabled ? 1 : 0.4
                    width: parent.width
                    height: consoleCol.y * 2 + consoleCol.implicitHeight
                    radius: 20
                    color: theme.colors.card
                    Column {
                        id: consoleCol
                        x: theme.spacing.lg; y: theme.spacing.md
                        width: parent.width - x * 2
                        spacing: theme.spacing.sm
                        StyledText { text: "Size and text"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body }
                        StyledText { width: parent.width; wrapMode: Text.Wrap; text: "You can also drag the console's edges. Double-click the bar at its bottom for nearly the whole screen"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
                        LauncherSlider {
                            width: parent.width
                            label: "Width"; suffix: "% of the screen"
                            from: 25; to: 97; step: 1
                            value: window.prefs.values.consoleWidth || Math.min(97, Math.round(window.prefs.consoleWide / Math.max(1, Screen.width) * 100))
                            onMoved: amount => window.prefs.values.consoleWidth = amount
                        }
                        LauncherSlider {
                            width: parent.width
                            label: "Height"; suffix: "% of the screen"
                            from: 20; to: 92; step: 1
                            value: window.prefs.values.consoleHeight || Math.min(92, Math.round(window.prefs.consoleTall / Math.max(1, Screen.height) * 100))
                            onMoved: amount => window.prefs.values.consoleHeight = amount
                        }
                        LauncherSlider {
                            width: parent.width
                            label: "Text size"; suffix: " px"
                            from: 10; to: 32; step: 1
                            value: window.prefs.values.consoleTextSize
                            onMoved: amount => window.prefs.values.consoleTextSize = amount
                        }
                        StyledText { text: "Font"; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption }
                        Flow {
                            width: parent.width
                            spacing: theme.spacing.xs
                            Repeater {
                                // Fixed-width fonts that are installed; "" leaves the choice to Eidos.
                                model: [""].concat(Qt.fontFamilies().filter(f => /^(Hack|Fira Code|Cascadia Code|Source Code Pro|.*\bMono)$/.test(f)))
                                Rectangle {
                                    id: fontChip
                                    required property string modelData
                                    readonly property bool chosen: window.prefs.values.consoleFont === modelData
                                    width: fontName.implicitWidth + 24; height: 30; radius: 15
                                    color: chosen ? theme.colors.accent : fontMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                    Text {
                                        id: fontName
                                        anchors.centerIn: parent
                                        text: fontChip.modelData || "Automatic"
                                        font.family: fontChip.modelData || Fonts.text
                                        font.pixelSize: theme.typography.caption
                                        color: fontChip.chosen ? theme.colors.background : theme.colors.primaryText
                                    }
                                    MouseArea { id: fontMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.prefs.values.consoleFont = fontChip.modelData }
                                }
                            }
                        }
                    }
                }

                // The font on the notch, island and bar.
                FontCard {
                    visible: window.page === 0 && !window.searching
                    width: parent.width
                    prefs: window.prefs
                }

                // Dock: the one dock (V2 engine promoted).
                Column {
                    id: dockV2Page
                    visible: window.current.title === "Dock" && !window.searching
                    width: parent.width
                    spacing: theme.spacing.md

                    readonly property var modeChoices: [["top", "Always on top", "Sits above every window", "arrow_upward"], ["auto", "Auto hide", "Hides until you push the mouse to its edge", "visibility"], ["bottom", "Always on bottom", "Sits behind every window", "swap_vert"], ["lift", "Hybrid", "Stays behind windows. The edge brings it in front until you move away", "window"], ["hybrid", "Hybrid bounce", "Drops behind windows and bounces back at the edge", "balanced"]]
                    readonly property var zoneChoices: [["left", "Left", "The left edge of the screen", "chevron_left"], ["bottom", "Bottom", "The bottom edge of the screen", "expand_more"], ["right", "Right", "The right edge of the screen", "chevron_right"]]
                    readonly property var backChoices: [["notch", "Notch", "Tucked into the top notch", "brightness_6"], ["island", "Island", "Floats as its own rounded panel", "window"], ["none", "None", "Shows only the icons", "do_not_disturb_on"]]
                    readonly property var launchStyleChoices: [["notch", "Notch / Morph", "Grows out of the dock with notch flares", "apps"], ["island", "Island", "A detached floating panel above the dock", "window"]]
                    readonly property var folderStyleChoices: [["notch", "Notch / Morph", "Opens inside the dock panel, flaring from the plate", "folder"], ["island", "Island", "A detached popup anchored to the folder icon", "window"]]
                    readonly property var v2Items: {
                        const raw = String(window.prefs.values.dockItems || "")
                        return raw.length > 0 ? raw.split(",").filter(s => s.length > 0) : []
                    }
                    function v2Has(kind) { return v2Items.includes(kind) }
                    function v2Toggle(kind) {
                        const list = v2Items
                        const at = list.indexOf(kind)
                        if (at >= 0) list.splice(at, 1)
                        else list.push(kind)
                        window.prefs.values.dockItems = list.join(",")
                    }
                    function v2AddSep() {
                        const list = v2Items
                        list.push("sep_" + Date.now() + "_" + Math.floor(Math.random() * 1000))
                        window.prefs.values.dockItems = list.join(",")
                    }

                    function setV2Engine(on) {
                        // Single dock: ON raises the dock (seeding a starter
                        // item list on first run); OFF lowers it.
                        if (on) {
                            window.prefs.values.dockEnabled = true
                            if (String(window.prefs.values.dockItems || "").length === 0)
                                window.prefs.values.dockItems = "launcher,peek"
                        } else {
                            window.prefs.values.dockEnabled = false
                        }
                    }

                    // General: turn the dock on or off.
                    Rectangle {
                        width: parent.width
                        height: v2General.y + v2General.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card

                        StyledText {
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            text: "General"
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                        }
                        Column {
                            id: v2General
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm
                            OptionRow {
                                icon: "window"
                                label: "Dock"
                                hint: window.prefs.values.dockEnabled === true ? "The dock is running" : "The dock is off"
                                checked: window.prefs.values.dockEnabled === true
                                onToggled: dockV2Page.setV2Engine(window.prefs.values.dockEnabled !== true)
                            }
                        }
                    }

                    // Which screen the dock lives on.
                    Rectangle {
                        width: parent.width
                        height: v2Screens.y + v2Screens.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card

                        StyledText {
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            text: "Screen"
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                        }
                        Column {
                            id: v2Screens
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm
                            OptionRow {
                                icon: "window"
                                label: "Single screen"
                                hint: "Shows the dock on one screen"
                                checked: window.prefs.values.dockMultiScreen !== true
                                onToggled: window.prefs.values.dockMultiScreen = false
                            }
                            OptionRow {
                                icon: "swap_horiz"
                                label: "Multiple screens"
                                hint: "Shows the dock across connected screens"
                                checked: window.prefs.values.dockMultiScreen === true
                                onToggled: window.prefs.values.dockMultiScreen = true
                            }
                        }
                    }

                    // How the dock sits against windows: one surface that swaps layer.
                    Rectangle {
                        width: parent.width
                        height: v2Modes.y + v2Modes.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card

                        StyledText {
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            text: "Modes"
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                        }
                        Column {
                            id: v2Modes
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm
                            Repeater {
                                model: dockV2Page.modeChoices
                                    OptionRow {
                                        required property var modelData
                                        icon: modelData[3]
                                        label: modelData[1]
                                        hint: modelData[2]
                                        checked: window.prefs.values.dockVisibility === modelData[0]
                                        onToggled: window.prefs.values.dockVisibility = modelData[0]
                                    }
                            }
                        }
                    }

                    // Where on the screen edge the pointer brings the dock back.
                    Rectangle {
                        width: parent.width
                        height: v2Zones.y + v2Zones.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card

                        StyledText {
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            text: "Launch zones"
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                        }
                        Column {
                            id: v2Zones
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm
                            Repeater {
                                model: dockV2Page.zoneChoices
                                    OptionRow {
                                        required property var modelData
                                        icon: modelData[3]
                                        label: modelData[1]
                                        hint: modelData[2]
                                        checked: window.prefs.values.dockRevealZone === modelData[0]
                                        onToggled: window.prefs.values.dockRevealZone = modelData[0]
                                    }
                            }
                        }
                    }

                    // What sits behind the dock: the notch, an island, or nothing.
                    Rectangle {
                        width: parent.width
                        height: v2Backs.y + v2Backs.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card

                        StyledText {
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            text: "Background"
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                        }
                        Column {
                            id: v2Backs
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm
                            Repeater {
                                model: dockV2Page.backChoices
                                    OptionRow {
                                        required property var modelData
                                        icon: modelData[3]
                                        label: modelData[1]
                                        hint: modelData[2]
                                        checked: window.prefs.values.dockBackground === modelData[0]
                                        onToggled: window.prefs.values.dockBackground = modelData[0]
                                    }
                            }
                            LauncherSlider {
                                width: parent.width
                                visible: (window.prefs.values.dockBackground || "notch") !== "none"
                                label: "Background padding"
                                suffix: " px"
                                from: 0
                                to: 40
                                step: 2
                                value: window.prefs.values.dockBackgroundPadding || 0
                                onMoved: amount => window.prefs.values.dockBackgroundPadding = amount
                            }
                        }
                    }

                    // App menu style: morphing notch or floating island.
                    Rectangle {
                        width: parent.width
                        height: v2LaunchCol.y + v2LaunchCol.implicitHeight + theme.spacing.md
                        radius: 20
                        color: theme.colors.card
                        Column {
                            id: v2LaunchCol
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm
                            StyledText {
                                text: "App menu"
                                color: theme.colors.primaryText
                                font.pixelSize: theme.typography.body
                            }
                            Repeater {
                                model: dockV2Page.launchStyleChoices
                                    OptionRow {
                                        required property var modelData
                                        icon: modelData[3]
                                        label: modelData[1]
                                        hint: modelData[2]
                                        checked: window.prefs.values.dockLauncherStyle === modelData[0]
                                        onToggled: window.prefs.values.dockLauncherStyle = modelData[0]
                                    }
                            }
                        }
                    }

                    // Folder popup style: morphing notch or floating island.
                    Rectangle {
                        width: parent.width
                        height: v2FolderCol.y + v2FolderCol.implicitHeight + theme.spacing.md
                        radius: 20
                        color: theme.colors.card
                        Column {
                            id: v2FolderCol
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm
                            StyledText {
                                text: "Folders"
                                color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                            }
                            Repeater {
                                model: dockV2Page.folderStyleChoices
                                    OptionRow {
                                        required property var modelData
                                        icon: modelData[3]
                                        label: modelData[1]
                                        hint: modelData[2]
                                        checked: window.prefs.values.dockFolderStyle === modelData[0]
                                        onToggled: window.prefs.values.dockFolderStyle = modelData[0]
                                    }
                            }
                        }
                    }

                    // How big the icons are, and whether they grow under the pointer.
                    Rectangle {
                        width: parent.width
                        height: v2SizeCol.y + v2SizeCol.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card

                        StyledText {
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            text: "Size & Magnification"
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                        }
                        Column {
                            id: v2SizeCol
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm
                            LauncherSlider {
                                width: parent.width
                                label: "Icon size"
                                suffix: " px"
                                from: 48
                                to: 128
                                step: 8
                                value: window.prefs.values.dockIconSize || 48
                                onMoved: amount => window.prefs.values.dockIconSize = amount
                            }
                            OptionRow {
                                icon: "photo_size_select_large"
                                label: "Magnification"
                                hint: "Icons grow smoothly under the pointer"
                                checked: window.prefs.values.dockMagnify === true
                                onToggled: window.prefs.values.dockMagnify = !window.prefs.values.dockMagnify
                            }
                            LauncherSlider {
                                width: parent.width
                                visible: window.prefs.values.dockMagnify === true
                                label: "Magnification strength"
                                suffix: " %"
                                from: 110
                                to: 200
                                step: 5
                                value: Math.round((window.prefs.values.dockMagnificationScale || 1.34) * 100)
                                onMoved: amount => window.prefs.values.dockMagnificationScale = amount / 100
                            }
                        }
                    }

                    // What sits on the dock besides your apps.
                    Rectangle {
                        width: parent.width
                        height: v2ItemsCol.y + v2ItemsCol.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card

                        StyledText {
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            text: "On the dock"
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                        }
                        Column {
                            id: v2ItemsCol
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm

                            OptionRow {
                                icon: "apps"
                                label: "App menu"
                                hint: "The tile that opens the app menu"
                                checked: window.prefs.values.dockShowLauncher === true
                                onToggled: window.prefs.values.dockShowLauncher = !window.prefs.values.dockShowLauncher
                            }
                            OptionRow {
                                icon: "visibility"
                                label: "Peek at Desktop"
                                hint: "The tile that clears the desktop"
                                checked: window.prefs.values.dockShowPeek === true
                                onToggled: window.prefs.values.dockShowPeek = !window.prefs.values.dockShowPeek
                            }
                            OptionRow {
                                icon: "window"
                                label: "Open windows"
                                hint: "Shows running apps that aren't pinned"
                                checked: window.prefs.values.dockShowOpenWindows !== false
                                onToggled: {
                                    const next = !(window.prefs.values.dockShowOpenWindows !== false)
                                    window.prefs.values.dockShowOpenWindows = next
                                    if (!next) window.prefs.values.dockAutoSeparator = false
                                }
                            }
                            OptionRow {
                                icon: "remove"
                                label: "Separator before open windows"
                                hint: "A gap between your apps and the running ones"
                                enabled: window.prefs.values.dockShowOpenWindows !== false
                                opacity: enabled ? 1 : 0.4
                                checked: window.prefs.values.dockAutoSeparator === true
                                onToggled: window.prefs.values.dockAutoSeparator = !window.prefs.values.dockAutoSeparator
                            }
                            Row {
                                width: parent.width
                                spacing: theme.spacing.sm
                                Rectangle {
                                    id: v2AddSep
                                    width: 160
                                    height: 40
                                    radius: theme.radius.sm
                                    color: v2AddSepMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                    border.width: 2
                                    border.color: "transparent"
                                    MouseArea {
                                        id: v2AddSepMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: dockV2Page.v2AddSep()
                                    }
                                    StyledText {
                                        anchors.centerIn: parent
                                        text: "Add separator"
                                        color: theme.colors.primaryText
                                        font.pixelSize: theme.typography.caption
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }
                            LauncherSlider {
                                width: parent.width
                                label: "App spacing"
                                suffix: " px"
                                from: 0
                                to: 32
                                step: 2
                                value: window.prefs.values.dockAppSpacing || 0
                                onMoved: amount => window.prefs.values.dockAppSpacing = amount
                            }
                        }
                    }

                    // Window previews: pictures of an app's open windows on hover.
                    Rectangle {
                        width: parent.width
                        height: v2Previews.y + v2Previews.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card

                        StyledText {
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            text: "Window previews"
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                        }
                        Column {
                            id: v2Previews
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm
                            OptionRow {
                                icon: "photo_size_select_large"
                                label: "Window previews"
                                hint: window.prefs.values.dockWindowPreviews !== false
                                    ? "Hover an app to see its windows, click to switch, X to close"
                                    : "Window previews are off"
                                checked: window.prefs.values.dockWindowPreviews !== false
                                onToggled: window.prefs.values.dockWindowPreviews = !(window.prefs.values.dockWindowPreviews !== false)
                            }
                        }
                    }

                    // Hover title pill: on/off plus colour and transparency for
                    // the pill background, its outline and the label text.
                    Rectangle {
                        id: titleCard
                        width: parent.width
                        height: titleRows.y + titleRows.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card

                        component TitleSwatchRow: Row {
                            id: tsr
                            property string prefKey: ""
                            width: parent.width
                            Gradient {
                                id: titleRainbow
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "#E5484D" }
                                GradientStop { position: 0.33; color: "#F5D90A" }
                                GradientStop { position: 0.66; color: "#30A46C" }
                                GradientStop { position: 1; color: "#3E63DD" }
                            }
                            Repeater {
                                model: window.backgrounds
                                Item {
                                    id: tsw
                                    required property var modelData
                                    readonly property bool custom: modelData.value === "custom"
                                    readonly property bool customVal: {
                                        const v = String(window.prefs.values[tsr.prefKey] || "")
                                        return v.length > 0 && !window.backgrounds.some(c => c.value === v)
                                    }
                                    readonly property bool chosen: custom ? customVal : String(window.prefs.values[tsr.prefKey] || "") === modelData.value
                                    width: tsr.width / window.backgrounds.length
                                    height: 52
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: 30; height: 30; radius: 15
                                        color: tsw.custom ? Accent.background : tsw.modelData.value === "wallpaper" ? Accent.darkTint : tsw.modelData.value
                                        gradient: tsw.custom && !tsw.chosen ? titleRainbow : null
                                        border.width: 2
                                        border.color: tsw.chosen ? theme.colors.accent : tswMouse.containsMouse ? theme.colors.secondaryText : theme.colors.outlineVariant
                                    }
                                    StyledText {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        text: tsw.modelData.label
                                        color: tsw.chosen ? theme.colors.accent : theme.colors.secondaryText
                                        font.pixelSize: theme.typography.caption
                                    }
                                    MouseArea {
                                        id: tswMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: window.pickTitleColour(tsr.prefKey, tsw.modelData.value)
                                    }
                                }
                            }
                        }

                        component TitleAlphaSlider: Item {
                            id: tas
                            property string prefKey: ""
                            width: parent.width
                            height: 52
                            readonly property real amount: Math.max(0, Math.min(100, window.prefs.values[tas.prefKey] || 0)) / 100
                            StyledText {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                text: "Transparency"
                                color: theme.colors.primaryText
                                font.pixelSize: theme.typography.caption
                            }
                            StyledText {
                                anchors.right: parent.right
                                anchors.top: parent.top
                                text: Math.round(tas.amount * 100) + "%"
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                            Rectangle {
                                id: tasTrack
                                x: 8
                                anchors.top: parent.top
                                anchors.topMargin: 32
                                width: parent.width - 16
                                height: 4
                                radius: 2
                                color: theme.colors.outlineVariant
                                Rectangle {
                                    width: tasTrack.width * tas.amount
                                    height: parent.height
                                    radius: parent.radius
                                    color: theme.colors.accent
                                }
                                Rectangle {
                                    x: tasTrack.width * tas.amount - width / 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14
                                    height: 14
                                    radius: 7
                                    color: theme.colors.primaryText
                                    border.width: 2
                                    border.color: theme.colors.accent
                                }
                            }
                            MouseArea {
                                x: tasTrack.x
                                y: tasTrack.y - 12
                                width: tasTrack.width
                                height: 28
                                cursorShape: Qt.PointingHandCursor
                                function setValue(mouseX) {
                                    const a = Math.max(0, Math.min(1, mouseX / width))
                                    window.prefs.values[tas.prefKey] = Math.round(a * 100)
                                }
                                onPressed: mouse => setValue(mouse.x)
                                onPositionChanged: mouse => { if (pressed) setValue(mouse.x) }
                            }
                        }

                        StyledText {
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            text: "Application titles"
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                        }
                        Column {
                            id: titleRows
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.sm

                            OptionRow {
                                icon: "apps"
                                label: "Application titles"
                                hint: window.prefs.values.dockTitleEnabled !== false ? "Hover an icon to see its name" : "Hover titles are off"
                                checked: window.prefs.values.dockTitleEnabled !== false
                                onToggled: window.prefs.values.dockTitleEnabled = !(window.prefs.values.dockTitleEnabled !== false)
                            }

                            OptionRow {
                                icon: "check"
                                label: "Follow default theme"
                                hint: "Matches the Look tab background colour with no outline"
                                enabled: window.prefs.values.dockTitleEnabled !== false
                                opacity: enabled ? 1 : 0.4
                                checked: window.prefs.values.dockTitleFollowTheme !== false
                                onToggled: window.prefs.values.dockTitleFollowTheme = !(window.prefs.values.dockTitleFollowTheme !== false)
                            }

                            Column {
                                id: titleGroups
                                width: parent.width
                                spacing: theme.spacing.md
                                enabled: window.prefs.values.dockTitleEnabled !== false
                                         && !(window.prefs.values.dockTitleFollowTheme !== false)
                                opacity: enabled ? 1 : 0.4

                                Column {
                                    width: parent.width
                                    spacing: theme.spacing.sm
                                    StyledText { text: "Title background"; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                                    TitleSwatchRow { prefKey: "dockTitleBgColor" }
                                    TitleAlphaSlider { prefKey: "dockTitleBgTransparency" }
                                }
                                Column {
                                    width: parent.width
                                    spacing: theme.spacing.sm
                                    StyledText { text: "Title outline"; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                                    TitleSwatchRow { prefKey: "dockTitleBorderColor" }
                                    TitleAlphaSlider { prefKey: "dockTitleBorderTransparency" }
                                }
                                Column {
                                    width: parent.width
                                    spacing: theme.spacing.sm
                                    StyledText { text: "Title text"; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                                    TitleSwatchRow { prefKey: "dockTitleTextColor" }
                                    TitleAlphaSlider { prefKey: "dockTitleTextTransparency" }
                                }
                            }
                        }
                    }

                    // Running indicator: dot or dash under open apps, with a
                    // colour and a distance from the icon toward the edge.
                    Rectangle {
                        id: indicatorCard
                        width: parent.width
                        height: indicatorRows.y + indicatorRows.height + theme.spacing.md
                        radius: 20
                        color: theme.colors.card

                        component IndicatorRow: Rectangle {
                            id: indicatorRow
                            property string label: ""
                            property string hint: ""
                            property string shape: "dot"
                            property bool checked: false
                            signal toggled()
                            width: parent.width
                            height: Math.max(64, irowText.implicitHeight + 20)
                            radius: 16
                            color: irowMouse.containsMouse ? theme.colors.notchRaised : "transparent"
                            MouseArea {
                                id: irowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: indicatorRow.toggled()
                            }
                            Rectangle {
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: 42; height: 42; radius: 14
                                color: theme.colors.notchRaised
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: indicatorRow.shape === "dash" ? 16 : 10
                                    height: indicatorRow.shape === "dash" ? 6 : 10
                                    radius: indicatorRow.shape === "dash" ? 3 : 5
                                    color: theme.colors.accent
                                }
                            }
                            Column {
                                id: irowText
                                anchors.left: parent.left; anchors.leftMargin: 68
                                anchors.right: irowToggle.left; anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                StyledText {
                                    width: parent.width
                                    wrapMode: Text.Wrap
                                    text: indicatorRow.label
                                    color: theme.colors.primaryText
                                    font.pixelSize: theme.typography.body
                                }
                                StyledText {
                                    width: parent.width
                                    wrapMode: Text.Wrap
                                    visible: indicatorRow.hint.length > 0
                                    text: indicatorRow.hint
                                    color: theme.colors.secondaryText
                                    font.pixelSize: theme.typography.caption
                                }
                            }
                            Toggle {
                                id: irowToggle
                                anchors.right: parent.right
                                anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                checked: indicatorRow.checked
                                onToggled: indicatorRow.toggled()
                            }
                        }
                        StyledText {
                            x: theme.spacing.lg
                            y: theme.spacing.md
                            text: "Running indicator"
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.body
                        }

                        Column {
                            id: indicatorRows
                            x: theme.spacing.lg
                            y: theme.spacing.md + 28
                            width: parent.width - x * 2
                            spacing: theme.spacing.md

                            IndicatorRow {
                                shape: "dot"
                                label: "Running indicator"
                                hint: "Shows a dot or dash next to open apps"
                                checked: window.prefs.values.dockIndicatorEnabled !== false
                                onToggled: window.prefs.values.dockIndicatorEnabled = !(window.prefs.values.dockIndicatorEnabled !== false)
                            }

                            Column {
                                width: parent.width
                                spacing: theme.spacing.md
                                enabled: window.prefs.values.dockIndicatorEnabled !== false
                                opacity: enabled ? 1 : 0.4

                                IndicatorRow {
                                    shape: "dot"
                                    label: "Dot"
                                    hint: "Small rounded dot"
                                    checked: (window.prefs.values.dockDotStyle || "dot") === "dot"
                                    onToggled: window.prefs.values.dockDotStyle = "dot"
                                }

                                IndicatorRow {
                                    shape: "dash"
                                    label: "Dash"
                                    hint: "Short pill under the icon"
                                    checked: window.prefs.values.dockDotStyle === "dash"
                                    onToggled: window.prefs.values.dockDotStyle = "dash"
                                }

                                Column {
                                    width: parent.width
                                    spacing: theme.spacing.sm
                                    StyledText { text: "Indicator colour"; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                                    TitleSwatchRow { prefKey: "dockDotColor" }
                                }

                                LauncherSlider {
                                    width: parent.width
                                    label: "Indicator distance"
                                    suffix: " px"
                                    from: 0
                                    to: 16
                                    step: 1
                                    value: window.prefs.values.dockIndicatorOffset || 0
                                    onMoved: amount => window.prefs.values.dockIndicatorOffset = amount
                                }
                            }
                        }
                    }
                }

                // Backup: make one, or put one back.
                BackupCard {
                    visible: window.current.title === "Backup" && !window.searching
                    width: parent.width
                    prefs: window.prefs
                }

                // About: what this is, the keys, and who made the parts.
                Column {
                    id: about
                    visible: window.current.title === "About" && !window.searching
                    width: parent.width
                    spacing: theme.spacing.md

                    component Card: Rectangle {
                        default property alias content: inner.data
                        width: about.width
                        height: inner.height + theme.spacing.md * 2
                        radius: 20
                        color: theme.colors.card
                        Column { id: inner; x: theme.spacing.md; y: theme.spacing.md; width: parent.width - x * 2; spacing: theme.spacing.xs }
                    }
                    component Line: Item {
                        property string name
                        property string value
                        property color tint: theme.colors.secondaryText
                        width: parent.width
                        height: 22
                        StyledText { anchors.verticalCenter: parent.verticalCenter; text: parent.name; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
                        StyledText { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: parent.value; color: parent.tint; font.pixelSize: theme.typography.status }
                    }
                    component Heading: StyledText { color: theme.colors.accent; font.pixelSize: theme.typography.caption; font.weight: Font.Bold; bottomPadding: 2 }

                    Card {
                        StyledText { text: "Eidos"; color: theme.colors.primaryText; font.pixelSize: 28; font.weight: Font.Bold }
                        StyledText { text: "Your desktop, given form."; color: theme.colors.accent; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
                        StyledText { width: parent.width; wrapMode: Text.Wrap; bottomPadding: theme.spacing.xs; text: "Eidos is a customizable desktop shell built around a unified, floating interface for status, apps, and system controls."; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
                        Line { name: "Version"; value: window.version }
                        Line { name: "Made by"; value: "Appaxaap" }
                        Line {
                            name: "GitHub"
                            value: window.repository
                            tint: theme.colors.accent
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Qt.openUrlExternally("https://" + window.repository) }
                        }
                        Line { name: "The name"; value: "Greek for form or shape" }
                    }
                    Card {
                        Heading { text: "Keyboard shortcuts" }
                        Repeater {
                            model: Shortcuts.list
                            Line { required property var modelData; name: modelData[0]; value: modelData[1] }
                        }
                    }
                    Card {
                        Heading { text: "Built with" }
                        Line { name: "Quickshell"; value: "Runs Eidos" }
                        Line { name: "Material Symbols"; value: "Google, Apache 2.0" }
                        Line { name: "Google Sans Flex font"; value: "Open Font License" }
                    }
                }

                // The city, typed here.
                Rectangle {
                    visible: !!window.current.cityKey && !window.searching
                    width: parent.width
                    height: 62 + (cityNote.text !== "" ? 22 : 0)
                    radius: 20
                    color: theme.colors.card
                    Rectangle {
                        x: theme.spacing.md; y: 12
                        width: parent.width - theme.spacing.md * 2
                        height: 38
                        radius: 19
                        color: theme.colors.notchRaised
                        border.width: city.activeFocus ? 1 : 0
                        border.color: theme.colors.accent
                        MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: city.forceActiveFocus() }
                        Glyph { x: 12; anchors.verticalCenter: parent.verticalCenter; code: window.current.textIcon || "location_on"; size: 18; color: theme.colors.secondaryText }
                        TextInput {
                            id: city
                            x: 38; width: parent.width - 52
                            anchors.verticalCenter: parent.verticalCenter
                            clip: true
                            readonly property string key: window.current.cityKey || "weatherCity"
                            onKeyChanged: text = window.prefs.values[key]
                            Component.onCompleted: text = window.prefs.values[key]
                            echoMode: window.current.secret && !activeFocus ? TextInput.Password : TextInput.Normal
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.status
                            font.family: Fonts.text
                            selectionColor: theme.colors.accent
                            onTextEdited: window.prefs.values[key] = text
                            Keys.onEscapePressed: window.dismissed()
                            StyledText { visible: city.text === "" && !city.activeFocus; text: window.current.textHint || "Your city, for example Berlin"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
                        }
                    }
                    StyledText {
                        id: cityNote
                        x: theme.spacing.md + 6; y: 56
                        text: city.key === "calendarLink" ? (!window.meetings || window.prefs.values.calendarLink.trim() === "" ? ""
                                : window.meetings.problem !== "" ? window.meetings.problem
                                : window.meetings.read ? "Calendar read. Meetings in the next day: " + window.meetings.nextDay : "Looking…")
                            : !window.weather || !window.prefs.values.weather || window.prefs.values.weatherCity.trim() === "" ? ""
                            : window.weather.problem !== "" ? window.weather.problem
                            : window.weather.ready ? "Found " + window.weather.place + ", " + window.weather.degrees + window.weather.unit : "Looking…"
                        color: theme.colors.secondaryText
                        font.pixelSize: theme.typography.caption
                    }
                }

                // Click a name to use it; the play button only previews.
                Rectangle {
                    visible: !!window.current.soundKey && !window.searching
                    enabled: !(window.current.soundKey === "shutterSound" && window.prefs.values.screenshotTool === "kde")
                    opacity: enabled ? 1 : 0.4
                    width: parent.width
                    height: soundRows.height + theme.spacing.xs * 2
                    radius: 20
                    color: theme.colors.card

                    Column {
                        id: soundRows
                        x: theme.spacing.xs
                        y: theme.spacing.xs
                        width: parent.width - theme.spacing.xs * 2
                        Repeater {
                            model: window.current.soundKey === "shutterSound" ? window.shutters : window.sounds
                            Rectangle {
                                id: sound
                                required property var modelData
                                readonly property bool chosen: window.prefs.values[window.current.soundKey] === modelData.file
                                width: soundRows.width
                                height: 40
                                radius: theme.radius.sm
                                color: soundMouse.containsMouse ? theme.colors.notchRaised : "transparent"
                                MouseArea {
                                    id: soundMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { window.prefs.values[window.current.soundKey] = sound.modelData.file; window.notifications.playSound(sound.modelData.file) }
                                }
                                StyledText {
                                    x: theme.spacing.md
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: sound.modelData.label
                                    color: sound.chosen ? theme.colors.accent : theme.colors.primaryText
                                    font.pixelSize: theme.typography.body
                                    font.weight: sound.chosen ? Font.DemiBold : Font.Normal
                                }
                                Glyph {
                                    anchors.right: preview.left; anchors.rightMargin: theme.spacing.md
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: sound.chosen
                                    code: "check"
                                    size: 18
                                    color: theme.colors.accent
                                }
                                IconButton {
                                    id: preview
                                    anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitWidth: 30; implicitHeight: 30
                                    iconSize: 16
                                    code: "play_arrow"
                                    onClicked: window.notifications.playSound(sound.modelData.file)
                                }
                            }
                        }
                    }
                }
            }
        }
        }
    }
}
