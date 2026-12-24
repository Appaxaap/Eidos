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
    property bool blurring: false         // dragging marks areas to blur
    property var blurs: []                // those areas, in screen points
    property int serial: 0                // a new name each time, so nothing is cached
    readonly property bool picked: selection.width >= 8 && selection.height >= 8
    readonly property string folder: Quickshell.env("XDG_RUNTIME_DIR") + "/"
    readonly property string pictures: (Quickshell.env("XDG_PICTURES_DIR") || Quickshell.env("HOME") + "/Pictures") + "/Screenshots"
    property var screen: null
    signal shutter()          // a picture has been taken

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
        blurring = false
        blurs = []
        mode = "area"
        const old = [screenShot, windowShot].filter(path => path !== "")
        if (old.length) Quickshell.execDetached(["rm", "-f"].concat(old))
        screenShot = windowShot = ""
    }
    // The overlay hides first, and needs a moment to leave the screen.
    function capture(what) {
        taking = what
        blurring = false
        blurs = []
        step = "capturing"
        wait.restart()
    }
    function chooseScreen() {
        mode = "screen"
        selection = Qt.rect(0, 0, overlay.item.width, overlay.item.height)
    }
    function chooseArea() {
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
    // What the recording hears, from Settings: the computer's sound, the
    // microphone, both mixed into one track, or neither.
    property bool recordSound: true
    property bool recordMic: false
    readonly property string recordAudio: [recordSound ? "default_output" : "", recordMic ? "default_input" : ""].filter(a => a !== "").join("|")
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
        const dir = (Quickshell.env("XDG_VIDEOS_DIR") || Quickshell.env("HOME") + "/Videos") + "/Screencasts"
        Quickshell.execDetached(["mkdir", "-p", dir])
        recording = dir + "/Screencast_" + Qt.formatDateTime(new Date(), "yyyyMMdd_HHmmss") + ".mp4"
        // A failed earlier one would block the name: clear it first.
        recLaunch.command = ["sh", "-c", 'u="$1"; d="$2"; shift 2; systemctl --user reset-failed "$u" 2>/dev/null; exec systemd-run --user --quiet --collect --unit="$u" --description="$d" -- "$@"',
            "sh", root.recordUnit, recording,
            "gpu-screen-recorder", "-w", monitor !== "" ? monitor : "screen",
            "-c", "mp4", "-f", "30", "-cursor", "yes"]
            .concat(root.recordAudio !== "" ? ["-a", root.recordAudio] : [],
                ["-o", recording, "-ipc", root.recordSocket])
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
            else root.saved("Screenshot copied", "Saved to Pictures \u203a Screenshots", copier.target, copier.target)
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
            else root.saved("Screenshot saved", "Pictures › Screenshots", target, target)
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
                const target = whole ? windowBox : cut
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
                Image {
                    x: -window.sel.x
                    y: -window.sel.y
                    width: window.width
                    height: window.height
                    source: frozen.source
                    cache: false
                }
                Repeater {
                    model: root.mode === "window" ? [] : root.blurs
                    Blurred {
                        required property rect modelData
                        from: frozen
                        area: modelData
                        x: area.x - window.sel.x
                        y: area.y - window.sel.y
                    }
                }
            }
            Image {
                id: frozen
                anchors.fill: parent
                source: root.screenShot ? "file://" + root.screenShot : ""
                cache: false
            }

            Repeater {
                model: root.mode === "window" ? [] : root.blurs
                Blurred {
                    required property rect modelData
                    from: frozen
                    area: modelData
                    x: area.x
                    y: area.y
                }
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
                id: windowBox
                visible: root.mode === "window"
                width: single.sourceSize.width * single.fit
                height: single.sourceSize.height * single.fit
                x: Math.round((window.width - width) / 2)
                y: Math.round((window.height - height) / 2)
                // Where it lands is known only once the picture and the overlay both have a size.
                readonly property rect frame: Qt.rect(x, y, Math.round(width), Math.round(height))
                onFrameChanged: if (root.mode === "window" && single.status === Image.Ready) root.selection = frame
                Image {
                    id: single
                    anchors.fill: parent
                    source: root.mode === "window" ? "file://" + root.windowShot : ""
                    cache: false
                    readonly property real fit: Math.min(1, (window.width - 160) / Math.max(1, sourceSize.width), (window.height - 220) / Math.max(1, sourceSize.height))
                    onStatusChanged: if (root.mode === "window" && status === Image.Ready) root.selection = windowBox.frame
                }
                Repeater {
                    model: root.mode === "window" ? root.blurs : []
                    Blurred {
                        required property rect modelData
                        from: single
                        area: Qt.rect(modelData.x - windowBox.x, modelData.y - windowBox.y, modelData.width, modelData.height)
                        x: area.x
                        y: area.y
                    }
                }
            }

            MouseArea {
                id: drag
                anchors.fill: parent
                enabled: root.mode !== "window"
                hoverEnabled: true
                // The corner or inside of the selection under the pointer.
                function corner(x, y) {
                    if (!root.picked) return null
                    const s = window.sel
                    const left = Math.abs(x - s.x) < 14, right = Math.abs(x - s.x - s.width) < 14
                    const top = Math.abs(y - s.y) < 14, bottom = Math.abs(y - s.y - s.height) < 14
                    // The fixed point while resizing is the opposite corner.
                    return (left || right) && (top || bottom) ? Qt.point(left ? s.x + s.width : s.x, top ? s.y + s.height : s.y) : null
                }
                function inside(x, y) {
                    const s = window.sel
                    return root.picked && root.mode === "area" && x > s.x && y > s.y && x < s.x + s.width && y < s.y + s.height
                }
                property point start
                property point grip
                property bool moving: false
                cursorShape: moving || (!pressed && inside(mouseX, mouseY)) ? Qt.SizeAllCursor : Qt.CrossCursor
                onPressed: event => {
                    const fixed = corner(event.x, event.y)
                    moving = !fixed && inside(event.x, event.y)
                    if (moving) grip = Qt.point(event.x - window.sel.x, event.y - window.sel.y)
                    else {
                        start = fixed ?? Qt.point(event.x, event.y)
                        if (!fixed) root.selection = Qt.rect(0, 0, 0, 0)
                        root.mode = "area"
                    }
                }
                onPositionChanged: event => {
                    if (!pressed) return
                    const x = Math.max(0, Math.min(width, event.x)), y = Math.max(0, Math.min(height, event.y))
                    if (moving) root.selection = Qt.rect(
                        Math.round(Math.max(0, Math.min(width - window.sel.width, x - grip.x))),
                        Math.round(Math.max(0, Math.min(height - window.sel.height, y - grip.y))),
                        window.sel.width, window.sel.height)
                    else root.selection = Qt.rect(Math.round(Math.min(start.x, x)), Math.round(Math.min(start.y, y)),
                        Math.round(Math.abs(x - start.x)), Math.round(Math.abs(y - start.y)))
                }
                onReleased: { moving = false; if (!root.picked) root.selection = Qt.rect(0, 0, 0, 0) }
            }

            Rectangle {
                visible: root.picked
                x: window.sel.x; y: window.sel.y; width: window.sel.width; height: window.sel.height
                color: "transparent"
                border.width: root.mode === "screen" ? 0 : 2
                border.color: theme.colors.accent
            }
            Repeater {
                model: root.picked && root.mode === "area" ? [[0, 0], [1, 0], [0, 1], [1, 1]] : []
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

            // Drag to blur, right click a blurred part to take it away.
            MouseArea {
                id: paint
                anchors.fill: parent
                visible: root.blurring && root.picked
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.CrossCursor
                property point start
                property rect mark: Qt.rect(0, 0, 0, 0)
                function within(x, y) {
                    const s = window.sel
                    return Qt.point(Math.max(s.x, Math.min(s.x + s.width, x)), Math.max(s.y, Math.min(s.y + s.height, y)))
                }
                onPressed: event => {
                    if (event.button === Qt.RightButton)
                        root.blurs = root.blurs.filter(r => event.x < r.x || event.y < r.y || event.x > r.x + r.width || event.y > r.y + r.height)
                    else start = within(event.x, event.y)
                }
                onPositionChanged: event => {
                    if (!(pressedButtons & Qt.LeftButton)) return
                    const end = within(event.x, event.y)
                    mark = Qt.rect(Math.min(start.x, end.x), Math.min(start.y, end.y), Math.abs(end.x - start.x), Math.abs(end.y - start.y))
                }
                onReleased: {
                    if (mark.width >= 4 && mark.height >= 4) root.blurs = root.blurs.concat([Qt.rect(mark.x, mark.y, mark.width, mark.height)])  // a copy: `mark` alone stays tied to the box being dragged
                    mark = Qt.rect(0, 0, 0, 0)
                }
                Rectangle {
                    x: paint.mark.x; y: paint.mark.y; width: paint.mark.width; height: paint.mark.height
                    color: "#40ffffff"
                    border.width: 1
                    border.color: "white"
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
                visible: modes.visible && (modes.hint !== "" || !root.picked || root.blurring)
                anchors.horizontalCenter: parent.horizontalCenter
                y: modes.y + modes.height + 8
                width: hintText.width + 24; height: 28; radius: 14
                color: theme.colors.notch
                StyledText {
                    id: hintText
                    anchors.centerIn: parent
                    text: modes.hint || (root.blurring && root.picked ? "Drag to blur  ·  Right click or Ctrl+Z to undo  ·  B when done"
                        : "Drag to choose an area  ·  Esc to cancel")
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.caption
                }
            }

            // What to do with it: right under the selection, or inside it when
            // there is no room below.
            Rectangle {
                visible: root.picked && !drag.pressed && !paint.pressed
                x: Math.round(Math.max(8, Math.min(window.width - width - 8, window.sel.x + window.sel.width - width)))
                y: window.sel.y + window.sel.height + 12 + height <= window.height ? window.sel.y + window.sel.height + 12
                    : Math.min(window.height, window.sel.y + window.sel.height) - height - 12
                width: actions.width + 12; height: 48; radius: 24
                color: theme.colors.notch
                MouseArea { anchors.fill: parent }
                Row {
                    id: actions
                    anchors.centerIn: parent
                    spacing: 6
                    Action { code: "copy"; label: "Copy"; primary: true; onClicked: root.keep("copy") }
                    Action { code: "blur_on"; label: "Blur"; primary: root.blurring; onClicked: root.blurring = !root.blurring }
                    Action { code: "notes"; label: "Text"; onClicked: root.keep("text") }
                    Action { code: "save"; label: "Save"; onClicked: root.keep("save") }
                    Action { code: "edit"; label: "Edit"; onClicked: root.keep("edit") }
                    IconButton { implicitWidth: 36; implicitHeight: 36; code: "close"; onClicked: root.close() }
                }
            }

            Item {
                focus: true
                Keys.onPressed: event => {
                    const control = event.modifiers & Qt.ControlModifier
                    if (event.key === Qt.Key_Escape) root.close()
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || (control && event.key === Qt.Key_C)) root.keep("copy")
                    else if (control && event.key === Qt.Key_S) root.keep("save")
                    else if (control && event.key === Qt.Key_T) root.keep("text")
                    else if (control && event.key === Qt.Key_Z) root.blurs = root.blurs.slice(0, -1)
                    else if (event.key === Qt.Key_B) root.blurring = !root.blurring
                    else return
                    event.accepted = true
                }
            }
        }
    }

    // A part of a picture made unreadable: only one point in every 14 survives,
    // smoothed, so it looks blurred and the text can't be recovered.
    component Blurred: ShaderEffectSource {
        required property Item from
        required property rect area
        width: area.width
        height: area.height
        sourceItem: from
        sourceRect: area
        textureSize: Qt.size(Math.max(1, Math.round(area.width / 14)), Math.max(1, Math.round(area.height / 14)))
        smooth: true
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
