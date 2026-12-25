pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../ui"
import "../../ui/components"
import "../../services"

// Screenshots. Spectacle takes the picture quietly; choosing what to keep
// happens here, on a frozen copy of the screen.
Scope {
    id: root

    // off, capturing (waiting for Spectacle), counting (timer), picking.
    property string step: "off"
    property string mode: "area"          // area, window or screen
    property rect selection: Qt.rect(0, 0, 0, 0)
    property string screenShot: ""        // the frozen screen
    property string windowShot: ""        // the active window on its own
    property string taking: "screen"      // what the running capture is for
    property string wanted: "screen"      // what the picker grabs first
    property int count: 0
    property int serial: 0                // a new name each time, so nothing is cached
    readonly property bool picked: selection.width >= 8 && selection.height >= 8
    readonly property string folder: Quickshell.env("XDG_RUNTIME_DIR") + "/"
    readonly property string pictures: prefs.values.screenshotFolder || prefs.usualScreenshots
    // The folder as a notification says it: "Pictures › Screenshots".
    readonly property string picturesName: pictures.replace(Quickshell.env("HOME") + "/", "").split("/").filter(x => x).join(" \u203a ")
    property var screen: null
    signal shutter()          // a picture has been taken

    // ---- marks: blur, pixelate, highlight, cover (see Marks.qml) ----
    required property var prefs
    property var marks: []
    property int chosen: -1               // the one with handles
    property string tool: ""              // the kind a drag draws
    readonly property var mark: marks[chosen] ?? null
    // Earlier and undone states. A list is never changed, only replaced.
    property var past: []
    property var future: []
    readonly property string markKind: mark ? mark.kind : tool
    readonly property real markAmount: mark ? mark.amount : amountFor(tool)
    readonly property string markColor: mark ? mark.color : colorFor(tool)
    // The last strength and colour of each kind are kept for next time.
    function amountFor(kind) { return kind === "pixelate" ? prefs.values.markPixels : prefs.values.markBlur }
    function colorFor(kind) { return kind === "cover" ? prefs.values.markCover : prefs.values.markHighlight }
    function remember() { past = past.concat([marks]).slice(-100); future = [] }
    function undo() {
        if (!past.length) return
        future = future.concat([marks]); marks = past[past.length - 1]; past = past.slice(0, -1); chosen = -1
    }
    function redo() {
        if (!future.length) return
        past = past.concat([marks]); marks = future[future.length - 1]; future = future.slice(0, -1); chosen = -1
    }
    function addMark(x, y) {
        marks = marks.concat([{ kind: tool, x: Math.round(x), y: Math.round(y), width: 0, height: 0, amount: amountFor(tool), color: colorFor(tool) }])
        chosen = marks.length - 1
    }
    function changeMark(what) {
        const next = marks.slice()
        next[chosen] = Object.assign({}, next[chosen], what)
        marks = next
    }
    function removeMark() {
        if (!mark) return
        remember()
        const at = chosen
        chosen = -1
        marks = marks.filter((m, i) => i !== at)
    }
    function pickTool(kind) {
        chosen = -1
        tool = tool === kind ? "" : kind
    }
    // begin: the first of a slide, which is undone as one.
    function setAmount(amount, begin) {
        const kind = markKind
        if (mark) { if (begin) remember(); changeMark({ amount: amount }) }
        if (kind === "pixelate") prefs.values.markPixels = amount; else prefs.values.markBlur = amount
    }
    function setColor(color, begin) {
        const kind = markKind
        if (mark) { if (begin) remember(); changeMark({ color: color }) }
        if (kind === "cover") prefs.values.markCover = color; else prefs.values.markHighlight = color
    }
    function clearMarks() { marks = []; past = []; future = []; chosen = -1; tool = "" }

    Theme { id: theme }

    // The picture is of one monitor, the one KWin calls active, and the picker
    // opens on that same monitor. `screen` is only used if KWin does not answer.
    function toggle(screen) {
        if (step !== "off") { close(); return }
        root.screen = screen
        root.wanted = "screen"
        step = "capturing"      // keeps a second press from starting another
        activeOutput.running = true
    }
    // Opens the picker already in one of its modes: "area", "window", "timer"
    // or "record". "instant" skips the picker: whole screen, copied and saved.
    function openAs(what, screen) {
        if (step !== "off") close()
        if (what === "instant") { shotScreen(); return }
        if (what === "timer") { startTimer(); return }
        if (what === "record") { record(); return }
        root.screen = screen
        root.wanted = what === "window" ? "window" : "screen"
        step = "capturing"
        activeOutput.running = true
    }
    Process {
        id: activeOutput
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector { id: outputName }
        onExited: {
            const name = outputName.text.trim()
            const found = Quickshell.screens.find(s => s.name === name)
            if (found) root.screen = found
            if (root.step === "capturing") root.capture(root.wanted)
        }
    }
    function close() {
        countdown.stop()
        wait.stop()
        step = "off"
        selection = Qt.rect(0, 0, 0, 0)
        mode = "area"
        clearMarks()
        const old = [screenShot, windowShot].filter(path => path !== "")
        if (old.length) Quickshell.execDetached(["rm", "-f"].concat(old))
        screenShot = windowShot = ""
    }
    // The overlay hides first, and needs a moment to leave the screen.
    function capture(what) {
        taking = what
        clearMarks()
        step = "capturing"
        wait.restart()
    }
    function chooseScreen() {
        if (mode === "window") clearMarks()
        mode = "screen"
        selection = Qt.rect(0, 0, overlay.item.width, overlay.item.height)
    }
    function chooseArea() {
        if (mode === "window") clearMarks()
        tool = ""
        mode = "area"
        selection = Qt.rect(0, 0, 0, 0)
    }
    function startTimer() {
        close()
        count = 5
        step = "counting"
        countdown.start()
    }
    // Screen recording goes through gpu-screen-recorder, which grabs the monitor
    // straight from the GPU. The same shortcut stops it again.
    // It runs as a user service of its own (eidos-record), not as a child of
    // Eidos: a child is ended whenever Eidos reloads or restarts, and that
    // stopped recordings part-way through. As a service it keeps going, and
    // Eidos finds it again after a reload.
    readonly property string recordSocket: Quickshell.env("XDG_RUNTIME_DIR") + "/eidos-record.sock"
    readonly property string recordUnit: "eidos-record"
    property string recording: ""         // the file being written, "" when idle
    function record() {
        close()
        recState.running = true
    }
    // Is one going? Then this press stops it; otherwise it starts one.
    Process {
        id: recState
        command: ["systemctl", "--user", "is-active", "--quiet", root.recordUnit]
        onExited: code => {
            if (code === 0) { recStop.running = true; return }
            recCheck.running = true
        }
    }
    Process {
        id: recCheck
        command: ["sh", "-c", "command -v gpu-screen-recorder >/dev/null"]
        onExited: code => {
            if (code !== 0) { root.say("Screen recording not available", "Install gpu-screen-recorder", "dialog-error"); return }
            recOutput.running = true
        }
    }
    // Record the monitor KWin calls active, the same one screenshots use.
    Process {
        id: recOutput
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector { id: recOutputName }
        onExited: root.startRecording(recOutputName.text.trim())
    }
    function startRecording(monitor) {
        const v = prefs.values
        const dir = v.recordFolder || prefs.usualRecordings
        const sources = (v.recordSound ? ["default_output"] : []).concat(v.recordMic ? ["default_input"] : [])
        // A height to shrink to. The width follows: wide screens stay wide.
        const height = Number(v.recordSize) || 0
        const shown = Quickshell.screens.find(s => s.name === monitor)
        const shrink = height > 0 && (!shown || height < shown.height * shown.devicePixelRatio)
        recording = dir + "/Screencast_" + Qt.formatDateTime(new Date(), "yyyyMMdd_HHmmss") + ".mp4"
        // A failed earlier one would block the name: clear it first.
        recLaunch.command = ["sh", "-c", 'u="$1"; d="$2"; shift 2; mkdir -p "$(dirname "$d")"; systemctl --user reset-failed "$u" 2>/dev/null; exec systemd-run --user --quiet --collect --unit="$u" --description="$d" -- "$@"',
            "sh", root.recordUnit, recording,
            "gpu-screen-recorder", "-w", monitor !== "" ? monitor : "screen",
            "-c", "mp4", "-f", v.recordFps, "-q", v.recordQuality, "-cursor", v.recordCursor ? "yes" : "no",
            "-o", recording, "-ipc", root.recordSocket]
            .concat(sources.length ? ["-a", sources.join("|")] : [])
            .concat(shrink ? ["-s", "7680x" + height] : [])
        recLaunch.running = true
    }
    Process {
        id: recLaunch
        stderr: StdioCollector { id: recLaunchError }
        onExited: code => {
            if (code !== 0) { root.recording = ""; root.say("Recording failed", recLaunchError.text.trim().split("\n").pop() || "Could not start the recorder", "dialog-error"); return }
            root.say("Recording started", "Press the shortcut again to stop", "media-record")
            recWatch.running = true
        }
    }
    // Waits while it records; when it ends without being stopped here (it
    // failed), says so with the recorder's last words.
    property bool stopping: false
    Process {
        id: recWatch
        command: ["sh", "-c", 'while systemctl --user is-active --quiet "$1"; do sleep 1; done; systemctl --user is-failed --quiet "$1" && journalctl --user -u "$1" -n 1 -o cat --no-pager',
            "sh", root.recordUnit]
        stdout: StdioCollector { id: recWatchOut }
        onExited: {
            const failed = recWatchOut.text.trim()
            if (!root.stopping && failed !== "") root.say("Recording failed", failed, "dialog-error")
            root.stopping = false
            root.recording = ""
        }
    }
    // After a reload: pick up a recording that is still going.
    Process {
        id: recFind
        running: true
        command: ["sh", "-c", 'systemctl --user show -p ActiveState --value "$1"; systemctl --user show -p Description --value "$1"', "sh", root.recordUnit]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                if (lines[0] === "active") { root.recording = lines[1] || ""; recWatch.running = true }
            }
        }
    }
    Process {
        id: recStop
        command: ["gsr-cli", "-ipc", root.recordSocket, "stop"]
        stdout: StdioCollector { id: recStopOut }
        onStarted: root.stopping = true
        onExited: code => {
            const path = recStopOut.text.trim() || root.recording
            if (code === 0 && path !== "") root.saved("Recording saved", path, "video-x-generic", path)
            else { root.stopping = false; root.say("Recording not saved", "Could not stop the recorder", "dialog-error") }
        }
    }
    // Whole screen, straight to the clipboard and Pictures, with no picker.
    function shotScreen() {
        close()
        quick.path = root.folder + "eidos-quick-" + (++root.serial) + ".png"
        quick.command = ["/usr/bin/python3", Quickshell.shellPath("scripts/capture.py"), "screen", quick.path]
        quick.running = true
    }
    Process {
        id: quick
        property string path: ""
        onExited: code => {
            if (code !== 0) { root.say("Screenshot failed", "The screen could not be captured", "dialog-error"); return }
            root.shutter()
            copier.target = root.pictures + "/" + root.fileName()
            copier.command = ["sh", "-c", 'mkdir -p "$(dirname "$2")" && cp "$1" "$2" && wl-copy --type image/png < "$2"', "sh", quick.path, copier.target]
            copier.running = true
        }
    }
    Process {
        id: copier
        property string target: ""
        onExited: code => {
            root.discard(quick.path, 10)
            if (code !== 0) root.say("Screenshot not saved", copier.target, "dialog-error")
            else root.saved("Screenshot copied", "Saved to " + root.picturesName, copier.target, copier.target)
        }
    }
    function fileName() { return "Screenshot_" + Qt.formatDateTime(new Date(), "yyyyMMdd_HHmmss") + ".png" }
    function say(title, text, image) {
        Quickshell.execDetached(["notify-send", "-a", "Eidos", "-e", "-t", "2500", "-h", "boolean:suppress-sound:true", "-i", image, title, text])
    }
    // The same notification with buttons for the saved file. notify-send waits
    // for the click and prints which button it was. Not transient (-e), unlike
    // say(): a transient one is dropped as soon as its popup ends, and a saved
    // file belongs in the list, where clicking it opens its folder.
    function saved(title, text, image, file) {
        Quickshell.execDetached(["sh", "-c", `
            choice=$(timeout 600 notify-send -a Eidos -h boolean:suppress-sound:true -h "string:x-eidos-file:$4" -i "$3" -A "file=Open file" -A "folder=Open folder" "$1" "$2")
            case $choice in
                file) target=$4 ;;
                folder) target=$(dirname "$4") ;;
                *) exit 0 ;;
            esac
            exec systemd-run --user --collect --quiet --expand-environment=no --slice=app.slice --property=ExitType=cgroup -- xdg-open "$target"
        `, "sh", title, text, image, file])
    }
    // Deletes a rendered picture once it is used. The wait lets the notification,
    // which shows it for 2.5 s and is not kept, finish loading it first.
    function discard(path, seconds) {
        Quickshell.execDetached(["sh", "-c", 'sleep "$2"; rm -f "$1"', "sh", path, String(seconds)])
    }
    // what: "copy", "text" (the words in it), "save" or "edit".
    function keep(what) {
        if (step !== "picking" || !picked) return
        overlay.item.render(path => {
            root.shutter()
            if (what === "copy") {
                Quickshell.execDetached(["sh", "-c", 'wl-copy --type image/png < "$1"', "sh", path])
                root.say("Screenshot copied", "Paste it anywhere", path)
                root.discard(path, 10)
            } else if (what === "text") {
                reader.picture = path
                reader.command = [Quickshell.shellPath("scripts/read-text.sh"), path]
                reader.running = true
            } else {
                saver.source = path
                saver.target = root.pictures + "/" + root.fileName()
                saver.edit = what === "edit"
                saver.command = ["sh", "-c", 'mkdir -p "$(dirname "$2")" && cp "$1" "$2"', "sh", path, saver.target]
                saver.running = true
            }
            root.close()
        })
    }

    Timer {
        id: wait
        interval: 220
        onTriggered: {
            const path = root.folder + "eidos-" + root.taking + "-" + (++root.serial) + ".png"
            grab.path = path
            grab.command = ["/usr/bin/python3", Quickshell.shellPath("scripts/capture.py"),
                            root.taking === "window" ? "window" : "screen", path]
            grab.running = true
        }
    }
    Process {
        id: grab
        property string path: ""
        onExited: code => {
            if (root.step !== "capturing") return
            if (code !== 0) { root.close(); root.say("Screenshot failed", "The screen could not be captured", "dialog-error"); return }
            if (root.taking === "window") { root.windowShot = grab.path; root.mode = "window" }
            else root.screenShot = grab.path
            root.step = "picking"
        }
    }
    Process {
        id: reader
        property string picture: ""
        stdout: StdioCollector { id: words }
        onExited: code => {
            // Popups drop anything shaped like <a tag>, so the preview uses a look-alike.
            const start = words.text.replace(/\s+/g, " ").replace(/</g, "‹").slice(0, 100)
            if (code === 0) root.say("Text copied", start, reader.picture)
            else if (code === 2) root.say("Can't read text yet", "Install tesseract and tesseract-data-eng", "dialog-error")
            else root.say("No text found", "Try a bigger or sharper area", reader.picture)
            root.discard(reader.picture, 10)
        }
    }
    Process {
        id: saver
        property string source: ""
        property string target: ""
        property bool edit: false
        onExited: code => {
            root.discard(source, 0)
            if (code !== 0) root.say("Screenshot not saved", target, "dialog-error")
            else if (edit) Launch.run(["xdg-open", target])
            else root.saved("Screenshot saved", root.picturesName, target, target)
        }
    }
    Timer {
        id: countdown
        interval: 1000
        repeat: true
        onTriggered: if (--root.count <= 0) { stop(); root.shutter(); root.capture("screen") }
    }

    // The timer's countdown. Click it to cancel.
    LazyLoader {
        active: root.step === "counting"
        PanelWindow {
            screen: root.screen
            anchors.bottom: true
            margins.bottom: 80
            implicitWidth: 64
            implicitHeight: 64
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            color: "transparent"
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: theme.colors.notch
                StyledText { anchors.centerIn: parent; text: root.count; color: theme.colors.primaryText; font.pixelSize: 28; font.weight: Font.Bold }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.close() }
            }
        }
    }

    LazyLoader {
        id: overlay
        active: root.step === "picking"
        PanelWindow {
            id: window
            screen: root.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "black"

            readonly property rect sel: root.selection

            // Hands the chosen picture, as a file, to `done`.
            function render(done) {
                const ratio = frozen.sourceSize.width / frozen.width
                // Its own name each time, so a later shot never changes an earlier
                // notification's picture.
                const path = root.folder + "eidos-shot-" + Date.now() + ".png"
                // A window is written out again too: its own file goes when this closes.
                const whole = root.mode === "window"
                const target = whole ? alone : cut
                target.grabToImage(result => {
                    if (result.saveToFile(path)) done(path)
                    else root.say("Screenshot failed", "Could not write the picture", "dialog-error")
                }, whole ? single.sourceSize : Qt.size(Math.round(cut.width * ratio), Math.round(cut.height * ratio)))
            }

            // The chosen part alone. It sits under the frozen screen, unseen.
            Item {
                id: cut
                width: window.sel.width
                height: window.sel.height
                clip: true
                Item {
                    x: -window.sel.x
                    y: -window.sel.y
                    width: window.width
                    height: window.height
                    Image {
                        id: copy
                        anchors.fill: parent
                        source: frozen.source
                        cache: false
                        mipmap: true
                    }
                    Marks { anchors.fill: parent; picture: copy; marks: root.marks }
                }
            }
            Image {
                id: frozen
                anchors.fill: parent
                source: root.screenShot ? "file://" + root.screenShot : ""
                cache: false
                mipmap: true   // averages the squares of a pixelated part
            }
            // Only inside the selection, as they will be saved.
            Item {
                visible: window.framed
                x: window.sel.x; y: window.sel.y
                width: window.sel.width; height: window.sel.height
                clip: true
                Marks { x: -window.sel.x; y: -window.sel.y; width: window.width; height: window.height; picture: frozen; marks: root.mode === "window" ? [] : root.marks }
            }

            // Everything outside the selection is dimmed.
            component Shade: Rectangle { color: "#8c000000" }
            readonly property bool framed: root.picked && root.mode !== "window"
            Shade { width: parent.width; height: window.framed ? window.sel.y : parent.height }
            Shade { visible: window.framed; y: window.sel.y + window.sel.height; width: parent.width; height: parent.height - y }
            Shade { visible: window.framed; y: window.sel.y; width: window.sel.x; height: window.sel.height }
            Shade { visible: window.framed; x: window.sel.x + window.sel.width; y: window.sel.y; width: parent.width - x; height: window.sel.height }

            // The window picture, in the middle at its own size or smaller.
            Item {
                id: alone
                visible: root.mode === "window"
                x: single.frame.x; y: single.frame.y
                width: single.width; height: single.height
                clip: true
                Image {
                    id: single
                    source: root.mode === "window" ? "file://" + root.windowShot : ""
                    cache: false
                    readonly property real fit: Math.min(1, (window.width - 160) / Math.max(1, sourceSize.width), (window.height - 220) / Math.max(1, sourceSize.height))
                    width: sourceSize.width * fit
                    height: sourceSize.height * fit
                    mipmap: true
                    // Where it lands is known only once the picture and the overlay both have a size.
                    readonly property rect frame: Qt.rect(Math.round((window.width - width) / 2), Math.round((window.height - height) / 2), Math.round(width), Math.round(height))
                    onFrameChanged: if (root.mode === "window" && status === Image.Ready) root.selection = frame
                    onStatusChanged: if (root.mode === "window" && status === Image.Ready) root.selection = frame
                }
                Marks { anchors.fill: parent; picture: single; marks: root.mode === "window" ? root.marks : []; originX: single.frame.x; originY: single.frame.y }
            }

            // Marks first: with a tool in hand a drag draws one, and one that is
            // there can be moved and resized. Otherwise the selection itself.
            MouseArea {
                id: drag
                anchors.fill: parent
                enabled: root.mode !== "window" || root.tool !== "" || root.marks.length > 0
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                // The corner of a box under the pointer gives the corner across
                // from it, the point that stays while resizing.
                function corner(s, x, y) {
                    const left = Math.abs(x - s.x) < 14, right = Math.abs(x - s.x - s.width) < 14
                    const top = Math.abs(y - s.y) < 14, bottom = Math.abs(y - s.y - s.height) < 14
                    return (left || right) && (top || bottom) ? Qt.point(left ? s.x + s.width : s.x, top ? s.y + s.height : s.y) : null
                }
                function within(s, x, y) { return x > s.x && y > s.y && x < s.x + s.width && y < s.y + s.height }
                function markAt(x, y) {
                    if (!root.picked || !within(window.sel, x, y)) return -1
                    for (let i = root.marks.length - 1; i >= 0; i--) if (within(root.marks[i], x, y)) return i
                    return -1
                }
                // What a press here would do.
                function jobAt(x, y) {
                    if (root.mark && corner(root.mark, x, y)) return "sizeMark"
                    if (markAt(x, y) >= 0) return "moveMark"
                    if (root.tool !== "") return root.picked && within(window.sel, x, y) ? "draw" : ""
                    if (root.mode === "window") return ""
                    if (root.picked && corner(window.sel, x, y)) return "size"
                    return root.picked && root.mode === "area" && within(window.sel, x, y) ? "move" : "select"
                }
                property string job: ""
                property bool begun: false     // it has really moved
                property point start
                property point grip
                readonly property string over: pressed ? job : jobAt(mouseX, mouseY)
                cursorShape: over === "move" || over === "moveMark" ? Qt.SizeAllCursor : over === "" ? Qt.ArrowCursor : Qt.CrossCursor
                function box(x, y) {
                    return Qt.rect(Math.round(Math.min(start.x, x)), Math.round(Math.min(start.y, y)), Math.round(Math.abs(x - start.x)), Math.round(Math.abs(y - start.y)))
                }
                onPressed: event => {
                    begun = false
                    // A right click takes a mark away.
                    if (event.button === Qt.RightButton) {
                        job = ""
                        const at = markAt(event.x, event.y)
                        if (at >= 0) { root.chosen = at; root.removeMark() }
                        return
                    }
                    job = jobAt(event.x, event.y)
                    start = Qt.point(event.x, event.y)
                    if (job === "sizeMark") { start = corner(root.mark, event.x, event.y); return }
                    if (job === "moveMark") {
                        root.chosen = markAt(event.x, event.y)
                        grip = Qt.point(event.x - root.mark.x, event.y - root.mark.y)
                        return
                    }
                    root.chosen = -1
                    if (job === "size") { start = corner(window.sel, event.x, event.y); root.mode = "area" }
                    else if (job === "move") grip = Qt.point(event.x - window.sel.x, event.y - window.sel.y)
                    else if (job === "select") { root.selection = Qt.rect(0, 0, 0, 0); root.mode = "area" }
                }
                onPositionChanged: event => {
                    if (!pressed || job === "") return
                    const s = window.sel
                    const marking = job === "draw" || job === "sizeMark" || job === "moveMark"
                    // A mark stays inside the selection, the selection inside the screen.
                    const x = marking ? Math.max(s.x, Math.min(s.x + s.width, event.x)) : Math.max(0, Math.min(width, event.x))
                    const y = marking ? Math.max(s.y, Math.min(s.y + s.height, event.y)) : Math.max(0, Math.min(height, event.y))
                    if (job === "move") {
                        root.selection = Qt.rect(Math.round(Math.max(0, Math.min(width - s.width, x - grip.x))),
                            Math.round(Math.max(0, Math.min(height - s.height, y - grip.y))), s.width, s.height)
                        return
                    }
                    if (!marking) { root.selection = box(x, y); return }
                    if (!begun) {
                        if (job === "draw" && Math.abs(x - start.x) < 4 && Math.abs(y - start.y) < 4) return
                        begun = true
                        root.remember()
                        if (job === "draw") root.addMark(start.x, start.y)
                    }
                    if (job === "moveMark") root.changeMark({ x: Math.round(event.x - grip.x), y: Math.round(event.y - grip.y) })
                    else { const b = box(x, y); root.changeMark({ x: b.x, y: b.y, width: b.width, height: b.height }) }
                }
                onReleased: {
                    if (begun && root.mark && (root.mark.width < 5 || root.mark.height < 5)) root.undo()
                    job = ""
                    if (!root.picked) root.selection = Qt.rect(0, 0, 0, 0)
                }
            }

            Rectangle {
                visible: root.picked
                x: window.sel.x; y: window.sel.y; width: window.sel.width; height: window.sel.height
                color: "transparent"
                border.width: root.mode === "screen" ? 0 : 2
                border.color: theme.colors.accent
            }
            Repeater {
                model: root.picked && root.mode === "area" && root.tool === "" ? [[0, 0], [1, 0], [0, 1], [1, 1]] : []
                Rectangle {
                    required property var modelData
                    x: window.sel.x + modelData[0] * window.sel.width - 6
                    y: window.sel.y + modelData[1] * window.sel.height - 6
                    width: 12; height: 12; radius: 6
                    color: "white"
                    border.width: 3
                    border.color: theme.colors.accent
                }
            }
            // The chosen mark: a thin frame and its own corners.
            Rectangle {
                visible: root.mark !== null
                x: root.mark ? root.mark.x : 0; y: root.mark ? root.mark.y : 0
                width: root.mark ? root.mark.width : 0; height: root.mark ? root.mark.height : 0
                color: "transparent"
                border.width: 1
                border.color: "white"
                Repeater {
                    model: [[0, 0], [1, 0], [0, 1], [1, 1]]
                    Rectangle {
                        required property var modelData
                        x: modelData[0] * parent.width - 5; y: modelData[1] * parent.height - 5
                        width: 10; height: 10; radius: 5
                        color: theme.colors.accent
                        border.width: 2; border.color: "white"
                    }
                }
            }
            Rectangle {
                visible: root.picked && root.mode === "area"
                x: Math.min(window.sel.x, window.width - width)
                y: window.sel.y >= 34 ? window.sel.y - 34 : window.sel.y + 8
                width: sizeText.width + 20; height: 26; radius: 13
                color: theme.colors.notch
                StyledText {
                    id: sizeText
                    anchors.centerIn: parent
                    readonly property real ratio: frozen.sourceSize.width / Math.max(1, frozen.width)
                    text: Math.round(window.sel.width * ratio) + " × " + Math.round(window.sel.height * ratio)
                    color: theme.colors.primaryText
                    font.pixelSize: theme.typography.caption
                }
            }

            // What to capture.
            Rectangle {
                id: modes
                property string hint: ""
                visible: !drag.pressed
                anchors.horizontalCenter: parent.horizontalCenter
                y: 14
                width: modeRow.width + 12; height: 52; radius: 26
                color: theme.colors.notch
                MouseArea { anchors.fill: parent }
                Row {
                    id: modeRow
                    anchors.centerIn: parent
                    spacing: 4
                    Repeater {
                        model: [
                            { name: "area", code: "crop", hint: "Drag an area", run: () => root.chooseArea() },
                            { name: "window", code: "window", hint: "Active window", run: () => root.capture("window") },
                            { name: "screen", code: "monitor", hint: "Whole screen", run: () => root.chooseScreen() },
                            { name: "record", code: "record", hint: "Record the screen", run: () => root.record() },
                            { name: "timer", code: "timer", hint: "Take it in 5 seconds", run: () => root.startTimer() }
                        ]
                        IconButton {
                            required property var modelData
                            implicitWidth: 40; implicitHeight: 40
                            code: modelData.code
                            active: root.mode === modelData.name
                            onHoveredChanged: modes.hint = hovered ? modelData.hint : ""
                            onClicked: modelData.run()
                        }
                    }
                }
            }
            Rectangle {
                visible: modes.visible && (modes.hint !== "" || !root.picked || (root.tool !== "" && root.marks.length === 0))
                anchors.horizontalCenter: parent.horizontalCenter
                y: modes.y + modes.height + 8
                width: hintText.width + 24; height: 28; radius: 14
                color: theme.colors.notch
                StyledText {
                    id: hintText
                    anchors.centerIn: parent
                    text: modes.hint || root.tool !== "" ? modes.hint || "Drag over what you want to " + (root.tool === "cover" ? "cover up" : root.tool) : "Drag to choose an area  ·  Esc to cancel"
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.caption
                }
            }

            // What to do with it: below the selection, or above it, or inside
            // it when there is no room for either.
            MarkBar {
                visible: root.picked && !drag.pressed
                // Room for the options is always kept, so the bar never jumps.
                readonly property int room: height + 8 + 44
                readonly property real under: window.sel.y + window.sel.height
                readonly property bool below: under + 12 + room <= window.height
                over: !below
                x: Math.round(Math.max(8, Math.min(window.width - width - 8, window.sel.x + window.sel.width - width)))
                y: Math.round(below ? under + 12
                    : window.sel.y - room - 46 >= 100 ? window.sel.y - 46 - height
                    : Math.min(window.height, under) - height - 12)
                tool: root.tool
                mark: root.mark
                kind: root.markKind
                amount: root.markAmount
                color: root.markColor
                canUndo: root.past.length > 0
                canRedo: root.future.length > 0
                onToolPicked: kind => root.pickTool(kind)
                onAmountChosen: (amount, begin) => root.setAmount(amount, begin)
                onColorChosen: (color, begin) => root.setColor(color, begin)
                onUndo: root.undo()
                onRedo: root.redo()
                onRemoved: root.removeMark()

                Action { code: "copy"; label: "Copy"; primary: true; onClicked: root.keep("copy") }
                Action { code: "notes"; label: "Text"; onClicked: root.keep("text") }
                Action { code: "save"; label: "Save"; onClicked: root.keep("save") }
                Action { code: "edit"; label: "Edit"; onClicked: root.keep("edit") }
                IconButton { implicitWidth: 36; implicitHeight: 36; code: "close"; onClicked: root.close() }
            }

            Item {
                focus: true
                Keys.onPressed: event => {
                    const control = event.modifiers & Qt.ControlModifier
                    const shift = event.modifiers & Qt.ShiftModifier
                    // Escape lets go of the mark or the tool first.
                    if (event.key === Qt.Key_Escape) { if (root.mark) root.chosen = -1; else if (root.tool !== "") root.tool = ""; else root.close() }
                    else if (event.key === Qt.Key_Delete || event.key === Qt.Key_Backspace) root.removeMark()
                    else if (control && (event.key === Qt.Key_Y || (shift && event.key === Qt.Key_Z))) root.redo()
                    else if (control && event.key === Qt.Key_Z) root.undo()
                    else if (event.key === Qt.Key_B) root.pickTool("blur")
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || (control && event.key === Qt.Key_C)) root.keep("copy")
                    else if (control && event.key === Qt.Key_S) root.keep("save")
                    else if (control && event.key === Qt.Key_T) root.keep("text")
                    else return
                    event.accepted = true
                }
            }
        }
    }

    component Action: Rectangle {
        id: action
        property string code
        property string label
        property bool primary: false
        signal clicked()
        readonly property color ink: primary ? theme.colors.background : theme.colors.primaryText
        width: content.width + 28; height: 36; radius: 18
        color: primary ? theme.colors.accent : hover.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
        Row {
            id: content
            anchors.centerIn: parent
            spacing: 7
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: action.code; size: 13; color: action.ink }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: action.label; color: action.ink; font.pixelSize: theme.typography.caption }
        }
        MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: action.clicked() }
    }
}
