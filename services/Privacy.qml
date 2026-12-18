import QtQuick
import Quickshell.Io
import Quickshell.Services.Pipewire

// Which app is using the camera, and which is watching the screen. The
// microphone has its own service.
Item {
    id: root
    property bool wanted: true
    readonly property var links: Pipewire.linkGroups

    // Screen sharing and recording go through a stream KWin names "kwin-screencast-…".
    // Whoever is linked to it is watching; the desktop's own previews don't count.
    readonly property var cast: !wanted ? null : links.values.find(l =>
        l.source && l.target && l.source.name.startsWith("kwin-screencast-")
        && !/plasmashell|quickshell|kwin/i.test(l.target.name)) || null
    readonly property string screen: cast ? cast.target.properties["application.name"] || cast.target.name : ""
    PwObjectTracker { objects: root.cast ? [root.cast.source, root.cast.target] : [] }

    // Most apps open the camera directly, so look at who holds it open.
    property string holder: ""
    readonly property var portal: !wanted ? null : links.values.find(l =>
        l.source && l.target && l.source.name.startsWith("v4l2_input.")) || null
    readonly property string camera: !wanted ? "" : portal ? portal.target.properties["application.name"] || portal.target.name : holder
    PwObjectTracker { objects: root.portal ? [root.portal.target] : [] }
    Process {
        id: look
        command: ["sh", "-c", 'for p in $(fuser /dev/video* 2>/dev/null); do cat "/proc/$p/comm"; done | grep -vxE "pipewire|wireplumber" | head -n1']
        stdout: StdioCollector { onStreamFinished: root.holder = text.trim() }
    }
    Timer {
        interval: 3000
        repeat: true
        running: root.wanted
        triggeredOnStart: true
        onTriggered: look.running = true
        onRunningChanged: if (!running) root.holder = ""
    }
}
