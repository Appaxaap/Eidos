pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../ui"
import "../../ui/components"

// The console's right-click menu, on the text and on a tab. It is the
// launcher's own menu, in a window of its own: the terminal is another process
// that draws over the notch, and only a window with the keyboard comes above it.
// The terminal takes the keyboard back when the menu closes.
PanelWindow {
    id: root
    required property var terminal          // services/Terminal.qml
    required property var prefs
    property bool open: false
    property int tab: 0                     // the tab it is about
    property bool onText: false             // else on the tab itself
    property bool picked: false             // some text is selected
    property point at: Qt.point(0, 0)       // on the screen
    signal settingsAsked()
    // Until a moment after it has gone, when the console feels the pointer again.
    readonly property bool busy: open || visible || lingering.running
    Timer { id: lingering; interval: 600 }
    onVisibleChanged: if (!visible) lingering.restart()

    function show(x, y, id, text, selected) {
        tab = id; onText = text; picked = selected
        at = Qt.point(x, y)
        open = true
    }
    function shut() { open = false }
    onOpenChanged: terminal.send({ type: "menu", open: open })
    Connections {
        target: root.terminal
        function onMenuAsked(x, y, selected) { root.show(x, y, root.terminal.current, true, selected) }
        // The tab it is about has ended.
        function onTabsChanged() { if (root.open && !root.terminal.tabs.some(t => t.id === root.tab)) root.shut() }
    }

    readonly property var about: terminal.tabs.find(t => t.id === tab) ?? null
    readonly property string home: Quickshell.env("HOME")
    readonly property string folder: about?.dir ?? ""
    readonly property string folderName: folder === home ? "Home" : folder.split("/").pop() || "/"
    readonly property var line: ({ separator: true })
    readonly property var items: {
        const list = [], more = terminal.tabs.length > 1
        if (onText) {
            list.push({ id: "copy", label: "Copy", code: "copy", value: "Ctrl+Shift+C", enabled: picked },
                { id: "paste", label: "Paste", code: "content_paste", value: "Ctrl+Shift+V" })
            if (picked) list.push({ id: "web", label: "Search the web", code: "search" })
            list.push(line, { id: "clear", label: "Clear the screen", code: "delete_sweep", value: "Ctrl+L", enabled: !!about && !about.busy },
                { id: "size", label: "Text size", code: "format_size", value: prefs.values.consoleTextSize, stepper: true }, line)
        }
        list.push({ id: "new", label: "New tab", code: "add", value: "Ctrl+Shift+T" })
        // A console from before these existed knows no folders.
        if (folder !== "" && folder !== home) list.push({ id: "here", label: "New tab in " + folderName, code: "terminal" })
        if (folder !== "") list.push({ id: "files", label: "Open " + folderName + " in files", code: "folder_open" })
        list.push(line, { id: "pin", label: "Keep it open", code: "keep", checked: prefs.values.consoleKeepOpen },
            { id: "settings", label: "Console settings", code: "settings" }, line,
            { id: "close", label: "Close this tab", code: "close" })
        if (more) list.push({ id: "others", label: "Close the other tabs", code: "playlist_remove" })
        list.push({ id: "quit", label: "Close the console", code: "power_settings_new" })
        return list
    }
    function pick(id) {
        const t = terminal
        shut()
        switch (id) {
        case "copy": case "paste": case "clear": t.send({ type: id, id: tab }); break
        case "web": chosen.running = true; break
        case "new": t.send({ type: "newTab" }); break
        case "here": t.send({ type: "newTab", dir: folder }); break
        case "files": Quickshell.execDetached(["xdg-open", folder]); break
        case "pin": prefs.values.consoleKeepOpen = !prefs.values.consoleKeepOpen; break
        case "settings": settingsAsked(); break
        case "close": t.closeTab(tab); break
        case "others": t.closeOthers(tab); break
        case "quit": t.quit(); break
        }
    }
    // The text selected last, for the web: an address opens as it is.
    Process {
        id: chosen
        command: ["wl-paste", "--primary", "--no-newline"]
        stdout: StdioCollector {
            onStreamFinished: {
                const words = text.trim().replace(/\s+/g, " ").slice(0, 400)
                if (words === "") return
                Qt.openUrlExternally(/^https?:\/\/\S+$/i.test(words) ? words : "https://duckduckgo.com/?q=" + encodeURIComponent(words))
            }
        }
    }

    visible: open || menu.visible
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "eidos-console-menu"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Item {
        id: sheet
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => { event.accepted = true; root.shut() }
        // The colours of the console's tabs.
        readonly property bool eidosPixel: root.prefs.values.quickStyle === "pixel"
        Theme { id: theme; host: sheet }
        // A press beside it only puts it away.
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: root.shut(); onWheel: wheel => wheel.accepted = true }
        LauncherMenu {
            id: menu
            shown: root.open
            items: root.items
            maxHeight: sheet.height - 32
            width: 268
            height: implicitHeight
            x: Math.round(root.at.x + width > sheet.width - 8 ? Math.max(8, root.at.x - width) : root.at.x)
            y: Math.round(Math.max(8, Math.min(sheet.height - height - 8, root.at.y)))
            // Solid: words lie under it.
            color: Qt.rgba(theme.colors.notch.r, theme.colors.notch.g, theme.colors.notch.b, 1)
            onPicked: id => root.pick(id)
            onStepped: (id, delta) => root.prefs.values.consoleTextSize = Math.max(10, Math.min(32, root.prefs.values.consoleTextSize + delta))
        }
    }
}
