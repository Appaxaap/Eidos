pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// The headings over the playlist. Drag one to move its column, its edge to size
// it; a click sorts, and a right click chooses which there are.
Item {
    id: root
    required property var columns           // MusicColumns.qml
    property var sorted: null               // { by, down } while the list is in that order
    property var live: null                 // while dragging, before it is saved
    readonly property var places: columns.place(live ?? columns.shown, width)
    readonly property bool busy: mouse.what !== ""
    readonly property bool moving: mouse.what === "move"
    signal sortAsked(string by)
    signal menuAsked(real x)
    height: 26
    Theme { id: theme; host: root }

    Repeater {
        model: root.places.length
        Item {
            id: head
            required property int index
            readonly property var place: root.places[index] ?? { id: "title", x: 0, w: 0 }
            readonly property var def: root.columns.def(place.id)
            readonly property bool held: root.moving && mouse.id === place.id
            readonly property bool pointed: !root.busy && mouse.containsMouse && mouse.over === index
            readonly property bool sorts: !!root.sorted && root.sorted.by === def.sort
            x: place.x; width: place.w; height: root.height
            Behavior on x { enabled: root.moving && !Motion.reduced; NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            Rectangle { anchors.fill: parent; anchors.leftMargin: 2; anchors.rightMargin: 2; radius: 8; color: Qt.alpha(theme.colors.primaryText, head.held ? 0.18 : head.pointed ? 0.08 : 0) }
            Row {
                x: head.def.right ? parent.width - width - 10 : 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText {
                    width: Math.min(implicitWidth, Math.max(0, head.width - 20 - (head.sorts ? 13 : 0)))
                    elide: Text.ElideRight
                    text: head.def.label
                    color: head.sorts || head.held ? theme.colors.accent : theme.colors.secondaryText
                    font.pixelSize: theme.typography.label
                    font.weight: Font.DemiBold
                }
                Glyph { visible: head.sorts; anchors.verticalCenter: parent.verticalCenter; code: "expand_more"; size: 11; rotation: root.sorted && root.sorted.down ? 0 : 180; color: theme.colors.accent }
            }
            // The edge to drag.
            Rectangle {
                visible: head.index < root.places.length - 1
                readonly property bool lit: mouse.edge === head.index && (mouse.what === "size" || (!root.busy && mouse.containsMouse))
                x: parent.width - 1; anchors.verticalCenter: parent.verticalCenter
                width: lit ? 3 : 1; height: lit ? 18 : 12; radius: 1
                color: lit ? theme.colors.accent : Qt.alpha(theme.colors.primaryText, 0.2)
            }
        }
    }
    Rectangle { anchors.bottom: parent.bottom; anchors.bottomMargin: -3; width: parent.width; height: 1; color: Qt.alpha(theme.colors.primaryText, 0.1) }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property string what: ""            // "size" or "move" once it is dragged
        property string id: ""              // the column held
        property int over: -1
        property int edge: -1               // the one whose right edge is under the pointer
        property real from: 0
        property var start: []
        cursorShape: what === "size" || (what === "" && edge >= 0) ? Qt.SplitHCursor : what === "move" ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        function look(x: real) {
            const p = root.places
            over = p.findIndex(c => x >= c.x && x < c.x + c.w)
            edge = p.findIndex((c, i) => i < p.length - 1 && Math.abs(x - c.x - c.w) <= 6)
        }
        onPressed: event => {
            look(event.x)
            if (event.button === Qt.RightButton) { root.menuAsked(event.x); return }
            from = event.x
            id = over >= 0 ? root.places[over].id : ""
            start = root.places.map(c => ({ id: c.id, w: c.w }))
            if (edge >= 0) what = "size"
        }
        onPositionChanged: event => {
            if (!(pressedButtons & Qt.LeftButton)) { look(event.x); return }
            if (what === "size") {
                // One grows by what its neighbour gives.
                const a = start[edge], b = start[edge + 1]
                const by = Math.max(Math.min(0, root.columns.def(a.id).least - a.w), Math.min(Math.max(0, b.w - root.columns.def(b.id).least), event.x - from))
                root.live = start.map((c, i) => ({ id: c.id, w: c.w + (i === edge ? by : i === edge + 1 ? -by : 0) }))
                return
            }
            if (what === "" && id !== "" && Math.abs(event.x - from) > 7) { what = "move"; root.live = start }
            if (what !== "move") return
            // Past enough of a neighbour that it will still be held after they swap.
            const p = root.places, at = p.findIndex(c => c.id === id), list = root.live.slice()
            let to = at
            if (at < p.length - 1 && event.x > p[at].x + p[at + 1].w) to = at + 1
            else if (at > 0 && event.x < p[at - 1].x + p[at].w) to = at - 1
            if (to !== at) { list.splice(to, 0, list.splice(at, 1)[0]); root.live = list }
        }
        onReleased: event => {
            if (event.button !== Qt.LeftButton) return
            if (what !== "") { root.columns.save(root.live ?? start); done.restart() }
            else if (id !== "") { const by = root.columns.def(id).sort; if (by) root.sortAsked(by) }
            what = ""
        }
        onCanceled: { what = ""; root.live = null }
    }
    // The setting is in by then.
    Timer { id: done; interval: 150; onTriggered: if (!root.busy) root.live = null }
}
