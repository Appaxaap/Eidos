import QtQuick
import Quickshell
import Quickshell.Io
import "../../services"

Item {
    id: root
    width: 0
    height: 0
    visible: false
    property string query: ""
    readonly property var applications: DesktopEntries.applications
    property var filteredApplications: []
    // KDE settings pages, shaped like application entries.
    property var settingsPages: []
    // Entries for other desktops (Cinnamon, GNOME, ...), which Quickshell
    // does not filter out itself.
    property var hiddenIds: []

    // "wifi" should find "Wi-Fi".
    function normalize(value) { return String(value || "").toLowerCase().replace(/-/g, "") }

    Process {
        running: true
        command: ["python3", Quickshell.shellPath("scripts/list-settings.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                root.settingsPages = JSON.parse(text || "[]").map(page => ({
                    name: page.name,
                    genericName: "",
                    comment: "System setting",
                    icon: page.icon,
                    keywords: page.keywords,
                    noDisplay: false,
                    isSetting: true,
                    execute: () => Launch.run(page.command)
                }))
                root.refresh()
            }
        }
    }

    Process {
        running: true
        command: ["python3", Quickshell.shellPath("scripts/list-hidden.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.hiddenIds = JSON.parse(text || "[]")
                } catch (e) {
                    root.hiddenIds = []
                }
                root.refresh()
            }
        }
    }

    function refresh() {
        const needle = normalize(query).trim()
        const apps = applications ? applications.values : []
        // Settings only appear while searching, so the default list stays apps.
        const entries = needle ? [...apps, ...settingsPages] : apps
        const matches = []
        for (let i = 0; i < entries.length; ++i) {
            const app = entries[i]
            if (app.noDisplay) continue
            if (!app.isSetting && root.hiddenIds.includes(app.id)) continue
            // The query has to start the name, or a word of it once there is
            // more than one letter: "ca" finds Calculator and "scan" finds HP
            // Scan, but nothing that only contains the letters in the middle.
            // A single letter is the first letter of the name, so "c" lists the
            // C apps and not every name with a word starting with c. Comments
            // and keywords are not searched, so each letter narrows the list.
            const name = normalize(app.name)
            const hit = name.startsWith(needle)
                || (needle.length > 1 && name.split(/\s+/).some(word => word.startsWith(needle)))
            if (!needle || hit)
                matches.push(app)
        }
        // Names that start with the query come first, then the rest, alphabetical.
        const rank = app => normalize(app.name).startsWith(needle) ? 0 : 1
        matches.sort((a, b) => rank(a) - rank(b) || String(a.name).localeCompare(String(b.name)))
        filteredApplications = matches
    }
    onQueryChanged: refresh()
    Connections {
        target: root.applications
        function onValuesChanged() { root.refresh() }
        function onObjectInsertedPost() { root.refresh() }
        function onObjectRemovedPost() { root.refresh() }
    }
    Component.onCompleted: refresh()
}
