pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../ui"
import "../../ui/components"

// Experiment: Settings as a panel that opens out of the notch. Search on top,
// then a tile for each topic; a tile opens that topic's options in a list.
FocusScope {
    id: root
    required property var prefs
    required property var notifications
    property bool panelOpen: false
    signal dismissed()
    property int category: -1
    property string query: ""
    readonly property bool searching: query.trim() !== ""
    readonly property var v: prefs.values
    // The panel grows and shrinks with what it shows.
    readonly property int homeHeight: bar.height + theme.spacing.md + Math.ceil((categories.length + 1) / 3) * 92
    readonly property int listHeight: bar.height + theme.spacing.md + (searching ? 0 : 40) + Math.min(list.height, 440)
    implicitHeight: searching || category >= 0 ? Math.max(listHeight, 150) : homeHeight
    Theme { id: theme }

    function reset() { category = -1; field.text = ""; field.forceActiveFocus(); prefs.checkLockScreen() }

    readonly property var sounds: [["notification", "Lo-fi"], ["glass", "Glass"], ["pop", "Pop"], ["marimba", "Marimba"], ["chime", "Chime"]]
    readonly property var shutters: [["shutter", "Soft click"], ["camera", "Camera"], ["lofi-tape", "Lo-fi tape"], ["lofi-keys", "Lo-fi keys"], ["lofi-vinyl", "Lo-fi vinyl"], ["lofi-drop", "Lo-fi drop"]]
    readonly property var backgrounds: [["#000000", "Black"], ["#141417", "Graphite"], ["#0D1526", "Navy"], ["#0B1C17", "Forest"], ["#1B1024", "Plum"], ["#220E14", "Wine"], ["wallpaper", "Accent"], ["custom", "Custom"]]
    readonly property bool customBackground: !backgrounds.some(b => b[0] === v.background)
    Process {
        id: colourPicker
        command: ["kdialog", "--title", "Choose a background colour", "--getcolor", "--default", Accent.background.toString()]
        stdout: StdioCollector { onStreamFinished: { const picked = text.trim(); if (/^#[0-9a-f]{6}$/i.test(picked)) root.v.background = picked } }
    }

    // t: switch, choice, sound, background, text. needs: switches that must be on.
    // style: only for that style. offBar: hidden while the bar shows the meters.
    readonly property var categories: [
        { title: "Look", icon: "brightness_6", rows: [
            { t: "choice", preview: "style", key: "style", via: "style", label: "Style", choices: [["notch", "Notch"], ["island", "Island"], ["bar", "Bar"]] },
            { t: "background", label: "Background colour" },
            { t: "switch", key: "barSpread", label: "Use the whole width of the bar", hint: "Off puts everything together in the middle", style: "bar" },
            { t: "switch", key: "slimBars", label: "Slim bar on other monitors" },
            { t: "switch", key: "corners", label: "Round screen corners" },
            { t: "switch", key: "reduceMotion", label: "Reduce motion" },
            { t: "switch", key: "modernSettings", label: "Modern settings", hint: "On opens settings out of the notch. Off opens a window" },
            { t: "switch", key: "wallpaperAccent", label: "Match colours to your wallpaper", hint: "Off uses the colour set in KDE" },
            { t: "switch", key: "pinsAtSide", label: "Favourite apps beside the app menu" } ] },
        { title: "Show or hide", icon: "apps", rows: [
            { t: "switch", key: "media", label: "Music and video player" },
            { t: "switch", key: "mediaTitle", label: "Name of the song or video", needs: ["media"] },
            { t: "switch", key: "mediaButtons", label: "Previous, play and next buttons", needs: ["media"] },
            { t: "switch", key: "clock", label: "Clock" },
            { t: "switch", key: "clock24", label: "24-hour clock", hint: "Shows 14:30 instead of 2:30 PM", needs: ["clock"] },
            { t: "switch", key: "workspaces", label: "Desktop dots" },
            { t: "switch", key: "notifications", label: "Notifications" },
            { t: "switch", key: "liveActivities", label: "Downloads and long commands", hint: "Progress, then Done or Failed" },
            { t: "switch", key: "privacyDots", label: "Camera and screen sharing dots", hint: "Shows which app is using them" },
            { t: "switch", key: "notificationsAside", label: "Notifications beside quick settings", needs: ["notifications"] },
            { t: "preview", style: "bar" }
            ] },
        { title: "PC usage", icon: "monitoring", rows: [
            { t: "switch", key: "monitor", label: "Show PC usage", hint: "Off hides it everywhere" },
            { t: "switch", key: "monitorCpu", label: "Processor", needs: ["monitor"] },
            { t: "switch", key: "monitorRam", label: "Memory", needs: ["monitor"] },
            { t: "switch", key: "monitorDisk", label: "Disk space", needs: ["monitor"] },
            { t: "switch", key: "monitorNetwork", label: "Network speed", needs: ["monitor"] },
            { t: "switch", key: "monitorBar", label: "On the top bar", needs: ["monitor"], style: "bar" },
            { t: "switch", key: "monitorControls", label: "In quick settings", needs: ["monitor"], offBar: true },
            { t: "switch", key: "monitorLauncher", label: "In the app menu", needs: ["monitor"], offBar: true },
            { t: "switch", key: "monitorAtBottom", label: "At the bottom of the app menu", needs: ["monitor", "monitorLauncher"], offBar: true } ] },
        { title: "Windows", icon: "window", rows: [
            { t: "choice", preview: "altTab", key: "altTab", label: "Alt + Tab", apply: "applySwitcher", choices: [["cards", "Cards"], ["drop", "Drop down"], ["kde", "KDE's own"]] },
            { t: "choice", preview: "overview", key: "overview", label: "Overview (top left corner, Windows + W)", apply: "applyOverview", choices: [["eidos", "Eidos"], ["kde", "KDE's own"]] } ] },
        { title: "Lock screen", icon: "lock", rows: [
            { t: "choice", preview: "lock", key: "lockScreen", via: "lockScreen", label: "Design", hint: "A change shows the next time you lock", apply: "applyLockScreen", choices: [["classic", "Classic"], ["island", "Island"]] } ] },
        { title: "Screenshots", icon: "crop", rows: [
            { t: "choice", preview: "shot", key: "screenshotTool", label: "Tool", choices: [["eidos", "Eidos"], ["kde", "KDE's Spectacle"]] },
            { t: "switch", key: "screenshotSound", label: "Play a sound when you capture", eidosOnly: true },
            { t: "switch", key: "recordSound", label: "Record computer sound", eidosOnly: true },
            { t: "switch", key: "recordMic", label: "Record the microphone", eidosOnly: true },
            { t: "sound", key: "shutterSound", label: "Capture sound", files: "shutters", eidosOnly: true } ] },
        { title: "Sounds", icon: "notifications", rows: [
            { t: "switch", key: "notificationSound", label: "Play a sound for notifications" },
            { t: "sound", key: "sound", label: "Notification sound", files: "sounds" } ] },
        { title: "Mouse", icon: "mouse", rows: [
            { t: "switch", key: "hoverOpen", label: "Open when the mouse rests on it" },
            { t: "switch", key: "autohide", label: "Hide when not in use", hint: "Push the mouse to the top edge to bring it back. Not for the bar" },
            { t: "switch", key: "reserveSpace", label: "Keep windows below the top" } ] },
        { title: "Weather", icon: "partly_cloudy_day", rows: [
            { t: "switch", key: "weather", label: "Show the weather", hint: "Only the city name is sent, to Open-Meteo" },
            { t: "switch", key: "weatherFahrenheit", label: "Use Fahrenheit" },
            { t: "text", key: "weatherCity", label: "City" } ] },
        { title: "Calendar", icon: "calendar_month", rows: [
            { t: "text", key: "calendarLink", label: "Link", secret: true },
            { t: "switch", key: "calendarAgenda", label: "Show the day's agenda", hint: "Click a day in the calendar to see its events", needs: ["calendarLink"] },
            { t: "switch", key: "calendarDots", label: "Mark days with events", needs: ["calendarLink"] } ] },
        { title: "Clipboard", icon: "content_paste", rows: [
            { t: "switch", key: "clipboardMemory", label: "Keep unpinned items in memory only", hint: "Never saved to disk, and gone when you log out. Pinned items stay on disk" },
              { t: "switch", key: "clipboardClearOnLock", label: "Clear when the screen locks", hint: "Pinned items stay" } ] },
        { title: "Password box", icon: "lock", rows: [
            { t: "switch", key: "polkitBox", label: "Use the Eidos password box", hint: "Off gives you KDE's box back" } ] }
    ]

    readonly property var sampleTime: Qt.formatTime(new Date(2026, 0, 1, 14, 41), v.clock24 ? "HH:mm" : "hh:mm ap").split(" ")[0].split(":")
    // Plays a sound right here, so a click always gives a sound.
    function play(name) {
        const file = name === "camera" ? "/usr/share/sounds/freedesktop/stereo/camera-shutter.oga" : Quickshell.shellPath("sounds/" + name + ".wav")
        Quickshell.execDetached(["timeout", "5", "pw-play", file])
    }
    // A short line under each tile that follows the settings as they change.
    function status(title) {
        switch (title) {
        case "Look": return prefs.style.charAt(0).toUpperCase() + prefs.style.slice(1)
        case "Show or hide": return [v.clock, v.media, v.workspaces, v.notifications].filter(x => x).length + " of 4 shown"
        case "PC usage": return v.monitor ? "On" : "Off"
        case "Windows": return v.altTab === "kde" ? "KDE's Alt+Tab" : "Eidos Alt+Tab"
        case "Lock screen": return prefs.lockScreen === "island" ? "Island" : "Classic"
        case "Screenshots": return v.screenshotTool === "kde" ? "Spectacle" : "Eidos"
        case "Sounds": return v.notificationSound ? "On" : "Muted"
        case "Mouse": return v.autohide ? "Hides when idle" : "Always visible"
        case "Calendar": return v.calendarLink ? "Linked" : "No link yet"
        case "Weather": return v.weather ? (v.weatherCity || "No city yet") : "Off"
        case "Clipboard": return v.clipboardMemory ? "Memory only" : "Saved"
        case "Password box": return v.polkitBox ? "Eidos" : "KDE's"
        }
        return ""
    }
    function visibleRow(r) { return (!r.style || r.style === prefs.style) && !(r.offBar && prefs.style === "bar") }
    readonly property var results: {
        const q = query.trim().toLowerCase()
        if (q === "") return []
        return categories.reduce((all, c) => all.concat(c.rows.map(r => Object.assign({ from: c.title }, r))), [])
            .filter(r => visibleRow(r) && r.t !== "background" && r.t !== "preview" && (r.label + " " + (r.hint || "") + " " + r.from).toLowerCase().includes(q))
    }
    readonly property var shown: searching ? results : category >= 0 && category < categories.length ? categories[category].rows.filter(visibleRow) : []

    // ---- search ----
    Rectangle {
        id: bar
        width: parent.width; height: 42; radius: 21
        color: theme.colors.card
        Glyph { x: 14; anchors.verticalCenter: parent.verticalCenter; code: "search"; size: 17; color: theme.colors.secondaryText }
        TextInput {
            id: field
            x: 42; width: parent.width - 60
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.status
            font.family: Fonts.text
            selectionColor: theme.colors.accent
            onTextChanged: root.query = text
            Keys.onEscapePressed: { if (text !== "") text = ""; else if (root.category >= 0) root.category = -1; else root.dismissed() }
            StyledText { visible: field.text === "" && !field.activeFocus; text: "Search settings"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
        }
    }

    // ---- topic tiles ----
    readonly property bool homeShown: !searching && category < 0
    Grid {
        visible: opacity > 0
        opacity: root.homeShown ? 1 : 0
        x: root.homeShown ? 0 : -36
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        y: bar.height + theme.spacing.md
        width: parent.width
        columns: 3
        spacing: 8
        Repeater {
            model: root.categories
            Rectangle {
                id: tile
                required property var modelData
                required property int index
                width: (root.width - 16) / 3; height: 84; radius: 18
                color: tileMouse.containsMouse ? theme.colors.notchHover : theme.colors.card
                scale: tileMouse.pressed ? 0.95 : tileMouse.containsMouse ? 1.04 : 1
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: 140 } }
                opacity: 0
                property bool entranceStarted: false
                function enter() { entranceStarted = true; tileIn.restart() }
                SequentialAnimation {
                    id: tileIn
                    PropertyAction { target: tile; property: "opacity"; value: 0 }
                    PauseAnimation { duration: 30 + tile.index * 28 }
                    NumberAnimation { target: tile; property: "opacity"; to: 1; duration: 240; easing.type: Easing.OutCubic }
                }
                Component.onCompleted: if (root.panelOpen && !tile.entranceStarted) tile.enter()
                Connections {
                    target: root
                    function onPanelOpenChanged() { if (root.panelOpen && !tile.entranceStarted) tile.enter() }
                    function onHomeShownChanged() { if (root.homeShown) tile.enter() }
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 4
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; code: tile.modelData.icon; size: 20; color: theme.colors.accent; scale: tileMouse.containsMouse ? 1.15 : 1; Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } } }
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: tile.modelData.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; width: tile.width - 12; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.status(tile.modelData.title); color: theme.colors.secondaryText; font.pixelSize: 10 }
                }
                MouseArea { id: tileMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.category = tile.index }
            }
        }
        // About
        Rectangle {
            width: (root.width - 16) / 3; height: 84; radius: 18
            color: aboutMouse.containsMouse ? theme.colors.notchHover : theme.colors.card
            Column {
                anchors.centerIn: parent
                spacing: 6
                Glyph { anchors.horizontalCenter: parent.horizontalCenter; code: "person"; size: 20; color: theme.colors.accent }
                StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: "About"; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
            }
            MouseArea { id: aboutMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.category = root.categories.length }
        }
    }

    // ---- a topic's options, or search results ----
    Item {
        visible: opacity > 0
        opacity: root.homeShown ? 0 : 1
        x: root.homeShown ? 36 : 0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        y: bar.height + theme.spacing.md
        width: parent.width
        height: parent.height - y

        Row {
            id: head
            visible: !root.searching
            height: 30
            spacing: 8
            Rectangle {
                width: 30; height: 30; radius: 15
                color: backMouse.containsMouse ? theme.colors.notchHover : theme.colors.card
                Glyph { anchors.centerIn: parent; code: "arrow_back"; size: 16; color: theme.colors.primaryText }
                MouseArea { id: backMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.category = -1 }
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.category < 0 ? "" : root.category >= root.categories.length ? "About" : root.categories[root.category].title
                color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.DemiBold
            }
        }
        StyledText {
            visible: root.searching && root.results.length === 0
            text: "Nothing matches that."; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status
        }

        Flickable {
            id: scroller
            y: head.visible ? head.height + 10 : 0
            width: parent.width
            height: parent.height - y
            contentHeight: list.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: list
                width: scroller.width
                spacing: 8
                Repeater {
                    model: root.category > root.categories.length - 1 && !root.searching ? [] : root.shown
                    Item {
                        id: row
                        required property var modelData
                        required property int index
                        width: list.width
                        height: rowBox.height
                        opacity: 0
                        transform: Translate { id: rowSlide; y: 14 }
                        // Rows rise in one after the other each time a topic opens.
                        function play() { rowIn.restart() }
                        SequentialAnimation {
                            id: rowIn
                            running: true
                            PropertyAction { target: row; property: "opacity"; value: 0 }
                            PropertyAction { target: rowSlide; property: "y"; value: 14 }
                            PauseAnimation { duration: 40 + Math.min(row.index, 8) * 35 }
                            ParallelAnimation {
                                NumberAnimation { target: row; property: "opacity"; to: 1; duration: 220; easing.type: Easing.OutCubic }
                                NumberAnimation { target: rowSlide; property: "y"; to: 0; duration: 280; easing.type: Easing.OutCubic }
                            }
                        }
                        Connections { target: root; function onCategoryChanged() { row.play() } function onQueryChanged() { row.play() } }
                        Item {
                            id: rowBox
                            width: parent.width
                            height: swL.active ? swL.height : chL.active ? chL.height : sdL.active ? sdL.height : bgL.active ? bgL.height : pvL.active ? pvL.height : txL.height
                            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            Loader { id: swL; width: parent.width; active: row.modelData.t === "switch"; sourceComponent: Component { SwitchRow { r: row.modelData } } }
                            Loader { id: chL; width: parent.width; active: row.modelData.t === "choice"; sourceComponent: Component { ChoiceRow { r: row.modelData } } }
                            Loader { id: sdL; width: parent.width; active: row.modelData.t === "sound"; sourceComponent: Component { SoundRow { r: row.modelData } } }
                            Loader { id: bgL; width: parent.width; active: row.modelData.t === "background"; sourceComponent: Component { BackgroundRow {} } }
                            Loader { id: pvL; width: parent.width; active: row.modelData.t === "preview"; sourceComponent: Component { BarPreview { prefs: root.prefs } } }
                            Loader { id: txL; width: parent.width; active: row.modelData.t === "text"; sourceComponent: Component { TextRow { r: row.modelData } } }
                        }
                    }
                }
                // About
                Column {
                    visible: !root.searching && root.category === root.categories.length
                    width: parent.width
                    spacing: 8
                    Rectangle {
                        width: parent.width; height: 118; radius: 18; color: theme.colors.card
                        Column {
                            x: 16; y: 14; width: parent.width - 32; spacing: 4
                            StyledText { text: "Eidos"; color: theme.colors.primaryText; font.pixelSize: 24; font.weight: Font.Bold }
                            StyledText { text: "Your desktop, given form."; color: theme.colors.accent; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
                            StyledText { text: "Version " + (versionFile.loaded ? versionFile.text().trim().replace(/^v/, "") : "development"); color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
                            StyledText {
                                text: "github.com/Appaxaap/Eidos"; color: theme.colors.accent; font.pixelSize: theme.typography.status
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Qt.openUrlExternally("https://github.com/Appaxaap/Eidos") }
                            }
                        }
                    }
                }
            }
        }
    }
    FileView { id: versionFile; path: Quickshell.shellPath("version"); printErrors: false }

    // ---- row kinds ----
    component SwitchRow: Rectangle {
            id: sw
            required property var r
            readonly property bool usable: (r.needs || []).every(k => root.v[k]) && !(r.eidosOnly && root.v.screenshotTool === "kde")
            readonly property bool on: !!root.v[r.key]
            height: r.hint || r.from ? 56 : 44; radius: 14
            color: swMouse.containsMouse && usable ? theme.colors.notchHover : theme.colors.card
            opacity: usable ? 1 : 0.4
            Column {
                x: 16; width: parent.width - 80
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                StyledText { width: parent.width; elide: Text.ElideRight; text: sw.r.label; color: theme.colors.primaryText; font.pixelSize: theme.typography.status }
                StyledText { visible: text !== ""; width: parent.width; elide: Text.ElideRight; text: sw.r.from ? sw.r.from + (sw.r.hint ? ", " + sw.r.hint : "") : (sw.r.hint || ""); color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            }
            Toggle { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; checked: sw.on; onToggled: if (sw.usable) root.v[sw.r.key] = !sw.on }
            MouseArea { id: swMouse; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: if (sw.usable) root.v[sw.r.key] = !sw.on }
        }
    // A small picture of a screen, so each choice shows what it does.
    component MiniScreen: Rectangle {
        id: mini
        required property string kind
        readonly property string group: kind.split(":")[0]
        readonly property string val: kind.split(":")[1]
        radius: 5; color: "#3a3a44"; clip: true
        // Look: the top edge and what hangs from it.
        Rectangle {
            visible: mini.group === "style"
            anchors.horizontalCenter: parent.horizontalCenter
            y: mini.val === "island" ? 4 : 0
            width: mini.val === "bar" ? parent.width : parent.width * 0.4
            height: mini.val === "bar" ? 8 : 11
            color: "black"
            topLeftRadius: mini.val === "island" ? 6 : 0
            topRightRadius: topLeftRadius
            bottomLeftRadius: mini.val === "bar" ? 0 : 6
            bottomRightRadius: bottomLeftRadius
        }
        // Alt + Tab: cards across the middle.
        Rectangle {
            visible: mini.group === "altTab" && mini.val === "cards"
            anchors.centerIn: parent
            width: parent.width - 14; height: 26; radius: 5; color: "black"
            Row { anchors.centerIn: parent; spacing: 4
                Repeater { model: 3; Rectangle { required property int index; width: (mini.width - 40) / 3; height: 18; radius: 3; color: index === 1 ? theme.colors.accent : "#55555f" } } }
        }
        // Alt + Tab: one big preview from the top.
        Rectangle {
            visible: mini.group === "altTab" && mini.val === "drop"
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width * 0.6; height: parent.height - 6
            bottomLeftRadius: 8; bottomRightRadius: 8; color: "black"
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 5; width: parent.width - 14; height: parent.height - 20; radius: 3; color: "#55555f" }
            Row { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; spacing: 4
                Repeater { model: 4; Rectangle { required property int index; width: 6; height: 6; radius: 2; color: index === 1 ? theme.colors.accent : "#8b8b93" } } }
        }
        // Alt + Tab: the tall list down the side.
        Rectangle {
            visible: mini.group === "altTab" && mini.val === "kde"
            width: parent.width * 0.3; height: parent.height; radius: 4; color: "black"
            Column { anchors.centerIn: parent; spacing: 4
                Repeater { model: 3; Rectangle { required property int index; width: mini.width * 0.3 - 10; height: 12; radius: 3; color: index === 0 ? theme.colors.accent : "#55555f" } } }
        }
        // Overview: Eidos drops one panel, KDE fills the screen.
        Rectangle {
            visible: mini.group === "overview"
            anchors.horizontalCenter: parent.horizontalCenter
            width: mini.val === "eidos" ? parent.width * 0.75 : parent.width
            height: mini.val === "eidos" ? parent.height - 8 : parent.height
            bottomLeftRadius: 8; bottomRightRadius: 8
            color: mini.val === "eidos" ? "black" : "#26262c"
            Row { anchors.horizontalCenter: parent.horizontalCenter; y: 5; spacing: 4
                Repeater { model: 4; Rectangle { required property int index; width: 16; height: 9; radius: 2; color: index === 0 ? theme.colors.accent : "#55555f" } } }
            Row { anchors.horizontalCenter: parent.horizontalCenter; y: 20; spacing: mini.val === "eidos" ? 4 : 8
                Repeater { model: 3; Rectangle { required property int index; width: mini.val === "eidos" ? 22 : 34; height: mini.val === "eidos" || index !== 1 ? 17 : 24; radius: 2; color: "#83838C" } } }
        }
        // Lock screen: Island is a pill with a big clock, Classic puts a picture between the hours and minutes.
        Item {
            visible: mini.group === "lock" && mini.val === "island"
            anchors.fill: parent
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 5; width: 34; height: 11; radius: 6; color: "black"
                Row { anchors.centerIn: parent; spacing: 2; Repeater { model: 4; Rectangle { width: 4; height: 4; radius: 2; color: "white" } } } }
            StyledText { anchors.horizontalCenter: parent.horizontalCenter; y: 19; text: root.sampleTime.join(":"); color: "white"; font.pixelSize: 26; font.weight: Font.Black }
        }
        Item {
            visible: mini.group === "lock" && mini.val === "classic"
            anchors.fill: parent
            Row { anchors.horizontalCenter: parent.horizontalCenter; y: 5; spacing: 5
                StyledText { text: root.sampleTime[0]; color: "white"; font.pixelSize: 26; font.weight: Font.Light }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; radius: 10; color: theme.colors.accent }
                StyledText { text: root.sampleTime[1]; color: "white"; font.pixelSize: 26; font.weight: Font.Light } }
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 42; width: 50; height: 9; radius: 5; color: "black" }
        }
        // Screenshots: Eidos draws a selection with its buttons, KDE opens its own window.
        Item {
            visible: mini.group === "shot" && mini.val === "eidos"
            anchors.fill: parent
            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 7; width: parent.width * 0.5; height: 26; color: "#55555f"; border.width: 2; border.color: theme.colors.accent }
            Rectangle { x: parent.width * 0.75 - width; y: 38; width: 36; height: 9; radius: 5; color: "black" }
        }
        Rectangle {
            visible: mini.group === "shot" && mini.val === "kde"
            anchors.centerIn: parent
            width: parent.width * 0.7; height: parent.height - 10; radius: 3; color: "black"
            Rectangle { x: 4; y: 4; width: parent.width * 0.6; height: parent.height - 8; color: "#55555f" }
            Column { anchors.right: parent.right; anchors.rightMargin: 4; y: 5; spacing: 4
                Repeater { model: 4; Rectangle { width: 20; height: 5; radius: 2; color: "#83838C" } } }
        }
    }
    component ChoiceRow: Rectangle {
            id: ch
            required property var r
            readonly property string current: r.via ? root.prefs[r.via] : root.v[r.key]
            readonly property int optHeight: r.preview ? 96 : 34
            height: 44 + (r.hint || r.from ? 14 : 0) + 8 + optHeight; radius: 14
            color: theme.colors.card
            StyledText { x: 16; y: 12; text: ch.r.label; color: theme.colors.primaryText; font.pixelSize: theme.typography.status }
            StyledText { visible: text !== ""; x: 16; y: 30; text: ch.r.from ? ch.r.from + (ch.r.hint ? ", " + ch.r.hint : "") : (ch.r.hint || ""); color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            Row {
                x: 12; y: parent.height - ch.optHeight - 10
                width: parent.width - 24
                spacing: 6
                Repeater {
                    model: ch.r.choices
                    Rectangle {
                        id: opt
                        required property var modelData
                        readonly property bool chosen: ch.current === modelData[0]
                        width: (parent.width - 6 * (ch.r.choices.length - 1)) / ch.r.choices.length; height: ch.optHeight; radius: ch.r.preview ? 14 : 17
                        border.width: ch.r.preview ? 2 : 0
                        border.color: chosen ? theme.colors.accent : "transparent"
                        Behavior on border.color { ColorAnimation { duration: 160 } }
                        color: ch.r.preview ? (optMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised) : chosen ? theme.colors.accent : optMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                        Behavior on color { ColorAnimation { duration: 160 } }
                        scale: optMouse.pressed ? 0.94 : 1
                        Behavior on scale { NumberAnimation { duration: 100 } }
                        MiniScreen {
                            visible: ch.r.preview !== undefined
                            x: 6; y: 6; width: parent.width - 12; height: 58
                            kind: (ch.r.preview || "none") + ":" + opt.modelData[0]
                        }
                        StyledText {
                            x: 0; width: parent.width
                            y: ch.r.preview ? 70 : (parent.height - height) / 2
                            horizontalAlignment: Text.AlignHCenter
                            text: opt.modelData[1]; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold
                            color: ch.r.preview ? (opt.chosen ? theme.colors.accent : theme.colors.primaryText) : opt.chosen ? theme.colors.background : theme.colors.primaryText
                        }
                        MouseArea {
                            id: optMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.v[ch.r.key] = opt.modelData[0]; if (ch.r.apply) root.prefs[ch.r.apply]() }
                        }
                    }
                }
            }
        }
    component SoundRow: Rectangle {
            id: sd
            required property var r
            readonly property var files: r.files === "shutters" ? root.shutters : root.sounds
            height: 44 + Math.ceil(files.length / 3) * 40 + 6; radius: 14
            color: theme.colors.card
            opacity: r.eidosOnly && root.v.screenshotTool === "kde" ? 0.4 : 1
            StyledText { x: 16; y: 12; text: sd.r.label; color: theme.colors.primaryText; font.pixelSize: theme.typography.status }
            Flow {
                x: 12; y: 40; width: parent.width - 24; spacing: 6
                Repeater {
                    model: sd.files
                    Rectangle {
                        id: snd
                        required property var modelData
                        readonly property bool chosen: root.v[sd.r.key] === modelData[0]
                        width: (parent.width - 12) / 3; height: 34; radius: 17
                        color: chosen ? theme.colors.accent : sndMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                        Behavior on color { ColorAnimation { duration: 160 } }
                        scale: sndMouse.pressed ? 0.94 : 1
                        Behavior on scale { NumberAnimation { duration: 100 } }
                        // Click a name to use it and hear it. The play button only previews.
                        MouseArea {
                            id: sndMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { root.v[sd.r.key] = snd.modelData[0]; root.play(snd.modelData[0]); ring.restart() }
                        }
                        StyledText { x: 12; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40; elide: Text.ElideRight; text: snd.modelData[1]; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold; color: snd.chosen ? theme.colors.background : theme.colors.primaryText }
                        Rectangle {
                            id: playDot
                            anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                            width: 26; height: 26; radius: 13
                            color: playMouse.containsMouse ? Qt.rgba(0, 0, 0, 0.35) : Qt.rgba(0, 0, 0, 0.18)
                            scale: playMouse.pressed ? 0.85 : 1
                            Behavior on scale { NumberAnimation { duration: 90 } }
                            SequentialAnimation on opacity { id: ring; running: false
                                NumberAnimation { to: 0.35; duration: 90 }
                                NumberAnimation { to: 1; duration: 320; easing.type: Easing.OutCubic } }
                            Glyph { anchors.centerIn: parent; code: "play_arrow"; size: 16; color: snd.chosen ? theme.colors.background : theme.colors.primaryText }
                            MouseArea { id: playMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.play(snd.modelData[0]); ring.restart() } }
                        }
                    }
                }
            }
        }
    component BackgroundRow: Rectangle {
            id: bg
            height: 186; radius: 14
            color: theme.colors.card
            StyledText { x: 16; y: 12; text: "Background colour"; color: theme.colors.primaryText; font.pixelSize: theme.typography.status }
            Row {
                x: 12; y: 40; width: parent.width - 24
                Repeater {
                    model: root.backgrounds
                    Item {
                        id: dot
                        required property var modelData
                        readonly property bool custom: modelData[0] === "custom"
                        readonly property bool chosen: custom ? root.customBackground : root.v.background === modelData[0]
                        width: (parent.width) / root.backgrounds.length; height: 48
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 28; height: 28; radius: 14
                            color: dot.custom ? Accent.background : dot.modelData[0] === "wallpaper" ? Accent.darkTint : dot.modelData[0]
                            border.width: 2
                            border.color: dot.chosen ? theme.colors.accent : dotMouse.containsMouse ? theme.colors.secondaryText : theme.colors.outlineVariant
                        }
                        StyledText { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; text: dot.modelData[1]; color: dot.chosen ? theme.colors.accent : theme.colors.secondaryText; font.pixelSize: 10 }
                        MouseArea {
                            id: dotMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onClicked: { if (dot.custom) colourPicker.running = true; else root.v.background = dot.modelData[0] }
                        }
                    }
                }
            }
            TransparencySlider { x: 12; y: 94; width: parent.width - 24; prefs: root.prefs }
        }
    component TextRow: Rectangle {
            id: tx
            required property var r
            height: 44; radius: 14
            color: theme.colors.card
            StyledText { x: 16; anchors.verticalCenter: parent.verticalCenter; text: tx.r.label; color: theme.colors.primaryText; font.pixelSize: theme.typography.status }
            MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: link.forceActiveFocus() }
            TextInput {
                id: link
                x: 90; width: parent.width - 106
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                text: root.v[tx.r.key]
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.status
                font.family: Fonts.text
                selectionColor: theme.colors.accent
                echoMode: tx.r.secret && !activeFocus ? TextInput.Password : TextInput.Normal
                onTextEdited: root.v[tx.r.key] = text
            }
        }
}
