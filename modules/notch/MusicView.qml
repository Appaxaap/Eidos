pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../../ui"
import "../../ui/components"

// The music player: what is playing on top, then an equalizer and a playlist
// that fold away, and edges to drag. services/Player.qml does the work.
Item {
    id: root
    required property var player
    required property var equalizer
    required property var prefs
    property int strip: 34
    property int edge: 16
    property int wall: 0
    property real mainHeight: 0
    property real eqHeight: 0
    property bool open: true
    readonly property bool pinned: prefs.values.musicKeepOpen
    readonly property bool typing: prompt !== ""
    readonly property bool gripping: list.busy             // a song or a column is being dragged
    readonly property bool holding: menu.open || picker.visible || details.visible || list.busy
    readonly property bool showsEq: prefs.values.musicEqualizer
    readonly property bool showsList: prefs.values.musicPlaylist
    signal hideAsked()
    signal quitAsked()                      // the ×: it ends, like the console's
    signal dragStarted()
    signal dragged(real dw, real dh)
    signal dragEnded()
    signal bigAsked()
    focus: true
    Theme { id: theme; host: root }

    property string prompt: ""              // what is being typed: "url", "save" or "preset"
    property bool refused: false
    function ask(what) { prompt = what; refused = false; entry.text = ""; entry.forceActiveFocus() }
    function endPrompt() { prompt = ""; root.forceActiveFocus() }
    onOpenChanged: {
        if (open) { forceActiveFocus(); Qt.callLater(list.revealPlaying) }
        else { menu.open = false; picker.visible = false; details.visible = false; prompt = "" }
    }
    Component.onCompleted: { forceActiveFocus(); Qt.callLater(list.revealPlaying) }

    property bool started: false            // in the music folder, then wherever it was left
    function openPicker(mode) {
        picker.mode = ""                    // forgets the last ticks
        picker.mode = mode
        if (!started) { started = true; if (player.folder) picker.folder = player.folder }
        picker.visible = true
    }
    readonly property var chosen: list.picked
    readonly property bool some: chosen.length > 0
    readonly property bool any: player.tracks.length > 0

    // What lies over the list is solid, in the colours of the panel and its cards.
    readonly property color solidPanel: Qt.rgba(theme.colors.notch.r, theme.colors.notch.g, theme.colors.notch.b, 1)
    readonly property color solidCard: Qt.tint(solidPanel, Qt.alpha(theme.colors.primaryText, 0.05))

    // ---- the menus ----
    function addMenu() { return [
        { text: "Add files…", icon: "playlist_add", key: "F", run: () => openPicker("music") },
        { text: "Add a folder…", icon: "folder_open", key: "D", run: () => openPicker("folder") },
        { text: "Add a web address…", icon: "link", key: "U", run: () => ask("url") } ] }
    function removeMenu() { return [
        { text: "Remove selected", icon: "playlist_remove", key: "Del", off: !some, run: removeChosen },
        { text: "Remove everything", icon: "delete_sweep", off: !any, run: () => player.ask("clear") },
        { text: "Keep only selected", icon: "crop", off: !some, run: () => player.ask("keep", { ids: chosen }) },
        { text: "Read files again", icon: "restart_alt", key: "F5", off: !any, run: () => player.ask("refresh") },
        { text: "Remove missing files", icon: "delete", off: !any, run: () => player.ask("missing") },
        { text: "Remove duplicates", icon: "copy", off: !any, run: () => player.ask("duplicates") } ] }
    function selectMenu() { return [
        { text: "Select all", icon: "select_all", key: "Ctrl+A", off: !any, run: selectAll },
        { text: "Select none", icon: "close", off: !some, run: () => list.choose([]) },
        { text: "Swap selection", icon: "swap_horiz", off: !any, run: () => { const c = list.chosen; list.choose(player.tracks.filter(t => !c[t.id]).map(t => t.id)) } } ] }
    function sorts(ids) {
        return [["Title", "title"], ["Artist", "artist"], ["Album", "album"], ["Track number", "number"], ["File name", "file"], ["Folder and file", "path"], ["Length", "length"], ["Date changed", "date"]]
            .map(([text, by]) => ({ text: text, icon: "sort", run: () => player.ask("sort", { by: by, ids: ids }) }))
    }
    function moreMenu() { return [
        { text: "Track details", icon: "info", key: "Alt+I", off: !some, run: showDetails },
        { text: "Sort the list", icon: "sort", off: !any, sub: sorts([]) },
        { text: "Sort selection", icon: "sort", off: chosen.length < 2, sub: sorts(chosen) },
        { text: "Mix up the list", icon: "shuffle", off: !any, run: () => player.ask("sort", { by: "random" }) },
        { text: "Turn the list around", icon: "swap_vert", off: !any, run: () => player.ask("sort", { by: "reverse" }) },
        { text: "Columns", icon: "dashboard", sub: columnMenu() },
        { text: "Undo", icon: "undo", key: "Ctrl+Z", off: !player.undoable, run: () => player.ask("undo") } ] }
    function columnMenu() {
        return list.columns.catalog.filter(c => c.id !== "title").map(c => ({ text: c.id === "num" ? "Number" : c.label, ticked: list.columns.has(c.id), run: () => list.columns.toggle(c.id) }))
            .concat([{ text: "Put them back", icon: "restart_alt", off: prefs.values.musicColumns === "", run: () => list.columns.reset() }])
    }
    function listsMenu() { return [
        { text: "Save this playlist…", icon: "save", off: !any, run: () => ask("save") },
        { text: "New playlist", icon: "add", off: !any, run: () => player.ask("clear") }
        ].concat(player.saved.map(name => ({ text: name, icon: "queue_music", run: () => player.ask("open", { name: name }) }))) }
    function songMenu() { return [
        { text: "Play", icon: "play_arrow", key: "Enter", run: () => player.ask("play", { id: chosen[0] }) },
        { text: "Track details", icon: "info", key: "Alt+I", run: showDetails },
        { text: "Open its folder", icon: "folder", off: isUrl(track(chosen[0])), run: () => Quickshell.execDetached(["xdg-open", track(chosen[0]).path.replace(/\/[^/]*$/, "") || "/"]) },
        { text: "Remove from the list", icon: "playlist_remove", key: "Del", run: removeChosen } ] }
    function track(id) { return player.tracks.find(t => t.id === id) }
    function isUrl(t) { return !t || /^https?:/.test(t.path) }
    function selectAll() { list.choose(player.tracks.map(t => t.id)) }
    function removeChosen() { if (some) player.ask("remove", { ids: chosen }) }
    function showDetails() { if (some) { details.track = track(chosen[0]); details.visible = true } }

    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier, alt = event.modifiers & Qt.AltModifier, shift = event.modifiers & Qt.ShiftModifier
        event.accepted = true
        if (event.key === Qt.Key_Escape && holding) { menu.open = false; picker.visible = false; details.visible = false }
        else if (ctrl && event.key === Qt.Key_A) selectAll()
        else if (ctrl && event.key === Qt.Key_Z) player.ask("undo")
        else if (alt && event.key === Qt.Key_I) showDetails()
        else if (ctrl || alt) event.accepted = false
        else if (event.key === Qt.Key_Space) player.ask("toggle")
        else if (event.key === Qt.Key_Delete) removeChosen()
        else if (event.key === Qt.Key_F5) player.ask("refresh")
        else if (event.key === Qt.Key_F) openPicker("music")
        else if (event.key === Qt.Key_D) openPicker("folder")
        else if (event.key === Qt.Key_U) ask("url")
        else if (event.key === Qt.Key_Left) player.ask("seek", { to: Math.max(0, player.position - 5) })
        else if (event.key === Qt.Key_Right) player.ask("seek", { to: player.position + 5 })
        else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            const to = Math.max(0, Math.min(player.tracks.length - 1, list.cursor + (event.key === Qt.Key_Up ? -1 : 1)))
            if (shift) list.reach(to); else list.one(to)
        }
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && some) player.ask("play", { id: chosen[0] })
        else event.accepted = false
    }

    // ---- the top strip ----
    // A middle click hides the player, as on the console.
    MouseArea { width: parent.width; height: root.strip; acceptedButtons: Qt.MiddleButton; onClicked: root.hideAsked() }
    component Pill: Rectangle {
        id: pill
        property string code: ""
        property string label: ""
        property bool on: false
        signal hit()
        width: label !== "" ? words.implicitWidth + 22 : 28
        height: 26; radius: 13
        color: on ? Qt.alpha(theme.colors.primaryText, pillMouse.containsMouse ? 0.22 : 0.16) : Qt.alpha(theme.colors.primaryText, pillMouse.containsMouse ? 0.1 : 0)
        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
        Glyph { visible: pill.label === ""; anchors.centerIn: parent; code: pill.code; size: 14; color: pill.on ? theme.colors.accent : theme.colors.primaryText }
        StyledText { id: words; visible: pill.label !== ""; anchors.centerIn: parent; text: pill.label; color: pill.on ? theme.colors.primaryText : theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
        MouseArea { id: pillMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: pill.hit() }
    }
    Row {
        x: root.edge + 6; height: root.strip
        spacing: 7
        Glyph { anchors.verticalCenter: parent.verticalCenter; code: "album"; size: 15; color: theme.colors.accent }
        StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Music"; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.Bold }
    }
    Row {
        anchors.right: parent.right; anchors.rightMargin: root.edge
        y: 4
        spacing: theme.spacing.xs
        Pill { code: "folder_open"; onHit: root.openPicker("music") }
        Pill { label: "Equalizer"; on: root.showsEq; onHit: root.prefs.values.musicEqualizer = !root.showsEq }
        Pill { label: "Playlist"; on: root.showsList; onHit: root.prefs.values.musicPlaylist = !root.showsList }
        Pill { code: "keep"; on: root.pinned; onHit: root.prefs.values.musicKeepOpen = !root.pinned }
        Pill { code: "close"; onHit: root.quitAsked() }
    }

    MusicNow {
        id: main
        x: root.edge; y: root.strip
        width: parent.width - x * 2; height: root.mainHeight
        player: root.player
        prefs: root.prefs
        open: root.open
        onPressed: root.forceActiveFocus()
        onOpenAsked: root.openPicker("music")
    }

    MusicEqualizer {
        id: eqPart
        visible: root.showsEq
        x: root.edge; y: main.y + main.height + 8
        width: main.width; height: root.eqHeight
        player: root.player
        equalizer: root.equalizer
        onMenuAsked: (from, items) => menu.beside(from, items, false)
        onNameAsked: root.ask("preset")
    }

    MusicList {
        id: list
        visible: root.showsList
        x: root.edge; y: (root.showsEq ? eqPart.y + eqPart.height : main.y + main.height) + 8
        width: main.width; height: Math.max(0, root.height - y - root.edge)
        player: root.player
        levels: main.levels
        prefs: root.prefs
        onColumnsAsked: (x, y) => { root.forceActiveFocus(); menu.show(root.columnMenu(), list.x + x, list.y + y, false) }
        onMenuAsked: (x, y) => { root.forceActiveFocus(); menu.show(root.songMenu(), list.x + x, list.y + y, false) }
        footer: [
            Row {
                visible: root.prompt === ""
                spacing: 5
                MusicChip { id: addChip; icon: "add"; text: "Add"; onClicked: menu.beside(addChip, root.addMenu(), true) }
                MusicChip { id: removeChip; icon: "remove"; text: "Remove"; onClicked: menu.beside(removeChip, root.removeMenu(), true) }
                MusicChip { id: selectChip; icon: "select_all"; text: "Select"; onClicked: menu.beside(selectChip, root.selectMenu(), true) }
                MusicChip { id: moreChip; icon: "more_horiz"; text: "More"; onClicked: menu.beside(moreChip, root.moreMenu(), true) }
                MusicChip { id: listsChip; icon: "queue_music"; text: "Lists"; onClicked: { root.player.ask("lists"); menu.beside(listsChip, root.listsMenu(), true) } }
            },
            StyledText {
                visible: root.prompt === "" && listsChip.x + listsChip.width + 12 + implicitWidth < parent.width
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                readonly property var counted: root.some ? root.player.tracks.filter(t => list.chosen[t.id]) : root.player.tracks
                text: counted.length + (root.some ? " selected" : counted.length === 1 ? " song" : " songs") + "  ·  " + root.player.clock(counted.reduce((all, t) => all + t.length, 0))
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
        ]
    }

    // Typing: an address, or a name. Over the bottom of the panel.
    Rectangle {
        visible: root.prompt !== ""
        x: root.edge + 8; width: parent.width - x * 2; height: 40
        y: parent.height - height - root.edge - 6
        radius: 20
        color: root.solidPanel
        border.width: 1
        border.color: theme.colors.outlineVariant
        TextInput {
            id: entry
            anchors.left: parent.left; anchors.right: promptButtons.left
            anchors.leftMargin: 16; anchors.rightMargin: 10
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            maximumLength: root.prompt === "url" ? 2000 : root.prompt === "preset" ? 24 : 80
            color: theme.colors.primaryText
            selectionColor: theme.colors.accent
            selectByMouse: true
            font.family: Fonts.text
            font.pixelSize: theme.typography.status
            onTextChanged: root.refused = false
            onAccepted: {
                const said = text.trim()
                if (said === "") return
                if (root.prompt === "url") {
                    if (!/^https?:\/\/\S+$/i.test(said)) { root.refused = true; return }
                    root.player.ask("url", { url: said }); root.endPrompt()
                } else if (root.prompt === "preset") {
                    if (root.equalizer.keep(said, root.player.eq.gains)) root.endPrompt(); else root.refused = true
                } else root.player.ask("save", { name: said, replace: root.refused })
            }
            Keys.onEscapePressed: event => { root.endPrompt(); event.accepted = true }
            StyledText { visible: entry.text === ""; anchors.verticalCenter: parent.verticalCenter; text: root.prompt === "url" ? "https://…  a song or a radio station" : root.prompt === "preset" ? "Name of the preset" : "Name of the playlist"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
        }
        Row {
            id: promptButtons
            anchors.right: parent.right; anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            StyledText { visible: root.refused; anchors.verticalCenter: parent.verticalCenter; text: root.prompt === "url" ? "Not a web address" : root.prompt === "preset" ? "That name is taken" : "Already there"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            MusicChip { chosen: true; text: root.prompt === "url" ? "Add" : root.refused && root.prompt === "save" ? "Replace" : "Save"; onClicked: entry.accepted() }
            MusicChip { text: "Cancel"; onClicked: root.endPrompt() }
        }
    }
    Connections {
        target: root.player
        function onListSaved(answer) { if (root.prompt !== "save") return; if (answer.ok) root.endPrompt(); else root.refused = !!answer.exists }
        function onNoted(text, undo) { note.text = text; note.undo = undo; noteTimer.restart() }
    }

    // What just happened, with a way back.
    Rectangle {
        id: note
        property string text: ""
        property bool undo: false
        visible: opacity > 0
        opacity: noteTimer.running && root.prompt === "" ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - root.edge - (root.showsList ? 50 : 8)
        width: noteRow.width + 28; height: 32; radius: 16
        color: root.solidPanel
        border.width: 1
        border.color: theme.colors.outlineVariant
        Row {
            id: noteRow
            anchors.centerIn: parent
            spacing: 12
            StyledText { text: note.text; textFormat: Text.PlainText; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption }
            TextLink { visible: note.undo && root.player.undoable; text: "Undo"; font.weight: Font.Bold; onClicked: { noteTimer.stop(); root.player.ask("undo") } }
        }
        Timer { id: noteTimer; interval: root.showsList ? 5000 : 2500 }
    }

    ResizeEdges {
        anchors.fill: parent
        strip: root.strip
        edge: root.edge
        wall: root.wall
        tall: root.showsList
        onDragStarted: root.dragStarted()
        onDragged: (dw, dh) => root.dragged(dw, dh)
        onDragEnded: root.dragEnded()
        onBigAsked: root.bigAsked()
    }

    // ---- over everything ----
    FilePicker {
        id: picker
        visible: false
        x: root.edge; y: root.strip
        width: parent.width - x * 2; height: parent.height - y - root.edge
        color: root.solidCard
        buttonColor: theme.colors.notchRaised
        onPicked: path => {
            root.player.ask("add", { paths: [path] })
            if (mode === "folder" || path === folder) visible = false
        }
        onCancelled: visible = false
        onVisibleChanged: if (!visible) root.forceActiveFocus()
    }
    Rectangle {
        id: details
        property var track: null
        visible: false
        x: root.edge; y: root.strip
        width: parent.width - x * 2; height: parent.height - y - root.edge
        radius: 20
        color: root.solidCard
        MouseArea { anchors.fill: parent; onWheel: event => event.accepted = true }
        StyledText { x: 18; y: 16; text: "Track details"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.Bold }
        MusicChip { anchors.right: parent.right; anchors.rightMargin: 12; y: 11; text: "Close"; onClicked: { details.visible = false; root.forceActiveFocus() } }
        Flickable {
            id: detailScroll
            x: 18; y: 50; width: parent.width - 36; height: parent.height - y - 12
            clip: true
            contentHeight: detailColumn.height
            boundsBehavior: Flickable.StopAtBounds
            FastWheel { flickable: detailScroll; step: 60 }
            Column {
                id: detailColumn
                width: parent.width
                spacing: 7
                Repeater {
                    model: {
                        const t = details.track
                        if (!t) return []
                        return [["Title", t.title], ["Artist", t.artist], ["Album", t.album], ["Track", t.number || ""], ["Year", t.year], ["Genre", t.genre],
                            ["Length", t.length ? root.player.clock(t.length) : ""], ["Format", String(t.format).toUpperCase()], ["Bit rate", t.kbps ? t.kbps + " kb/s" : ""],
                            ["Sample rate", t.rate ? t.rate / 1000 + " kHz" : ""], ["Channels", t.channels || ""], ["File", t.path]].filter(f => f[1])
                    }
                    Row {
                        id: fact
                        required property var modelData
                        width: detailColumn.width
                        StyledText { width: 96; text: fact.modelData[0]; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
                        StyledText { width: parent.width - 96; wrapMode: Text.WrapAnywhere; textFormat: Text.PlainText; text: fact.modelData[1]; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption }
                    }
                }
            }
        }
    }
    MusicMenu { id: menu; onOpenChanged: if (!open && root.prompt === "" && !picker.visible) root.forceActiveFocus() }
}
