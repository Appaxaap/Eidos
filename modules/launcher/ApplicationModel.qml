import QtQuick
import Quickshell


Item {
    id: root
    width: 0
    height: 0
    visible: false
    property string query: ""
    readonly property var applications: DesktopEntries.applications
    property var filteredApplications: []

    function refresh() {
        const needle = String(query).trim().toLowerCase()
        const matches = []
        const entries = applications ? applications.values : []
        for (let i = 0; i < entries.length; ++i) {
            const app = entries[i]
            if (app.noDisplay) continue
            const name = String(app.name || "")
            const genericName = String(app.genericName || "")
            const comment = String(app.comment || "")
            let keywordMatch = false
            const keywords = app.keywords || []
            for (let k = 0; k < keywords.length; ++k) {
                if (String(keywords[k]).toLowerCase().includes(needle)) {
                    keywordMatch = true
                    break
                }
            }
            if (!needle || name.toLowerCase().includes(needle)
                    || genericName.toLowerCase().includes(needle)
                    || comment.toLowerCase().includes(needle)
                    || keywordMatch)
                matches.push(app)
        }
        // Names that start with the query come first, then alphabetical.
        const rank = app => String(app.name || "").toLowerCase().startsWith(needle) ? 0 : 1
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
