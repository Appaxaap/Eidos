import QtQuick
import Quickshell
import Quickshell.Io

// The notes: kept in one file, ~/.local/share/eidos/notes.json, saved a moment
// after each change. A file that can not be read is set aside, never written over.
// A note: { id, title, html, plain, colour, paper, pinned, made, edited, w, h }
Scope {
    id: root
    property var list: []
    property bool ready: false
    property string open: ""                // the one that is being read, "" for the board
    readonly property var current: list.find(n => n.id === open) ?? null
    property var removed: null              // the last one thrown away, for Undo
    readonly property string file: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/eidos/notes.json"

    function find(id) { return list.find(n => n.id === id) ?? null }
    function create(colour, paper) {
        const at = Date.now(), id = at.toString(36) + Math.floor(Math.random() * 1296).toString(36)
        list = [{ id: id, title: "", html: "", plain: "", colour: colour, paper: paper, pinned: false, made: at, edited: at, w: 0, h: 0 }].concat(list)
        open = id
        saving.restart()
        return id
    }
    // `edited` moves only when what it says changed, not its looks.
    function change(id, what) {
        const words = "title" in what || "html" in what
        list = list.map(n => n.id === id ? Object.assign({}, n, what, words ? { edited: Date.now() } : {}) : n)
        saving.restart()
    }
    function blank(n) { return !!n && n.title.trim() === "" && n.plain.trim() === "" }
    function remove(id) {
        const n = find(id)
        if (!n) return
        if (open === id) open = ""
        // An empty one is nothing to bring back.
        if (!blank(n)) removed = n
        list = list.filter(x => x.id !== id)
        saving.restart()
    }
    function undo() {
        if (!removed) return
        list = [removed].concat(list)
        removed = null
        saving.restart()
    }
    // Back to the board; one that was never written in goes away by itself.
    function shut() {
        const n = current
        open = ""
        if (blank(n)) remove(n.id)
    }
    // Pinned ones first, then the last edited.
    function shown(words) {
        const w = String(words || "").trim().toLowerCase()
        return list.filter(n => w === "" || (n.title + "\n" + n.plain).toLowerCase().includes(w))
            .sort((a, b) => (b.pinned ? 1 : 0) - (a.pinned ? 1 : 0) || b.edited - a.edited)
    }

    function save() { saving.stop(); if (ready) store.setText(JSON.stringify({ version: 1, notes: list }, null, 1)) }
    Timer { id: saving; interval: 500; onTriggered: root.save() }
    Component.onDestruction: if (saving.running) { store.blockWrites = true; save() }
    FileView {
        id: store
        path: root.file
        printErrors: false
        onLoaded: {
            if (root.ready) return
            try {
                const data = JSON.parse(text())
                if (!Array.isArray(data.notes)) throw 0
                root.list = data.notes.filter(n => n && n.id).map(n => Object.assign({ title: "", html: "", plain: "", colour: "sun", paper: "lines", pinned: false, made: 0, edited: 0, w: 0, h: 0 }, n))
            } catch (e) {
                Quickshell.execDetached(["cp", "-n", root.file, root.file.replace(/\.json$/, "") + "-unreadable-" + Date.now() + ".json"])
            }
            root.ready = true
        }
        onLoadFailed: root.ready = true     // none yet
    }
}
