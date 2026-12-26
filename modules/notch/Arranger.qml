import QtQuick

// Where the things on the bar, notch or island go: in which zone (the bar has
// a left, middle and right one, the pill just one), in what order and how far
// apart. The places come from `usual`, or from what edit mode saved.
QtObject {
    id: root
    property var usual: [[]]                // for each zone the keys, hidden things included
    property string saved: ""               // "app,dots|media,clock|bell"; "" the usual places
    // For things with a place of their own in Settings: that place. It is saved
    // along ("console@left"), so choosing another one there still moves them.
    property var sides: ({})
    property list<Item> slots               // BarSlot
    property var gapOf: (a, b, zone) => 12  // how far apart two neighbours are, as drawn
    property bool lines: false              // a line between groups, where there is a wider gap
    property int lined: -1                  // only in this zone
    property var trial: null                // while something is dragged
    property bool editing: false
    property string lifted: ""              // what is in the air
    property bool settled: false            // the first layout does not move into place

    function slot(key) { for (let i = 0; i < slots.length; i++) if (slots[i].key === key) return slots[i]; return null }
    readonly property var lists: read(saved)
    readonly property var now: trial ?? lists

    function read(text) {
        const all = [].concat(...usual), seen = [], parts = text === "" ? [] : text.split("|")
        if (text === "") return usual
        const out = usual.map((_, i) => (parts[i] ?? "").split(",").map(t => t.split("@")).filter(t => {
            if (!all.includes(t[0]) || seen.includes(t[0]) || (t[1] !== undefined && t[1] !== sides[t[0]])) return false
            seen.push(t[0])
            return true
        }).map(t => t[0]))
        // Whatever is not in there, new things for one, goes beside its usual neighbour.
        usual.forEach((keys, zone) => keys.forEach((key, i) => {
            if (seen.includes(key)) return
            seen.push(key)
            for (let j = i - 1; j >= 0; j--) { const at = out[zone].indexOf(keys[j]); if (at >= 0) { out[zone].splice(at + 1, 0, key); return } }
            for (let j = i + 1; j < keys.length; j++) { const at = out[zone].indexOf(keys[j]); if (at >= 0) { out[zone].splice(at, 0, key); return } }
            out[zone].push(key)
        }))
        return out
    }
    function write(next) {
        const text = l => l.map(z => z.join(",")).join("|")
        return text(next) === text(usual) ? "" : next.map(z => z.map(k => sides[k] ? k + "@" + sides[k] : k).join(",")).join("|")
    }

    // One zone laid out from 0, as drawn: { at: { key: x }, end, splits: [x] }.
    function lay(keys, zone, without) {
        const at = {}, splits = []
        let x = 0, last = null
        for (const key of keys) {
            const s = slot(key)
            if (!s || !s.on || key === without) continue
            if (last) {
                const wide = lines && (lined < 0 || lined === zone) && last.group !== s.group && !(last.group === "end" && s.group === "icon")
                const gap = gapOf(last, s, zone)
                if (wide) splits.push(x + gap)
                x += wide ? gap * 2 + 1 : gap
            }
            at[key] = x - s.before
            x += s.width - s.before - s.after
            last = s
        }
        return { at: at, end: x, splits: splits }
    }
}
