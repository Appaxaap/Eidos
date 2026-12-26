import QtQuick

// The papers notes are written on.
QtObject {
    readonly property var colours: [
        { id: "sun", paper: "#FFD873", ink: "#2E2712" }, { id: "peach", paper: "#FFB88F", ink: "#33200F" },
        { id: "rose", paper: "#FFA3BA", ink: "#36141F" }, { id: "violet", paper: "#CFB8FF", ink: "#231740" },
        { id: "sky", paper: "#9CD4FF", ink: "#0F2636" }, { id: "mint", paper: "#A2E8C1", ink: "#0F2E1D" },
        { id: "cream", paper: "#F3EDDF", ink: "#2B2720" }, { id: "night", paper: "#2B2C35", ink: "#EDEDF2" }]
    readonly property var papers: ["plain", "lines", "dots", "grid"]
    function of(id) { return colours.find(c => c.id === id) ?? colours[0] }
    // Each lies a little askew, always the same way.
    function lean(id) { let h = 0; for (const c of String(id)) h = (h * 31 + c.charCodeAt(0)) % 997; return (h % 9 - 4) * 0.42 }
    function when(ms) {
        const d = new Date(ms), days = Math.round((new Date().setHours(0, 0, 0, 0) - new Date(ms).setHours(0, 0, 0, 0)) / 86400000)
        return days === 0 ? "Today" : days === 1 ? "Yesterday" : days < 7 ? Qt.formatDate(d, "dddd") : Qt.formatDate(d, d.getFullYear() === new Date().getFullYear() ? "d MMM" : "d MMM yyyy")
    }
}
