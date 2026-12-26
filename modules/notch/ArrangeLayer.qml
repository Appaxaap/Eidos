import QtQuick
import "../../ui"

// Edit mode, laid over the bar, notch or island: everything on it can be picked
// up, carried off it and put down somewhere else. The others make room. Let go
// anywhere but on the bar and it flies back to where it was.
MouseArea {
    id: root
    required property Arranger places
    required property Item ghost            // ArrangeGhost: what is in the air
    property bool editing: false
    // Zones along the view: [{ from, to }], given the thing in the air.
    required property var zones             // function (lists, without) -> [{ x, end, at }]
    required property Item stage            // what the zones and slots are placed in
    signal tapped(real x)
    signal saved(string layout)
    signal handled()                        // pressed or put down
    enabled: editing
    visible: editing
    z: 100
    acceptedButtons: Qt.AllButtons
    preventStealing: true
    cursorShape: held ? Qt.ClosedHandCursor : Qt.OpenHandCursor
    readonly property bool held: places.lifted !== ""

    property BarSlot chosen: null
    property point start
    property point grip                     // where on it the pointer has it
    property var others: null               // the places before it was picked up
    property bool good: false
    function under(x) {
        let best = null, near = 9
        for (let i = 0; i < places.slots.length; i++) {
            const s = places.slots[i]
            if (!s.on) continue
            const from = s.mapToItem(root, s.before, 0).x, to = s.mapToItem(root, s.width - s.after, 0).x
            const off = x < from ? from - x : x > to ? x - to : 0
            if (off < near) { near = off; best = s }
        }
        return best
    }
    function lift() {
        const s = chosen, at = s.parent.mapToItem(null, s.x, 0)
        others = places.lists
        good = true
        ghost.lift(s, at.x, at.y)
        places.lifted = s.key
        places.trial = others
    }
    // The nearest place for something with its middle at x.
    function aim(x) {
        const key = chosen.key, list = others.map(z => z.filter(k => k !== key)), spans = zones(list, key)
        let zone = 0, near = Infinity
        spans.forEach((s, i) => {
            const from = i === 0 ? -Infinity : s.x - 8, to = i === spans.length - 1 ? Infinity : s.end + 8
            const off = x < from ? from - x : x > to ? x - to : 0
            if (off < near) { near = off; zone = i }
        })
        // Before the first one that is further along; hidden ones keep their place.
        const here = spans[zone], next = list[zone].findIndex(k => {
            const s = places.slot(k)
            return here.at[k] !== undefined && here.x + here.at[k] + s.width / 2 > x
        })
        list[zone].splice(next < 0 ? list[zone].length : next, 0, key)
        return list
    }
    function drop(ok) {
        const s = chosen, next = places.trial
        chosen = null
        if (ok && good && next) saved(places.write(next))
        places.trial = null
        // Down into its place, new or old, once the others are out of the way.
        const at = s.parent.mapToItem(null, s.spot, 0)
        ghost.land(at.x, at.y, () => { places.lifted = ""; root.handled() })
    }

    onPressed: event => {
        handled()
        if (event.button !== Qt.LeftButton || ghost.busy) { chosen = null; return }
        start = Qt.point(event.x, event.y)
        chosen = under(event.x)
        if (chosen) { const p = root.mapToItem(chosen, event.x, event.y); grip = Qt.point(Math.max(0, Math.min(chosen.width, p.x)), p.y) }
    }
    onPositionChanged: event => {
        if (!chosen || !pressed) return
        if (!held) { if (Math.hypot(event.x - start.x, event.y - start.y) < 5) return; lift() }
        const p = root.mapToItem(null, event.x, event.y)
        ghost.move(p.x - grip.x, p.y - grip.y)
        good = event.y > -30 && event.y < height + 40
        const middle = root.mapToItem(stage, event.x, 0).x - grip.x + chosen.width / 2
        const next = good ? aim(middle) : others
        if (JSON.stringify(next) !== JSON.stringify(places.trial)) places.trial = next
        ghost.good = good
    }
    onReleased: event => { if (held && chosen) drop(true); else if (event.button === Qt.LeftButton) tapped(event.x); if (!held) chosen = null }
    onCanceled: { if (held && chosen) drop(false); chosen = null }
    onEditingChanged: if (!editing && held && chosen) { drop(false); chosen = null }
}
