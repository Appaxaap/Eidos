pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// The music player's playlist: click to choose, Ctrl and Shift for more, a
// double click plays, dragging moves. Files can be dropped on it.
Rectangle {
    id: root
    required property var player
    required property var prefs
    property var chosen: ({})               // ids
    property int anchor: -1                 // where a Shift click reaches from
    property int cursor: -1                 // where the arrow keys are
    readonly property var picked: player.tracks.filter(t => chosen[t.id]).map(t => t.id)
    readonly property bool busy: mouse.moving || headings.busy
    readonly property alias columns: cols
    signal columnsAsked(real x, real y)     // a right click on the headings
    readonly property int rowHeight: 34
    property var levels: []                 // the bars, for the song that plays
    property alias footer: footerRow.data
    signal menuAsked(real x, real y)        // over a song
    radius: 20
    color: Qt.alpha(theme.colors.primaryText, 0.05)
    clip: true
    Theme { id: theme; host: root }

    function choose(ids) { const next = {}; for (const id of ids) next[id] = true; chosen = next }
    function one(index) {
        const t = player.tracks[index]
        if (!t) return
        choose([t.id]); anchor = cursor = index
        reveal(index)
    }
    function reach(index) {
        const from = Math.max(0, anchor)
        choose(player.tracks.slice(Math.min(from, index), Math.max(from, index) + 1).map(t => t.id))
        cursor = index
        reveal(index)
    }
    function reveal(index) {
        const y = index * rowHeight
        if (y < list.contentY) list.contentY = y
        else if (y + rowHeight > list.contentY + list.height) list.contentY = y + rowHeight - list.height
    }
    function revealPlaying() {
        const i = player.tracks.findIndex(t => t.id === player.current)
        if (i >= 0) list.contentY = Math.max(0, Math.min(list.contentHeight - list.height, i * rowHeight - list.height / 2 + rowHeight / 2))
    }
    // The list came anew: stay where it was, and forget songs that are gone.
    property real keptY: 0
    Connections {
        target: root.player
        function onTracksChanged() {
            root.checkOrder()
            const here = {}
            for (const t of root.player.tracks) if (root.chosen[t.id]) here[t.id] = true
            if (Object.keys(here).length !== Object.keys(root.chosen).length) root.chosen = here
            root.cursor = Math.min(root.cursor, root.player.tracks.length - 1)
            root.anchor = Math.min(root.anchor, root.player.tracks.length - 1)
        }
    }

    MusicColumns { id: cols; prefs: root.prefs }
    MusicHeadings {
        id: headings
        x: list.x; y: 8
        width: list.width
        columns: cols
        sorted: root.sorted
        onMenuAsked: x => root.columnsAsked(headings.x + x, headings.y + headings.height)
        onSortAsked: by => {
            root.sorting = { by: by, down: !!root.sorted && root.sorted.by === by && !root.sorted.down }
            root.player.ask("sort", root.sorting)
        }
    }
    // The arrow on a heading holds for as long as the list stays in that order.
    property var sorting: null
    property var sorted: null
    property string order: ""
    function checkOrder() {
        const now = player.tracks.map(t => t.id).join()
        if (sorting) { sorted = sorting; sorting = null }
        else if (now !== order) sorted = null
        order = now
    }

    ListView {
        id: list
        x: 8; y: 42
        width: parent.width - (contentHeight > height ? 24 : 16)      // beside the scrollbar
        // Whole rows: none is cut in half.
        height: Math.max(1, Math.floor((parent.height - y - 48) / root.rowHeight)) * root.rowHeight
        clip: true
        interactive: false
        boundsBehavior: Flickable.StopAtBounds
        model: root.player.tracks.length
        onContentYChanged: if (contentHeight > height) root.keptY = contentY
        onCountChanged: Qt.callLater(() => { list.contentY = Math.max(0, Math.min(list.contentHeight - list.height, root.keptY)) })
        FastWheel { flickable: list; step: root.rowHeight * 3 }
        delegate: Rectangle {
            id: row
            required property int index
            readonly property var track: root.player.tracks[index] ?? ({})
            readonly property bool here: track.id === root.player.current
            readonly property bool selected: !!root.chosen[track.id]
            readonly property color ink: here ? theme.colors.accent : theme.colors.primaryText
            width: list.width; height: root.rowHeight; radius: 11
            color: Qt.alpha(here && !selected ? theme.colors.accent : theme.colors.primaryText, selected ? 0.17 : here ? 0.1 : mouse.over === index && !mouse.moving ? 0.07 : 0)
            opacity: track.missing ? 0.45 : 1
            // The song that plays, in place of its number: three bars of its own.
            Row {
                id: playingIcon
                visible: row.here && root.player.status !== "stopped" && place !== undefined
                readonly property var place: headings.places.find(c => c.id === "num")
                x: place ? place.x + place.w - 10 - width : 0
                y: 10; height: 14
                spacing: 2
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        y: 14 - height
                        width: 3; radius: 1
                        height: root.player.playing ? Math.max(3, Math.round(14 * (root.levels[2 + index * 5] ?? [0.5, 0.9, 0.35][index]))) : 3
                        color: theme.colors.accent
                    }
                }
            }
            Repeater {
                model: headings.places.length
                StyledText {
                    required property int index
                    readonly property var place: headings.places[index] ?? { id: "title", x: 0, w: 0 }
                    readonly property bool main: place.id === "title"
                    x: place.x + 10; width: Math.max(0, place.w - 20)
                    Behavior on x { enabled: headings.moving && !Motion.reduced; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    y: Math.round((root.rowHeight - height) / 2)
                    visible: place.id !== "num" || !playingIcon?.visible
                    horizontalAlignment: cols.def(place.id).right ? Text.AlignRight : Text.AlignLeft
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: row ? cols.words(place.id, row.track, row.index, root.player.clock) : ""
                    color: main || (row.here && place.id === "length") ? row.ink : theme.colors.secondaryText
                    font.pixelSize: main ? theme.typography.status : theme.typography.caption
                    font.weight: !main ? Font.Normal : row.here ? Font.Bold : Font.Medium
                    font.features: ({ "tnum": 1 })
                }
            }
        }
    }
    // One for all rows, so a drag goes on when its row scrolls away.
    MouseArea {
        id: mouse
        anchors.fill: list
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        readonly property int over: containsMouse ? at(mouseY) : -1
        property bool moving: false
        property real startY: 0
        property int slot: -1               // the gap it would go into
        property bool lift: false           // choose only this one when let go without moving
        function at(y: real): int {
            const i = Math.floor((y + list.contentY - list.originY) / root.rowHeight)
            return i >= 0 && i < root.player.tracks.length ? i : -1
        }
        function follow() { slot = Math.max(0, Math.min(root.player.tracks.length, Math.round((mouseY + list.contentY - list.originY) / root.rowHeight))) }
        onPressed: event => {
            const i = at(event.y), t = root.player.tracks[i]
            startY = event.y; lift = false
            if (!t) { root.choose([]); return }
            if (event.button === Qt.RightButton) { if (!root.chosen[t.id]) root.one(i); root.menuAsked(event.x + list.x, event.y + list.y); return }
            if (event.modifiers & Qt.ShiftModifier) root.reach(i)
            else if (event.modifiers & Qt.ControlModifier) {
                const next = Object.assign({}, root.chosen)
                if (next[t.id]) delete next[t.id]; else next[t.id] = true
                root.chosen = next; root.anchor = root.cursor = i
            }
            else if (root.chosen[t.id]) lift = true
            else root.one(i)
        }
        onPositionChanged: event => {
            if (!(pressedButtons & Qt.LeftButton) || !root.picked.length) return
            if (!moving && Math.abs(event.y - startY) > 7) moving = true
            if (moving) follow()
        }
        onReleased: event => {
            if (moving) root.player.ask("move", { ids: root.picked, to: slot })
            else if (lift) root.one(at(event.y))
            moving = false
        }
        onCanceled: moving = false
        onDoubleClicked: event => { const t = root.player.tracks[at(event.y)]; if (t && event.button === Qt.LeftButton) root.player.ask("play", { id: t.id }) }
        Timer {
            interval: 30; repeat: true
            running: mouse.moving && (mouse.mouseY < 14 || mouse.mouseY > mouse.height - 14)
            onTriggered: {
                list.contentY = Math.max(0, Math.min(Math.max(0, list.contentHeight - list.height), list.contentY + (mouse.mouseY < 14 ? -8 : 8)))
                mouse.follow()
            }
        }
    }
    Rectangle { visible: mouse.moving; x: 14; width: parent.width - 28; height: 2; radius: 1; color: theme.colors.accent; y: list.y + Math.max(0, Math.min(list.height - 2, mouse.slot * root.rowHeight - list.contentY - 1)) }

    // The scrollbar.
    Item {
        visible: list.contentHeight > list.height + 1
        anchors.right: parent.right; anchors.rightMargin: 3
        y: list.y; width: 10; height: list.height
        Rectangle {
            id: thumb
            readonly property real room: parent.height - height
            anchors.horizontalCenter: parent.horizontalCenter
            width: barMouse.containsMouse || barMouse.pressed ? 6 : 4; radius: 3
            height: Math.max(28, parent.height * list.height / Math.max(1, list.contentHeight))
            y: room * Math.max(0, Math.min(1, list.contentY / Math.max(1, list.contentHeight - list.height)))
            color: theme.colors.secondaryText
        }
        MouseArea {
            id: barMouse
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            function go(y: real) { list.contentY = Math.max(0, Math.min(1, (y - thumb.height / 2) / Math.max(1, thumb.room))) * (list.contentHeight - list.height) }
            onPressed: event => go(event.y)
            onPositionChanged: event => { if (pressed) go(event.y) }
        }
    }

    Column {
        visible: root.player.tracks.length === 0
        anchors.centerIn: list
        spacing: 6
        Glyph { anchors.horizontalCenter: parent.horizontalCenter; code: "queue_music"; size: 30; color: theme.colors.secondaryText }
        StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: root.player.installed ? "Add music, or drop files here" : "Install mpv to play music"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
    }

    DropArea {
        id: drop
        anchors.fill: parent
        onEntered: event => event.accepted = event.hasUrls
        onDropped: event => {
            if (!event.hasUrls) return
            const y = drop.mapToItem(list, event.x, event.y).y + list.contentY
            root.player.ask("add", { paths: event.urls.map(u => String(u)), at: Math.max(0, Math.min(root.player.tracks.length, Math.round(y / root.rowHeight))) })
            event.accept(Qt.CopyAction)
        }
        Rectangle { visible: drop.containsDrag; anchors.fill: parent; radius: 20; color: "transparent"; border.width: 2; border.color: theme.colors.accent }
    }

    Item { id: footerRow; x: 12; width: parent.width - 24; height: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 10 }
}
