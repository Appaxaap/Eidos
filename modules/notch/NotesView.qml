pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import "../../ui"
import "../../ui/components"

// The notes: a board of them, and one opened to write in. A note grows out of
// its place on the board, and has a size of its own, by its edges.
Item {
    id: root
    required property var notes             // services/Notes.qml
    required property var prefs
    property bool open: true
    property int edge: 16
    property int wall: 0
    signal dismissed()
    signal dragStarted()
    signal dragged(real dw, real dh)
    signal dragEnded()
    signal bigAsked()
    // Just typed: the panel does not close in the middle of a word.
    readonly property bool busy: typed.running
    readonly property bool pinned: prefs.values.notesKeepOpen
    focus: true
    Theme { id: theme; host: root }
    NoteLook { id: look }
    Timer { id: typed; interval: 1500 }

    readonly property bool writing: notes.open !== ""
    property string words: ""               // searched for
    readonly property var shown: notes.shown(words)

    function start() {
        if (writing) { sheet.load(); grown = 1; sheet.focusBody() } else { grown = 0; forceActiveFocus() }
    }
    Component.onCompleted: start()
    onOpenChanged: if (open) start(); else { sheet.keep(); notes.save() }
    Connections { target: root.notes; function onReadyChanged() { root.start() } }

    // ---- from the board to a note and back ----
    property real grown: 0                  // 0 the board, 1 the note
    property rect cradle: Qt.rect(width / 2 - 100, height / 2 - 70, 200, 140)
    NumberAnimation { id: grow; target: root; property: "grown"; to: 1; duration: Motion.reduced ? 1 : 340; easing.type: Easing.OutCubic; onFinished: sheet.focusBody() }
    NumberAnimation { id: shrink; target: root; property: "grown"; to: 0; duration: Motion.reduced ? 1 : 260; easing.type: Easing.InOutCubic }
    function openNote(id, card) {
        if (card) { const p = card.mapToItem(root, 0, 0); cradle = Qt.rect(p.x, p.y, card.width, card.height) }
        else cradle = Qt.rect(width / 2 - 100, height / 2 - 70, 200, 140)
        notes.open = id
        sheet.load()
        shrink.stop(); grow.restart()
    }
    function newNote(colour, card) {
        const c = colour || prefs.values.notesColour
        prefs.values.notesColour = c
        openNote(notes.create(c, prefs.values.notesPaper), card)
    }
    function closeNote() {
        sheet.keep()
        notes.shut()
        grow.stop(); shrink.restart()
        forceActiveFocus()
    }

    Keys.onEscapePressed: if (words !== "") search.text = ""; else dismissed()
    Keys.onPressed: event => {
        if (writing) return
        if (event.matches(StandardKey.New)) { newNote("", null); event.accepted = true }
        else if (event.matches(StandardKey.Undo) && notes.removed) { notes.undo(); event.accepted = true }
        else if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            search.text += event.text; search.forceActiveFocus(); event.accepted = true
        }
    }

    // ---- the board ----
    Item {
        id: board
        anchors.fill: parent
        visible: root.grown < 1
        opacity: 1 - root.grown
        enabled: !root.writing

        Row {
            id: top
            x: 20; y: 16
            height: 36
            spacing: 10
            StyledText { anchors.verticalCenter: parent.verticalCenter; renderType: Text.NativeRendering; text: "Notes"; color: theme.colors.primaryText; font.pixelSize: 24; font.weight: Font.ExtraBold; font.letterSpacing: -0.6 }
            StyledText { anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 3; visible: root.notes.list.length > 0; text: root.notes.list.length; color: theme.colors.secondaryText; font.pixelSize: theme.typography.body; font.weight: Font.DemiBold }
        }
        Rectangle {
            id: searchBox
            visible: root.notes.list.length > 0
            anchors.right: keepOpen.left; anchors.rightMargin: 8
            y: 16
            width: 210; height: 36; radius: 18
            color: theme.colors.notchRaised
            Glyph { x: 12; anchors.verticalCenter: parent.verticalCenter; code: "search"; size: 16; color: theme.colors.secondaryText }
            TextInput {
                id: search
                x: 36; width: parent.width - 50; anchors.verticalCenter: parent.verticalCenter
                clip: true
                color: theme.colors.primaryText
                selectionColor: theme.colors.accent
                font.family: Fonts.text; font.pixelSize: theme.typography.status
                onTextChanged: root.words = text
                Keys.onEscapePressed: { if (text !== "") text = ""; else root.forceActiveFocus() }
                onAccepted: if (root.shown.length) root.openNote(root.shown[0].id, null)
                StyledText { visible: parent.text === ""; text: "Search"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
            }
        }
        IconButton { id: keepOpen; anchors.right: parent.right; anchors.rightMargin: 20; y: 16; implicitWidth: 36; implicitHeight: 36; code: "keep"; active: root.pinned; onClicked: root.prefs.values.notesKeepOpen = !root.pinned }

        Flickable {
            id: view
            anchors.top: top.bottom; anchors.topMargin: 6
            anchors.bottom: parent.bottom
            width: parent.width
            contentHeight: cards.height + 36
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            FastWheel { flickable: view }
            Grid {
                id: cards
                x: 20; y: 12
                width: parent.width - 40
                columns: 3
                spacing: 16
                readonly property real cell: (width - spacing * 2) / 3
                move: Transition { enabled: !Motion.reduced; NumberAnimation { properties: "x,y"; duration: 260; easing.type: Easing.OutCubic } }

                // A new one: the plus, or a colour straight away.
                Item {
                    id: fresh
                    visible: root.words === ""
                    width: cards.cell; height: 144
                    Rectangle {
                        anchors.fill: parent
                        radius: 14
                        color: freshMouse.containsMouse ? Qt.alpha(theme.colors.accent, 0.12) : Qt.alpha(theme.colors.primaryText, 0.03)
                        border.width: 1.5
                        border.color: freshMouse.containsMouse ? theme.colors.accent : Qt.alpha(theme.colors.primaryText, 0.16)
                        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
                    }
                    MouseArea { id: freshMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.newNote("", fresh) }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 24; width: 46; height: 46; radius: 23
                        color: theme.colors.accent
                        rotation: freshMouse.containsMouse && !Motion.reduced ? 90 : 0
                        scale: freshMouse.pressed ? 0.88 : 1
                        Behavior on rotation { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
                        Behavior on scale { NumberAnimation { duration: theme.animation.press } }
                        Glyph { anchors.centerIn: parent; code: "add"; size: 26; color: theme.colors.background }
                    }
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; y: 78; text: "New note"; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 108; spacing: 2
                        Repeater {
                            model: look.colours
                            Item {
                                id: dot
                                required property var modelData
                                width: 20; height: 22
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: dotMouse.containsMouse ? 19 : 14; height: width; radius: width / 2
                                    color: dot.modelData.paper
                                    border.width: dot.modelData.id === "night" ? 1 : 0; border.color: theme.colors.secondaryText
                                    Behavior on width { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutBack } }
                                }
                                MouseArea { id: dotMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.newNote(dot.modelData.id, fresh) }
                            }
                        }
                    }
                }
                Repeater {
                    model: root.shown.map(n => n.id)
                    Item {
                        id: card
                        required property string modelData
                        required property int index
                        readonly property var note: root.notes.find(modelData) ?? ({ title: "", plain: "", colour: "sun", pinned: false, edited: 0 })
                        readonly property var tint: look.of(note.colour)
                        width: cards.cell; height: 144
                        z: hover.hovered ? 2 : 1
                        // They fall into place one after the other.
                        property real landed: Motion.reduced ? 1 : 0
                        Component.onCompleted: if (!Motion.reduced) land.start()
                        SequentialAnimation { id: land; PauseAnimation { duration: 60 + Math.min(card.index, 9) * 35 } NumberAnimation { target: card; property: "landed"; to: 1; duration: 320; easing.type: Easing.OutBack } }
                        opacity: Math.min(1, landed) * (root.notes.open === modelData ? 0 : 1)
                        Item {
                            anchors.fill: parent
                            rotation: hover.hovered && !Motion.reduced ? 0 : look.lean(card.modelData) + (1 - card.landed) * 9
                            scale: (cardMouse.pressed ? 0.97 : hover.hovered ? 1.035 : 1) * (0.86 + 0.14 * card.landed)
                            Behavior on rotation { enabled: card.landed === 1; NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
                            Behavior on scale { enabled: card.landed === 1; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            RectangularShadow { anchors.fill: parent; anchors.bottomMargin: 8; offset.y: hover.hovered ? 9 : 4; radius: 10; blur: hover.hovered ? 22 : 12; color: Qt.rgba(0, 0, 0, 0.42) }
                            NotePaper { anchors.fill: parent; paper: card.tint.paper; ink: card.tint.ink }
                            StyledText {
                                id: head
                                x: 14; y: 12; width: parent.width - 28 - (card.note.pinned || hover.hovered ? 26 : 0)
                                elide: Text.ElideRight; textFormat: Text.PlainText
                                text: card.note.title || card.note.plain.trim().split("\n")[0] || "Empty note"
                                color: card.tint.ink; font.pixelSize: theme.typography.body; font.weight: Font.Bold
                            }
                            StyledText {
                                x: 14; y: 35; width: parent.width - 28; height: 78
                                wrapMode: Text.Wrap; elide: Text.ElideRight; maximumLineCount: 5; textFormat: Text.PlainText
                                text: card.note.title ? card.note.plain.trim() : card.note.plain.trim().split("\n").slice(1).join("\n").trim()
                                color: Qt.alpha(card.tint.ink, 0.78); font.pixelSize: theme.typography.caption
                            }
                            StyledText { x: 14; y: parent.height - 24; text: look.when(card.note.edited); color: Qt.alpha(card.tint.ink, 0.55); font.pixelSize: theme.typography.label; font.weight: Font.DemiBold }
                            MouseArea { id: cardMouse; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openNote(card.modelData, card) }
                            InkButton { visible: card.note.pinned || hover.hovered; ink: card.tint.ink; x: parent.width - 34; y: 7; width: 26; height: 26; size: 15; code: "keep"; on: card.note.pinned; onClicked: root.notes.change(card.modelData, { pinned: !card.note.pinned }) }
                            InkButton { visible: hover.hovered; ink: card.tint.ink; x: parent.width - 48; y: parent.height - 32; width: 26; height: 26; size: 15; code: "delete"; onClicked: root.notes.remove(card.modelData) }
                        }
                        HoverHandler { id: hover }
                    }
                }
            }
            Column {
                visible: root.notes.ready && root.notes.list.length === 0
                x: cards.x + cards.cell + 30; y: 58
                spacing: 4
                StyledText { text: "Nothing written down yet"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body; font.weight: Font.DemiBold }
                StyledText { text: "Press the plus, or pick a colour to start on"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            }
            StyledText { visible: root.words !== "" && root.shown.length === 0; anchors.horizontalCenter: parent.horizontalCenter; y: 90; text: "No note says that"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.body }
        }
    }

    component InkButton: Item {
        id: ib
        property string code: ""
        property color ink: "black"
        property bool on: false
        property int size: 18
        signal clicked()
        width: 32; height: 32
        scale: ibMouse.pressed ? 0.88 : 1
        Behavior on scale { NumberAnimation { duration: theme.animation.press } }
        Rectangle { anchors.fill: parent; radius: 10; color: Qt.alpha(ib.ink, ib.on ? 0.2 : ibMouse.containsMouse ? 0.12 : 0) }
        Glyph { anchors.centerIn: parent; code: ib.code; size: ib.size; color: ib.ink; opacity: ib.on || ibMouse.containsMouse ? 1 : 0.7 }
        MouseArea { id: ibMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: ib.clicked() }
    }

    // ---- one note ----
    Item {
        id: sheet
        readonly property real t: root.grown
        readonly property var note: root.notes.current ?? last
        property var last: ({ id: "", title: "", html: "", plain: "", colour: "sun", paper: "lines", pinned: false, edited: 0 })
        readonly property var tint: look.of(note.colour)
        readonly property int step: 26
        property bool loading: false
        property string loaded: ""
        visible: t > 0
        enabled: root.writing
        x: root.cradle.x + (root.edge - root.cradle.x) * t
        y: root.cradle.y + (12 - root.cradle.y) * t
        width: root.cradle.width + (root.width - root.edge * 2 - root.cradle.width) * t
        height: root.cradle.height + (root.height - 12 - root.edge - 4 - root.cradle.height) * t
        rotation: Motion.reduced ? 0 : look.lean(note.id) * (1 - t)

        function load() {
            const n = root.notes.current
            if (!n) return
            last = n
            loading = true
            loaded = n.id
            title.text = n.title
            // Every line as tall as the paper's; what is typed after it takes that over.
            body.text = n.html || '<p style="margin:0px; line-height:' + step + 'px; -qt-line-height-type:fixed;">x</p>'
            if (!n.html) body.remove(0, 1)      // an empty line would not keep its height
            body.cursorPosition = body.length
            loading = false
        }
        // What is on the sheet, into the note.
        function keep() {
            saver.stop()
            const n = root.notes.find(loaded)
            if (!n) return
            const plain = root.said(0, body.length)
            const what = {}
            if (n.title !== title.text) what.title = title.text
            if (n.plain !== plain || changed) { what.html = plain.trim() === "" ? "" : body.text; what.plain = plain }
            changed = false
            if (Object.keys(what).length) root.notes.change(loaded, what)
            last = root.notes.find(loaded) ?? last
        }
        property bool changed: false
        Timer { id: saver; interval: 600; onTriggered: sheet.keep() }
        function touched() { if (loading) return; changed = true; typed.restart(); saver.restart() }
        function focusBody() { if (title.text === "" && body.length === 0) title.forceActiveFocus(); else body.forceActiveFocus() }

        NotePaper {
            anchors.fill: parent
            paper: sheet.tint.paper; ink: sheet.tint.ink
            fold: 26; corner: 16
            step: sheet.step
            pattern: sheet.t > 0.98 ? sheet.note.paper : "plain"
            from: area.y + 2; scrolled: area.contentY
            Behavior on paper { ColorAnimation { duration: 260 } }
        }
        Item {
            id: inside
            anchors.fill: parent
            opacity: Math.max(0, sheet.t * 2 - 1)
            InkButton { id: backButton; x: 10; y: 10; ink: sheet.tint.ink; code: "arrow_back"; onClicked: root.closeNote() }
            TextInput {
                id: title
                x: 50; y: 10; height: 32
                width: tools.x - x - 8
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                color: sheet.tint.ink
                selectionColor: Qt.alpha(sheet.tint.ink, 0.25); selectedTextColor: sheet.tint.ink
                font.family: Fonts.text; font.pixelSize: 20; font.weight: Font.ExtraBold; font.letterSpacing: -0.3
                maximumLength: 120
                onTextEdited: sheet.touched()
                onAccepted: body.forceActiveFocus()
                Keys.onDownPressed: body.forceActiveFocus()
                Keys.onEscapePressed: root.closeNote()
                StyledText { visible: parent.text === ""; anchors.verticalCenter: parent.verticalCenter; text: "Title"; color: Qt.alpha(sheet.tint.ink, 0.4); font.pixelSize: 20; font.weight: Font.ExtraBold }
            }
            Row {
                id: tools
                anchors.right: parent.right; anchors.rightMargin: 10
                y: 10
                spacing: 2
                InkButton { id: copyButton; ink: sheet.tint.ink; code: copied.running ? "check" : "copy"; onClicked: { root.copyAll(); copied.restart() } Timer { id: copied; interval: 1200 } }
                InkButton { ink: sheet.tint.ink; code: "delete"; onClicked: { const id = sheet.loaded; sheet.keep(); root.closeNote(); root.notes.remove(id) } }
                InkButton { ink: sheet.tint.ink; code: "keep"; on: root.pinned; onClicked: root.prefs.values.notesKeepOpen = !root.pinned }
            }
            Flickable {
                id: area
                x: 10; y: 50
                width: parent.width - 20
                height: parent.height - y - bar.height - 14
                contentHeight: Math.max(height, body.height)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: false          // the mouse selects; the wheel scrolls
                FastWheel { flickable: area }
                function reveal() {
                    const r = body.cursorRectangle
                    if (r.y < contentY) contentY = Math.max(0, r.y - 4)
                    else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height + 4
                }
                TextEdit {
                    id: body
                    width: area.width
                    height: Math.max(area.height, contentHeight + 12)
                    leftPadding: 14; rightPadding: 14; topPadding: 6
                    textFormat: TextEdit.RichText
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    persistentSelection: true
                    color: sheet.tint.ink
                    selectionColor: Qt.alpha(sheet.tint.ink, 0.22); selectedTextColor: sheet.tint.ink
                    font.family: Fonts.text; font.pixelSize: 15
                    onTextChanged: sheet.touched()
                    onCursorRectangleChanged: area.reveal()
                    Keys.onEscapePressed: root.closeNote()
                    Keys.onPressed: event => root.bodyKey(event)
                    StyledText { visible: body.length === 0; x: 14; y: 6; text: "Write something…"; color: Qt.alpha(sheet.tint.ink, 0.4); font.pixelSize: 15 }
                }
                // A click on a box ticks it; every other goes to the text.
                MouseArea {
                    anchors.fill: body
                    acceptedButtons: Qt.LeftButton
                    hoverEnabled: true
                    property int box: -1
                    function boxAt(x, y) {
                        const p = body.positionAt(x, y)
                        for (const q of [p, p - 1]) {
                            if (q < 0 || !"☐☑".includes(body.getText(q, q + 1) || " ")) continue
                            const a = body.positionToRectangle(q), b = body.positionToRectangle(q + 1)
                            if (y >= a.y && y <= a.y + a.height && x >= a.x - 3 && x <= b.x + 3) return q
                        }
                        return -1
                    }
                    onPositionChanged: event => box = boxAt(event.x, event.y)
                    cursorShape: box >= 0 ? Qt.PointingHandCursor : Qt.IBeamCursor
                    onPressed: event => { const q = boxAt(event.x, event.y); if (q < 0) { event.accepted = false; return } root.tick(q) }
                }
            }
            // ---- what can be done to the text, and the sheet's looks ----
            Row {
                id: bar
                x: 10
                anchors.bottom: parent.bottom; anchors.bottomMargin: 8
                height: 32
                spacing: 2
                InkButton { ink: sheet.tint.ink; code: "checklist"; onClicked: root.prefix("☐") }
                InkButton { ink: sheet.tint.ink; code: "format_list_bulleted"; onClicked: root.prefix("•") }
                InkButton { ink: sheet.tint.ink; code: "title"; on: body.cursorSelection.font.pixelSize > 18; onClicked: root.heading() }
                InkButton { ink: sheet.tint.ink; code: "format_bold"; on: body.cursorSelection.font.bold; onClicked: root.style("bold") }
                InkButton { ink: sheet.tint.ink; code: "format_italic"; on: body.cursorSelection.font.italic; onClicked: root.style("italic") }
                InkButton { ink: sheet.tint.ink; code: "format_strikethrough"; on: body.cursorSelection.font.strikeout; onClicked: root.style("strikeout") }
            }
            Row {
                id: looks
                anchors.right: parent.right; anchors.rightMargin: 34
                anchors.verticalCenter: bar.verticalCenter
                height: 32
                spacing: 1
                visible: bar.x + bar.width + 16 < x
                Repeater {
                    model: look.colours
                    Item {
                        id: swatch
                        required property var modelData
                        width: 22; height: 32
                        Rectangle {
                            anchors.centerIn: parent
                            width: swatchMouse.containsMouse ? 19 : 15; height: width; radius: width / 2
                            color: swatch.modelData.paper
                            border.width: sheet.note.colour === swatch.modelData.id ? 2.5 : 1
                            border.color: sheet.note.colour === swatch.modelData.id ? sheet.tint.ink : Qt.alpha(sheet.tint.ink, 0.35)
                            Behavior on width { NumberAnimation { duration: theme.animation.fast } }
                        }
                        MouseArea { id: swatchMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.notes.change(sheet.loaded, { colour: swatch.modelData.id }); root.prefs.values.notesColour = swatch.modelData.id } }
                    }
                }
                InkButton {
                    ink: sheet.tint.ink
                    code: ({ plain: "rectangle", lines: "notes", dots: "drag_indicator", grid: "grid_on" })[sheet.note.paper] ?? "notes"
                    onClicked: {
                        const next = look.papers[(look.papers.indexOf(sheet.note.paper) + 1) % look.papers.length]
                        root.notes.change(sheet.loaded, { paper: next }); root.prefs.values.notesPaper = next
                    }
                }
            }
        }
    }

    // ---- editing ----
    readonly property var marks: ["☐", "☑", "•"]
    // insert() reads its text as HTML.
    function safe(text) { return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/\r?\n/g, "<br/>").replace(/ {2}/g, " &nbsp;").replace(/^ | $/g, "&nbsp;") }
    // Rich text ends its lines with signs of its own.
    function said(from, to) { return body.getText(from, to).replace(/[\u2028\u2029]/g, "\n").replace(/\u00a0/g, " ") }
    function lineStart(p) { return said(0, p).lastIndexOf("\n") + 1 }
    function lineEnd(p) { const i = said(p, body.length).indexOf("\n"); return i < 0 ? body.length : p + i }
    function markOf(start) { const c = body.getText(start, start + 1); return marks.includes(c) ? c : "" }
    function strike(from, to, on) {
        if (to <= from) return
        const at = body.cursorPosition
        body.select(from, to)
        body.cursorSelection.font.strikeout = on
        body.deselect()
        body.cursorPosition = Math.min(at, body.length)
    }
    function tick(p) {
        const done = body.getText(p, p + 1) === "☐", at = body.cursorPosition
        body.remove(p, p + 1)
        body.insert(p, done ? "☑" : "☐")
        body.cursorPosition = Math.min(at, body.length)
        strike(p + 2, lineEnd(p), done)
    }
    // Starts the chosen lines with a mark, or takes it off again.
    function prefix(mark) {
        const starts = [], end = body.selectionEnd
        let p = lineStart(body.selectionStart)
        while (true) { starts.push(p); const e = lineEnd(p); if (e >= end || e >= body.length) break; p = e + 1 }
        const same = m => m === mark || (mark === "☐" && m === "☑")
        const off = starts.every(s => same(markOf(s)))
        let at = body.cursorPosition
        body.deselect()
        for (const s of starts.reverse()) {
            const had = markOf(s)
            if (had === "☑") strike(s + 2, lineEnd(s), false)
            if (had !== "") { body.remove(s, s + 2); if (at > s) at = Math.max(s, at - 2) }
            if (!off) { body.insert(s, mark + "&nbsp;"); if (at >= s) at += 2 }
        }
        body.cursorPosition = Math.min(at, body.length)
        body.forceActiveFocus()
    }
    function style(what) { body.cursorSelection.font[what] = !body.cursorSelection.font[what]; body.forceActiveFocus(); sheet.touched() }
    function heading() {
        const at = body.cursorPosition, from = lineStart(body.selectionStart), to = lineEnd(body.selectionEnd), big = body.cursorSelection.font.pixelSize > 18
        if (to > from) body.select(from, to)
        body.cursorSelection.font.pixelSize = big ? 15 : 22
        body.cursorSelection.font.bold = !big
        body.deselect(); body.cursorPosition = at
        body.forceActiveFocus(); sheet.touched()
    }
    function copyAll() { hands.text = (title.text ? title.text + "\n\n" : "") + said(0, body.length); hands.selectAll(); hands.copy() }
    TextEdit { id: hands; visible: false; textFormat: TextEdit.PlainText }
    TextEdit { id: pasted; visible: false; textFormat: TextEdit.PlainText }
    function bodyKey(event) {
        typed.restart()
        if (event.matches(StandardKey.Bold)) style("bold")
        else if (event.matches(StandardKey.Italic)) style("italic")
        else if (event.matches(StandardKey.Paste)) {
            // Words only: colours and fonts from elsewhere would not suit the paper.
            pasted.clear(); pasted.paste()
            if (body.selectionEnd > body.selectionStart) body.remove(body.selectionStart, body.selectionEnd)
            if (pasted.length) body.insert(body.cursorPosition, safe(pasted.text))
        }
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier) && body.selectionStart === body.selectionEnd) {
            const s = lineStart(body.cursorPosition), mark = markOf(s)
            if (mark === "") return
            // Enter on an empty one ends the list.
            if (lineEnd(s) <= s + 2) { body.remove(s, lineEnd(s)); event.accepted = true; return }
            Qt.callLater(() => { body.insert(body.cursorPosition, (mark === "•" ? "•" : "☐") + "&nbsp;"); body.cursorSelection.font.strikeout = false })
            return
        }
        else return
        event.accepted = true
    }

    // ---- thrown away by mistake ----
    Rectangle {
        visible: opacity > 0
        opacity: root.notes.removed && !root.writing ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 14
        width: undoRow.width + 28; height: 38; radius: 19
        color: Qt.rgba(theme.colors.notchHover.r, theme.colors.notchHover.g, theme.colors.notchHover.b, 1)
        Timer { running: root.notes.removed !== null; interval: 12000; onTriggered: root.notes.removed = null }
        Row {
            id: undoRow
            anchors.centerIn: parent
            spacing: 12
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Note deleted"; color: theme.colors.primaryText; font.pixelSize: theme.typography.status }
            TextLink { anchors.verticalCenter: parent.verticalCenter; text: "Undo"; onClicked: root.notes.undo() }
        }
    }
    ResizeEdges {
        anchors.fill: parent
        visible: root.writing && root.grown > 0.99
        strip: 40; edge: root.edge; wall: root.wall
        onDragStarted: root.dragStarted()
        onDragged: (dw, dh) => root.dragged(dw, dh)
        onDragEnded: root.dragEnded()
        onBigAsked: root.bigAsked()
    }
}
