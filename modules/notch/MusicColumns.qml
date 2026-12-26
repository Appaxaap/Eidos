import QtQuick

// The playlist's columns: which there are, which show, in what order and how
// wide. Kept as one setting, "title:300,artist:170", so that the player and its
// settings page always agree.
QtObject {
    id: root
    required property var prefs
    // Those that stretch share what the others leave.
    readonly property var catalog: [
        { id: "num", label: "#", w: 44, least: 34, right: true },
        { id: "title", label: "Title", w: 260, least: 70, stretch: true, sort: "title" },
        { id: "artist", label: "Artist", w: 150, least: 50, stretch: true, sort: "artist" },
        { id: "album", label: "Album", w: 150, least: 50, stretch: true, sort: "album" },
        { id: "track", label: "Track", w: 58, least: 44, right: true, sort: "number" },
        { id: "year", label: "Year", w: 58, least: 44, right: true, sort: "year" },
        { id: "genre", label: "Genre", w: 90, least: 50, stretch: true, sort: "genre" },
        { id: "format", label: "Format", w: 68, least: 50, sort: "format" },
        { id: "kbps", label: "kb/s", w: 58, least: 44, right: true, sort: "kbps" },
        { id: "length", label: "Time", w: 72, least: 50, right: true, sort: "length" }
    ]
    readonly property string usual: "num:44,title:260,artist:150,album:150,length:72"
    function def(id) { return catalog.find(c => c.id === id) }
    readonly property var shown: {
        const seen = {}, out = []
        for (const part of String(prefs.values.musicColumns || usual).split(",")) {
            const [id, w] = part.split(":"), d = def(id)
            if (!d || seen[id]) continue
            seen[id] = true
            out.push({ id: id, w: Math.max(d.least, Number(w) || d.w) })
        }
        if (!seen.title) out.unshift({ id: "title", w: def("title").w })
        return out
    }
    function has(id) { return shown.some(c => c.id === id) }
    function save(list) { prefs.values.musicColumns = list.map(c => c.id + ":" + Math.round(c.w)).join(",") }
    function reset() { prefs.values.musicColumns = "" }
    // The title always stays. A new one goes where it is in the catalog.
    function toggle(id) {
        if (id === "title") return
        if (has(id)) { save(shown.filter(c => c.id !== id)); return }
        const order = catalog.map(c => c.id), at = order.indexOf(id)
        let after = -1
        shown.forEach((c, i) => { if (order.indexOf(c.id) < at) after = i })
        const list = shown.slice()
        list.splice(after + 1, 0, { id: id, w: def(id).w })
        save(list)
    }
    // Their places in a row this wide: [{ id, x, w }], filling it exactly.
    function place(list, width) {
        const fixed = list.filter(c => !def(c.id).stretch).reduce((all, c) => all + c.w, 0)
        const loose = list.filter(c => def(c.id).stretch)
        const wants = loose.reduce((all, c) => all + c.w, 0), least = loose.reduce((all, c) => all + def(c.id).least, 0)
        let grow = 1, squeeze = 1
        if (width - fixed >= least) grow = (width - fixed) / wants
        else squeeze = width / (fixed + least)            // too many: all of them give way
        let widths = list.map(c => squeeze < 1 ? (def(c.id).stretch ? def(c.id).least : c.w) * squeeze : def(c.id).stretch ? c.w * grow : c.w)
        let x = 0
        return list.map((c, i) => { const p = { id: c.id, x: Math.round(x), w: Math.round(x + widths[i]) - Math.round(x) }; x += widths[i]; return p })
    }
    function words(id, track, index, clock) {
        switch (id) {
        case "num": return index + 1
        case "length": return track.missing ? "Not found" : track.length ? clock(track.length) : ""
        case "track": return track.number || ""
        case "kbps": return track.kbps || ""
        case "format": return String(track.format || "").replace(/^pcm.*/, "wav").toUpperCase()
        }
        return track[id] ?? ""
    }
}
