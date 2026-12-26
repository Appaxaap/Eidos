pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../ui"
import "../../ui/components"
import "../../services"

// The apps that are running, and a sure way to close them. Closing asks you
// first, then the app itself, so a healthy one ends tidily. One that hangs or
// does not listen is forced to stop three seconds later, or at once with Force
// quit. scripts/tasks.py does the looking and the closing, goes on when this
// panel is gone, and never lists or stops the desktop, Eidos or system services.
Column {
    id: root
    required property var prefs
    property bool open: true
    // In quick settings: a way back to the tiles, and the height to fit in.
    property bool backable: false
    property real fill: 0
    signal back()
    signal dismissed()
    signal pageRequested(string page)
    // The cards look like the ones in quick settings.
    readonly property bool eidosPixel: prefs.values.quickStyle === "pixel"
    Theme { id: theme; host: root }
    spacing: theme.spacing.md

    property var apps: []           // as shown: { key, name, icon, about, windows, cpu, memory, terminal }
    property var order: []          // their keys, top to bottom
    property var services: ({ count: 0, memory: 0 })
    property bool ready: false
    // What is being done to an app: key → { step, at }. Steps: ask, closing,
    // killing, and stuck when even that did not help.
    property var doing: ({})
    readonly property string sort: prefs.values.tasksSort

    function step(key) { return doing[key] ? doing[key].step : "" }
    function setStep(key, step) {
        const next = {}
        // One question at a time.
        for (const k in doing) if (k !== key && !(step === "ask" && doing[k].step === "ask")) next[k] = doing[k]
        if (step !== "") next[key] = { step: step, at: Date.now() }
        doing = next
    }
    function size(bytes) {
        const mb = bytes / 1048576
        return mb >= 1024 ? (mb / 1024).toFixed(1) + " GB" : mb >= 1 ? Math.round(mb) + " MB" : "< 1 MB"
    }
    function find(key) { return apps.find(a => a.key === key) }

    function read(line) {
        let data
        try { data = JSON.parse(line) } catch (e) { return }
        const list = []
        let count = data.services.count, memory = data.services.memory
        for (const app of data.apps) {
            const open = app.windows.map(id => windowList.windows.find(w => w.id === id)).filter(w => !!w)
            let entry = null
            for (const id of app.ids) { entry = DesktopEntries.heuristicLookup(id); if (entry) break }
            // In the background and not an app you could open yourself: a service.
            if (!open.length && (!entry || entry.noDisplay) && step(app.key) === "") { count += app.count; memory += app.memory; continue }
            const icon = entry && entry.icon ? entry.icon : app.ids[0] || ""
            list.push({
                key: app.key, windows: open.map(w => w.id), cpu: app.cpu, memory: app.memory,
                name: entry ? entry.name : open.length && open[0].title ? open[0].title : app.ids[0] || "App",
                icon: icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, true),
                about: open.length > 1 ? open.length + " windows" : open.length ? (entry ? open[0].title : app.ids[0] || "") : "In the background",
                terminal: !!entry && Array.from(entry.categories || []).includes("TerminalEmulator")
            })
        }
        services = { count: count, memory: memory }
        apps = list
        arrange()
        follow()
        ready = true
    }
    // The heaviest first. While the pointer is on the list, or a question is
    // up, nothing changes places, so a click never lands on another app.
    function arrange() {
        const here = apps.map(a => a.key)
        let next
        if (listHover.hovered || Object.keys(doing).length) {
            next = order.filter(k => here.includes(k)).concat(here.filter(k => !order.includes(k)))
        } else {
            const by = sort
            next = apps.slice().sort((a, b) => (by === "name" ? 0 : b[by] - a[by]) || a.name.localeCompare(b.name)).map(a => a.key)
        }
        if (next.join("\n") !== order.join("\n")) order = next
    }
    onSortChanged: arrange()
    // Carries on what was started: an app that is gone is done with.
    function follow() {
        for (const key of Object.keys(doing)) {
            const app = find(key), now = doing[key], waited = Date.now() - now.at
            if (!app) { setStep(key, ""); continue }
            if ((now.step === "closing" && waited > 8000) || (now.step === "killing" && waited > 5000)) setStep(key, "stuck")
        }
    }
    // Sees sooner that they are gone.
    readonly property bool closing: Object.values(doing).some(d => d.step === "closing" || d.step === "killing")
    property real clock: 0
    Timer { interval: 500; repeat: true; running: root.closing; onTriggered: { root.clock = Date.now(); helper.say({ look: true }) } }
    function kill(key) { helper.say({ kill: key }); setStep(key, "killing") }
    function quit(key) {
        const app = find(key)
        if (!app) return
        if (app.windows.length) windowList.closeWindows(app.windows)
        helper.say({ close: key })
        clock = Date.now()
        setStep(key, "closing")
    }
    function press(key) {
        if (prefs.values.tasksConfirm) setStep(key, "ask"); else quit(key)
    }

    WindowList {
        id: windowList
        onWindowsChanged: helper.tell()
        onReadyChanged: helper.tell()
    }
    Process {
        id: helper
        running: root.open
        stdinEnabled: true
        command: ["setpriv", "--pdeathsig", "TERM", Quickshell.shellPath("scripts/tasks.py")]
        function say(what) { if (running) write(JSON.stringify(what) + "\n") }
        function tell() { if (windowList.ready) say({ windows: windowList.windows.map(w => ({ id: w.id, appId: w.appId, pid: w.pid || 0 })) }) }
        onStarted: tell()
        stdout: SplitParser { onRead: line => { if (windowList.ready) root.read(line) } }
    }
    // Questions do not wait for the next time it opens.
    onOpenChanged: if (!open) doing = ({})

    component Caption: StyledText { color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
    component Pill: Rectangle {
        id: pill
        property string text: ""
        property bool danger: false
        property bool strong: false
        signal clicked()
        width: Math.ceil(label.implicitWidth) + 28; height: 32; radius: 16
        color: danger ? (pillMouse.containsMouse ? "#ff7b7b" : "#e5534b") : strong ? theme.colors.accent
            : pillMouse.containsMouse ? Qt.lighter(theme.colors.notchHover, 1.25) : theme.colors.notchHover
        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
        scale: pillMouse.pressed ? theme.animation.pressScale : 1
        StyledText { id: label; anchors.centerIn: parent; text: pill.text; color: pill.danger ? "#ffffff" : pill.strong ? theme.colors.background : theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
        MouseArea { id: pillMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pill.clicked() }
    }
    // A column's name: click it to sort by it.
    component Heading: Item {
        id: heading
        property string by: ""
        property string text: ""
        property bool atEnd: true
        readonly property bool current: root.sort === by
        height: 24
        StyledText {
            anchors.right: heading.atEnd ? parent.right : undefined
            anchors.verticalCenter: parent.verticalCenter
            text: heading.text
            color: heading.current || headingMouse.containsMouse ? theme.colors.primaryText : theme.colors.secondaryText
            font.pixelSize: theme.typography.caption
            font.weight: heading.current ? Font.Bold : Font.Normal
        }
        MouseArea { id: headingMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.prefs.values.tasksSort = heading.by }
    }

    Item {
        width: parent.width; height: 32
        IconButton { id: backButton; visible: root.backable; code: "chevron_left"; onClicked: root.back() }
        StyledText {
            x: root.backable ? backButton.width + theme.spacing.md : theme.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            text: "Running apps"
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.bodyLarge
            font.weight: Font.DemiBold
        }
        IconButton { anchors.right: parent.right; code: "monitoring"; onClicked: root.pageRequested("usage") }
    }

    Rectangle {
        width: parent.width
        height: headings.height + list.height + theme.spacing.sm * 2
        radius: 20
        color: theme.colors.card
        HoverHandler { id: listHover; onHoveredChanged: if (!hovered) root.arrange() }
        Item {
            id: headings
            y: theme.spacing.sm
            width: parent.width; height: 24
            Heading { x: 60; width: 120; by: "name"; text: "Name"; atEnd: false }
            Heading { x: parent.width - 208; width: 60; by: "cpu"; text: "CPU" }
            Heading { x: parent.width - 138; width: 78; by: "memory"; text: "Memory" }
        }
        Flickable {
            id: list
            y: headings.y + headings.height
            x: 4; width: parent.width - 8
            height: Math.min(contentHeight, root.fill > 0 ? Math.max(56 * 3, root.fill - 32 - 24 - theme.spacing.sm * 2 - theme.spacing.md - (note.visible ? note.height + theme.spacing.md : 0)) : 56 * 8)
            contentHeight: Math.max(56, rows.height)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            FastWheel { flickable: list }
            Caption { visible: !root.order.length; anchors.centerIn: parent; text: root.ready ? "No apps are open" : "Looking…" }
            Column {
                id: rows
                width: parent.width
                Repeater {
                    model: root.order
                    Rectangle {
                        id: row
                        required property string modelData
                        readonly property var app: root.find(modelData) ?? ({ name: "", icon: "", about: "", windows: [], cpu: 0, memory: 0, terminal: false })
                        readonly property string step: root.step(modelData)
                        // The quick way out comes a moment later, so a double click does not hit it.
                        readonly property bool impatient: step === "closing" && root.clock - root.doing[modelData].at > 900
                        readonly property bool asking: step === "ask" || step === "stuck" || impatient
                        width: rows.width; height: 56; radius: 16
                        color: rowMouse.containsMouse || asking ? theme.colors.notchRaised : "transparent"
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            // Clicking an app goes to it.
                            enabled: !row.asking
                            cursorShape: row.app.windows.length ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: if (row.app.windows.length) { windowList.activateWindow(row.app.windows[0]); root.dismissed() }
                        }
                        Image {
                            id: picture
                            x: 14; anchors.verticalCenter: parent.verticalCenter
                            width: 30; height: 30
                            sourceSize: Qt.size(60, 60)
                            source: row.app.icon
                            asynchronous: true
                        }
                        Glyph { visible: row.app.icon === ""; anchors.centerIn: picture; code: "window"; size: 22; color: theme.colors.secondaryText }
                        Column {
                            x: 56; anchors.verticalCenter: parent.verticalCenter
                            width: (row.asking ? buttons.x : parent.width - 212) - x - 10
                            StyledText {
                                width: parent.width; elide: Text.ElideRight
                                text: row.step === "ask" ? "Quit " + row.app.name + "?" : row.app.name
                                color: theme.colors.primaryText; font.pixelSize: theme.typography.body
                            }
                            Caption {
                                width: parent.width; elide: Text.ElideRight
                                text: row.step === "ask" ? (row.app.terminal ? "What runs inside it ends too" : row.app.windows.length ? "Anything not saved is lost" : "It is running in the background")
                                    : row.step === "closing" || row.step === "killing" ? "Closing…"
                                    : row.step === "stuck" ? "It did not stop" : row.app.about
                                color: theme.colors.secondaryText
                            }
                        }
                        StyledText { visible: !row.asking; x: parent.width - 212; width: 60; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                            text: row.app.cpu >= 0.001 ? (row.app.cpu * 100).toFixed(row.app.cpu < 0.1 ? 1 : 0) + "%" : "0%"
                            color: row.app.cpu >= 0.25 ? theme.colors.primaryText : theme.colors.secondaryText; font.pixelSize: theme.typography.status }
                        StyledText { visible: !row.asking; x: parent.width - 142; width: 78; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                            text: root.size(row.app.memory); color: theme.colors.primaryText; font.pixelSize: theme.typography.status }
                        IconButton {
                            visible: row.step === ""
                            anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                            code: "close"
                            onClicked: root.press(row.modelData)
                        }
                        Row {
                            id: buttons
                            visible: row.asking
                            anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            // The harmless one is last, where the × was, so a double click never closes anything.
                            Pill { visible: row.step === "ask"; strong: true; text: "Quit"; onClicked: root.quit(row.modelData) }
                            Pill { visible: row.step === "stuck" || row.impatient; danger: true; text: row.step === "stuck" ? "Try again" : "Force quit"; onClicked: root.kill(row.modelData) }
                            Pill { visible: row.step === "ask" || row.step === "stuck"; text: "Cancel"; onClicked: root.setStep(row.modelData, "") }
                        }
                    }
                }
            }
        }
    }
    Caption {
        id: note
        x: theme.spacing.sm; width: parent.width - x * 2
        visible: root.prefs.values.tasksServices && root.ready
        wrapMode: Text.Wrap
        text: "Plus " + root.services.count + " background processes using " + root.size(root.services.memory) + ". Your desktop needs many of them, so they can't be closed here."
    }
}
