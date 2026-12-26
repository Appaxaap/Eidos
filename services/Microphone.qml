import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// Which app is recording the microphone. The desktop can't tell whether that is
// a call, nor whether it rings or has ended: some apps keep the mic afterwards.
Item {
    id: root
    // The camera and screen sharing, kept here so every view that has this has both.
    readonly property Privacy privacy: Privacy {}
    // Background work, kept here for the same reason.
    readonly property Activity activity: Activity {}
    readonly property Meetings meetings: Meetings {}
    readonly property var streams: Pipewire.nodes.values.filter(n => n.isStream)
    // Listening to another app's sound (the music player's bars do), not to a microphone.
    function hearsApp(node) {
        const target = String(node.properties["target.object"] ?? "")
        return target !== "" && streams.some(n => n !== node && (String(n.properties["object.serial"] ?? "") === target || n.name === target)
            && n.properties["media.class"] === "Stream/Output/Audio")
    }
    // Skips volume meters, desktop-audio capture and Bluetooth's own stream.
    readonly property var capture: streams.find(n => n.properties["media.class"] === "Stream/Input/Audio"
        && n.properties["stream.monitor"] !== "true" && n.properties["stream.capture.sink"] !== "true" && !hearsApp(n)) || null
    readonly property bool active: capture !== null
    // Hidden until the app starts something new. A browser may keep one recording
    // across several calls, so a new call is noticed by its new sound.
    readonly property string session: capture ? capture.id + ":" + Math.max(0, ...streams.filter(n => n !== capture
        && n.properties["application.name"] === app).map(n => n.id)) : ""
    property string hiddenSession: ""
    readonly property bool indicate: active && session !== hiddenSession
    function hide() { hiddenSession = session }
    readonly property string app: capture ? capture.properties["application.name"] || capture.name : ""
    // The tab title of the app's newest sound tells which service it is.
    readonly property string title: {
        const sounds = streams.filter(n => n !== capture && n.properties["application.name"] === app).sort((a, b) => b.id - a.id)
        const names = [capture, sounds[0]].map(n => n ? n.properties["media.name"] || "" : "").join(" ")
        const known = names.match(/WhatsApp|Google Meet|Meet\b|Zoom|Teams|Discord|Telegram|Messenger/i)
        return known ? known[0] : app
    }
    readonly property var microphone: Pipewire.defaultAudioSource
    readonly property bool muted: !!(microphone && microphone.audio && microphone.audio.muted)
    property bool mutedHere: false
    PwObjectTracker { objects: root.microphone ? root.streams.concat([root.microphone]) : root.streams }

    onActiveChanged: {
        // Never leave the microphone muted after the app has let go of it.
        if (!active && mutedHere && microphone && microphone.audio) microphone.audio.muted = false
        if (!active) mutedHere = false
    }

    function toggleMute() {
        if (!microphone || !microphone.audio) return
        mutedHere = !muted
        microphone.audio.muted = !muted
    }
    // Brings the app's window forward, using KWin's window search.
    function open() { raise(title, app) }
    function raise(first, second) {
        Quickshell.execDetached(["sh", "-c",
            'find() { busctl --user call org.kde.KWin /WindowsRunner org.kde.krunner1 Match s "$1" | grep -o \'"[0-9]*_{[^}]*}"\' | head -n1 | tr -d \'"\'; }; '
            + 'id=$(find "$1"); [ -n "$id" ] || id=$(find "$2"); '
            + '[ -n "$id" ] && busctl --user call org.kde.KWin /WindowsRunner org.kde.krunner1 Run ss "$id" ""',
            "sh", first, second])
    }
}
