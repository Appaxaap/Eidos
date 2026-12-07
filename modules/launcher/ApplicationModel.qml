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

    function refresh() {
        const needle = normalize(query).trim()
        const apps = applications ? applications.values : []
        // Settings only appear while searching, so the default list stays apps.
        const entries = needle ? [...apps, ...settingsPages] : apps
        const matches = []
        for (let i = 0; i < entries.length; ++i) {
            const app = entries[i]
            if (app.noDisplay) continue
            // A settings page's comment is a label, not something to search.
            const fields = [app.name, app.genericName, app.isSetting ? "" : app.comment, ...(app.keywords || [])]
            if (!needle || fields.some(field => normalize(field).includes(needle)))
                matches.push(app)
        }
        // Names that start with the query come first, then alphabetical.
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
