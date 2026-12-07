import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import "../../services"
import "../../ui"
import "../../ui/components"

Scope {
    id: root
    // "idle", "controls", "wifi", "bluetooth" or "launcher". The OSD only shows over "idle".
    property string view: "idle"
    property string osd: ""
    property date now: new Date()
    readonly property bool typing: view === "wifi" && !!wifiPage.item && wifiPage.item.typing
    readonly property string mode: view === "idle" && osd !== "" ? "osd" : view
    // Follow whatever is playing, and stay on it after pausing so that the
    // next click resumes the same player.
    readonly property var playingPlayer: Mpris.players.values.find(p => p.isPlaying) ?? null
    property var lastPlayer: null
    onPlayingPlayerChanged: if (playingPlayer) lastPlayer = playingPlayer
    readonly property var player: playingPlayer
        ?? (Mpris.players.values.includes(lastPlayer) ? lastPlayer : Mpris.players.values[0] ?? null)

    function show(next) {
        view = next
        osd = ""
        if (next === "launcher") Qt.callLater(launcherView.reset)
    }
    function toggle(next) { show(view === next ? "idle" : next) }
    function flash(kind) {
        if (view !== "idle") return
        osd = kind
        osdTimer.restart()
    }

    Theme { id: theme }
    Audio { id: audio; onFeedback: root.flash("volume") }
    Brightness { id: brightness; onFeedback: root.flash("brightness") }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    Timer { id: osdTimer; interval: 1200; onTriggered: root.osd = "" }
    // Pointer left an open panel: close it, unless a password is being typed.
    Timer {
        id: leaveTimer
        interval: root.view === "controls" ? 900 : 2500
        onTriggered: if (root.view !== "launcher" && !root.typing) root.show("idle")
    }

    IpcHandler {
        target: "notch"
        function controls(): void { root.toggle("controls") }
        function launcher(): void { root.toggle("launcher") }
        function wifi(): void { root.toggle("wifi") }
        function bluetooth(): void { root.toggle("bluetooth") }
        function search(query: string): void {
            root.show("launcher")
            Qt.callLater(() => launcherView.setQuery(query))
        }
        function close(): void { root.show("idle") }
    }

    // Reserves the strip at the top so maximized windows stay below the notch.
    PanelWindow {
        visible: theme.notch.reserveSpace
        anchors { top: true; left: true; right: true }
        implicitHeight: theme.notch.idleHeight
        exclusiveZone: theme.notch.idleHeight
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Bottom
    }

    PanelWindow {
        id: window
        anchors.top: true
        implicitWidth: 640
        implicitHeight: 520
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        // Only the notch takes input; the rest of the window is click-through.
        mask: Region { item: notch }
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "aither-notch"
        WlrLayershell.keyboardFocus: root.view === "launcher" || root.typing ? WlrKeyboardFocus.Exclusive
            : root.view !== "idle" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        FocusScope {
            id: notch
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            focus: true
            readonly property int bodyWidth: ({ idle: Math.max(theme.notch.idleWidth, idleView.implicitWidth), osd: 320, controls: 400, wifi: 400, bluetooth: 400, launcher: 520 })[root.mode]
            readonly property int bodyHeight: root.mode === "controls" ? controlsView.implicitHeight + theme.spacing.lg * 2
                : root.mode === "wifi" && wifiPage.item ? wifiPage.item.implicitHeight + theme.spacing.lg * 2
                : root.mode === "bluetooth" && bluetoothPage.item ? bluetoothPage.item.implicitHeight + theme.spacing.lg * 2
                : root.mode === "launcher" ? launcherView.implicitHeight + theme.spacing.lg * 2
                : root.mode === "osd" ? 44 : theme.notch.idleHeight
            width: bodyWidth + theme.notch.flare * 2
            height: bodyHeight
            Behavior on width { NumberAnimation { duration: theme.animation.emphasized; easing.type: Easing.OutBack; easing.overshoot: 0.7 } }
            Behavior on height { NumberAnimation { duration: theme.animation.emphasized; easing.type: Easing.OutBack; easing.overshoot: 0.7 } }
            Keys.onEscapePressed: root.show("idle")

            HoverHandler { onHoveredChanged: hovered ? leaveTimer.stop() : leaveTimer.restart() }

            NotchShape {
                anchors.fill: parent
                fillColor: theme.colors.notch
                flare: theme.notch.flare
                bottomRadius: root.mode === "idle" || root.mode === "osd" ? theme.radius.md : theme.radius.xl
            }

            Item {
                anchors.fill: parent
                anchors.leftMargin: theme.notch.flare
                anchors.rightMargin: theme.notch.flare
                clip: true

                // Left click: controls. Right click: launcher. Scroll: volume.
                MouseArea {
                    anchors.fill: parent
                    enabled: root.view === "idle"
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: event => root.show(event.button === Qt.RightButton ? "launcher" : "controls")
                    onWheel: event => audio.setVolume(audio.volume + (event.angleDelta.y > 0 ? 0.05 : -0.05))
                }

                IdleView {
                    id: idleView
                    width: parent.width
                    height: theme.notch.idleHeight
                    player: root.player
                    enabled: root.mode === "idle"
                    now: root.now
                    visible: opacity > 0
                    opacity: root.mode === "idle" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
                }
                LevelBar {
                    anchors.fill: parent
                    anchors.leftMargin: theme.spacing.lg
                    anchors.rightMargin: theme.spacing.lg
                    interactive: false
                    code: root.osd === "brightness" ? 0xF00DF : audio.muted ? 0xF075F : 0xF057E
                    value: root.osd === "brightness" ? brightness.value : audio.volume
                    visible: opacity > 0
                    opacity: root.mode === "osd" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: theme.animation.fast } }
                }
                ControlsView {
                    id: controlsView
                    x: theme.spacing.lg
                    y: theme.spacing.lg
                    width: 400 - theme.spacing.lg * 2
                    audio: audio
                    brightness: brightness
                    now: root.now
                    visible: opacity > 0
                    opacity: root.mode === "controls" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
                    onSearchRequested: root.show("launcher")
                    onPageRequested: page => root.show(page)
                    onDismissed: root.show("idle")
                }
                // Loaded only while open, so scanning stops when they close.
                Loader {
                    id: wifiPage
                    x: theme.spacing.lg
                    y: theme.spacing.lg
                    width: 400 - theme.spacing.lg * 2
                    active: root.view === "wifi"
                    sourceComponent: WifiView { onBack: root.show("controls") }
                }
                Loader {
                    id: bluetoothPage
                    x: theme.spacing.lg
                    y: theme.spacing.lg
                    width: 400 - theme.spacing.lg * 2
                    active: root.view === "bluetooth"
                    sourceComponent: BluetoothView { onBack: root.show("controls") }
                }
                LauncherView {
                    id: launcherView
                    x: theme.spacing.lg
                    y: theme.spacing.lg
                    width: 520 - theme.spacing.lg * 2
                    visible: opacity > 0
                    opacity: root.mode === "launcher" ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
                    onDismissed: root.show("idle")
                }
            }
        }
    }
}
