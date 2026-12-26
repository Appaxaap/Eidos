pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QMLTermWidget

// The notch console's terminal, in a process of its own (scripts/console.sh):
// a crash here never takes Eidos along, and restarting Eidos never ends what
// runs here. It is see-through and draws only text; the notch behind it is the
// background. services/Terminal.qml talks to it over a socket, one JSON object
// per line.
ShellRoot {
    id: root
    property var clients: []
    property bool shown: false
    property bool grab: false
    property int current: 0
    property int nextId: 1
    property var prefs: ({})
    property string pendingPaste: ""
    property bool fitted: false             // it has its size: shells start in the right one
    property bool menuOpen: false           // Eidos draws the right-click menu (ConsoleMenu.qml)
    readonly property string fontFamily: {
        if (prefs.font) return prefs.font
        const have = Qt.fontFamilies()
        return ["JetBrainsMono Nerd Font Mono", "CaskaydiaCove Nerd Font Mono", "FantasqueSansM Nerd Font Mono",
            "Hack", "Adwaita Mono", "Noto Sans Mono", "DejaVu Sans Mono"].find(f => have.includes(f)) || "monospace"
    }

    // A tab, by its place. The linter only knows it as an Item.
    function pageAt(i: int): var { return pages.itemAt(i) }
    // The tab in front.
    readonly property var tab: {
        for (let i = 0; i < pages.count; i++) { const t = pageAt(i); if (t && t.tid === current) return t }
        return null
    }
    readonly property var term: tab ? tab.term : null

    // An update of Eidos's files must never end what is running.
    Component.onCompleted: { Quickshell.watchFiles = false; addTab() }

    function say(message) { for (const c of clients) { c.write(JSON.stringify(message) + "\n"); c.flush() } }
    function tellTabs() {
        const list = []
        for (let i = 0; i < pages.count; i++) {
            const t = pageAt(i)
            if (t) list.push({ id: t.tid, title: t.session.title || "Shell", busy: t.session.hasActiveProcess, dir: t.session.currentDir || "" })
        }
        say({ type: "tabs", tabs: list, current: current, over: over })
    }
    // Eidos cannot see the pointer while it is over the text.
    readonly property bool over: shown && textHover.hovered
    onOverChanged: say({ type: "over", over: over })

    ListModel { id: tabs }
    function addTab(dir = "") { tabs.append({ tid: nextId, dir: dir }); current = nextId++; Qt.callLater(focusTab) }
    function focusTab() {
        pendingPaste = ""
        if (term) { term.forceActiveFocus(); repaint.left = 4; repaint.restart() }
        tellTabs()
    }
    function closeTab(id) {
        for (let i = 0; i < tabs.count; i++) if (tabs.get(i).tid === id) {
            if (tabs.count === 1) { Qt.quit(); return }
            if (current === id) current = tabs.get(i > 0 ? i - 1 : 1).tid
            tabs.remove(i)
            Qt.callLater(focusTab)
            return
        }
    }

    function place(m) { frame.x = m.x; frame.y = m.y; frame.width = m.w; frame.height = m.h }
    function fit() { pageBox.width = frame.width; pageBox.height = frame.height }
    function fadeTo(value, wait) { fade.stop(); fade.wait = wait; fade.to = value; fade.start() }
    function handle(m) {
        switch (m.type) {
        case "open":
            window.screen = Quickshell.screens.find(s => s.name === m.screen) ?? Quickshell.screens[0]
            place(m); fit(); fitted = true
            hideLater.stop()
            window.visible = true; shown = true; grab = true
            release.restart()
            fadeTo(1, m.wait)
            focusTab()
            break
        case "hide":
            shown = false; grab = false; pendingPaste = ""
            if (m.now) { fade.stop(); frame.opacity = 0; window.visible = false }
            else { fadeTo(0, 0); hideLater.restart() }
            break
        case "clip": place(m); if (!refit.running) refit.start(); break
        case "fit": place(m); fit(); refit.restart(); break   // and once more, should the last step have come late
        case "jump": frame.opacity = 0; place(m); fit(); fadeTo(1, 260); break
        case "prefs": prefs = m; break
        case "newTab": addTab(m.dir ?? ""); break
        case "menu": menuOpen = m.open; if (!m.open && shown) { grab = true; release.restart(); focusTab() } break
        case "copy": term.copyClipboard(); break
        case "paste": paste(); break
        // The key for it, so that the shell draws its prompt again.
        case "clear": tab.session.sendText("\x0c"); break
        case "pick": current = m.id; Qt.callLater(focusTab); break
        case "closeTab": closeTab(m.id); break
        case "quit": Qt.quit(); break
        }
    }

    // While the notch is dragged the edge follows the pointer, and the text
    // catches up a few times a second: programs redraw on every new size.
    Timer { id: refit; interval: 120; onTriggered: root.fit() }
    Timer { id: hideLater; interval: 130; onTriggered: window.visible = false }
    // Take the keyboard on opening, then let other windows have it on a click.
    Timer { id: release; interval: 250; onTriggered: root.grab = false }
    // Hiding drops the picture, so all of it is drawn again on the way back.
    Timer { id: repaint; property int left: 0; interval: 40; repeat: true; onTriggered: { if (root.term) root.term.update(); if (--left <= 0) stop() } }
    Timer { interval: root.shown ? 1000 : 2000; repeat: true; running: root.clients.length > 0; onTriggered: root.tellTabs() }
    SequentialAnimation {
        id: fade
        property int wait: 0
        property real to: 1
        PauseAnimation { duration: fade.wait }
        NumberAnimation { target: frame; property: "opacity"; to: fade.to; duration: fade.to ? 180 : 100 }
    }
    // Another window took the keyboard: the notch closes, unless pinned.
    readonly property bool active: window.contentItem.Window.active
    onActiveChanged: if (!active && shown) blurred.restart(); else blurred.stop()
    Timer { id: blurred; interval: 120; onTriggered: if (!root.active && root.shown && !root.menuOpen) root.say({ type: "blur" }) }

    // A program that takes pasted text as text is safe; a plain prompt would
    // run every line at once.
    function paste() {
        const lines = Quickshell.clipboardText.replace(/\n+$/, "").split("\n").length
        if (prefs.warnPaste && lines > 1 && !term.bracketedPasteMode()) { pendingPaste = "Paste " + lines + " lines? They run straight away.  Enter: paste   Esc: cancel"; return }
        term.pasteClipboard()
    }

    SocketServer {
        active: true
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/eidos-console.sock"
        handler: Socket {
            id: client
            onConnectedChanged: {
                if (connected) { root.clients = root.clients.concat([client]); root.tellTabs() }
                else {
                    root.clients = root.clients.filter(c => c !== client)
                    if (root.clients.length === 0) root.handle({ type: "hide" })   // Eidos went: hide, keep running
                }
            }
            parser: SplitParser { onRead: line => root.handle(JSON.parse(line)) }
        }
    }

    // For checking on it: qs ipc -p <eidos>/console call term state
    IpcHandler {
        target: "term"
        function state(): string {
            const t = root.term, s = root.tab?.session
            return JSON.stringify({ shown: root.shown, active: root.active, tabs: tabs.count, columns: t?.columns, lines: t?.lines, program: s?.foregroundProcessName, busy: s?.hasActiveProcess, font: root.fontFamily })
        }
    }

    PanelWindow {
        id: window
        visible: false
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region { item: frame }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "eidos-console"
        WlrLayershell.keyboardFocus: !root.shown ? WlrKeyboardFocus.None : root.grab ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand

        Item {
            id: frame
            clip: true
            opacity: 0
            HoverHandler { id: textHover }
            Item {
                id: pageBox
                width: 900; height: 500
                Repeater {
                    id: pages
                    model: tabs
                    delegate: Item {
                        id: page
                        required property int tid
                        required property string dir
                        property bool selected: false
                        property alias term: term
                        property alias session: session
                        anchors.fill: parent
                        visible: tid === root.current
                        // The linter only knows the terminal when its package is installed with type information.
                        // qmllint disable import unqualified unresolved-type
                        QMLTermWidget {
                            id: term
                            anchors.fill: parent
                            font.family: root.fontFamily
                            font.pixelSize: root.prefs.size || 14
                            // No joined signs: they bend drawings made of letters, like the logos.
                            font.features: ({ "calt": 0, "liga": 0 })
                            colorScheme: "Eidos"
                            blinkingCursor: !!root.prefs.blink
                            session: QMLTermSession {
                                id: session
                                initialWorkingDirectory: page.dir || Quickshell.env("HOME")
                                onFinished: root.closeTab(page.tid)
                                onTitleChanged: root.tellTabs()
                            }
                            // Through a script that shows the welcome screen first, then becomes the shell.
                            readonly property bool ready: root.fitted && width > 0
                            property bool started: false
                            onReadyChanged: begin()
                            Component.onCompleted: begin()
                            function begin() {
                                if (!ready || started) return
                                started = true
                                session.setShellProgram(Quickshell.shellDir + "/../scripts/console-shell.sh")
                                session.setArgs([root.prefs.welcome === false ? "plain" : "welcome"])
                                session.startShellProgram()
                            }
                            Keys.priority: Keys.BeforeItem
                            Keys.onPressed: event => {
                                if (root.pendingPaste !== "") {
                                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) term.pasteClipboard()
                                    else if (event.key !== Qt.Key_Escape) { event.accepted = true; return }
                                    root.pendingPaste = ""
                                    event.accepted = true
                                } else if (event.modifiers === (Qt.ControlModifier | Qt.ShiftModifier)) {
                                    event.accepted = true
                                    if (event.key === Qt.Key_C) term.copyClipboard()
                                    else if (event.key === Qt.Key_V) root.paste()
                                    else if (event.key === Qt.Key_T) root.addTab()
                                    else event.accepted = false
                                }
                            }
                        }
                        // qmllint enable import unqualified unresolved-type
                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.AllButtons
                            cursorShape: term.terminalUsesMouse ? Qt.ArrowCursor : Qt.IBeamCursor
                            property bool selecting: false
                            property bool asked: false      // this press was for the menu
                            onPressed: mouse => {
                                term.forceActiveFocus()
                                selecting = false
                                // A program that uses the mouse gets its right clicks; with Shift the menu comes there too.
                                asked = mouse.button === Qt.RightButton && (!term.terminalUsesMouse || !!(mouse.modifiers & Qt.ShiftModifier))
                                if (asked) {
                                    const at = mapToItem(null, mouse.x, mouse.y)
                                    root.say({ type: "menu", x: at.x, y: at.y, selected: page.selected })
                                    return
                                }
                                if (mouse.button === Qt.LeftButton) page.selected = false
                                if (mouse.button === Qt.MiddleButton && !term.terminalUsesMouse) { if (root.prefs.pasteMiddle) term.pasteSelection() }
                                else term.simulateMousePress(mouse.x, mouse.y, mouse.button, mouse.buttons, mouse.modifiers)
                            }
                            onReleased: mouse => {
                                if (asked) return
                                if (mouse.button === Qt.MiddleButton && !term.terminalUsesMouse) return
                                term.simulateMouseRelease(mouse.x, mouse.y, mouse.button, mouse.buttons, mouse.modifiers)
                                if (selecting && root.prefs.copySelect && !term.terminalUsesMouse) term.copyClipboard()
                            }
                            onPositionChanged: mouse => { if (asked) return; if (mouse.buttons & Qt.LeftButton) page.selected = true; selecting = true; term.simulateMouseMove(mouse.x, mouse.y, mouse.button, mouse.buttons, mouse.modifiers) }
                            onDoubleClicked: mouse => { page.selected = true; selecting = true; term.simulateMouseDoubleClick(mouse.x, mouse.y, mouse.button, mouse.buttons, mouse.modifiers) }
                            onWheel: wheel => term.simulateWheel(wheel.x, wheel.y, wheel.buttons, wheel.modifiers, wheel.angleDelta)
                        }
                    }
                }
            }
            Rectangle {
                visible: root.pendingPaste !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom; anchors.bottomMargin: 12
                width: question.implicitWidth + 40; height: 38; radius: 19
                color: "#B3434A"
                Text { id: question; anchors.centerIn: parent; text: root.pendingPaste; color: "white"; font.pixelSize: 14 }
            }
        }
    }
}
