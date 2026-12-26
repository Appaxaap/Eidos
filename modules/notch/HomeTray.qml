pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../../ui"
import "../../ui/components"

// The buttons of the hover card, in one or two rows. In edit mode they shiver:
// drag one to another place, hide it with its minus, bring one back with a
// plus, and choose the rows and how big the icons are. What does not fit side
// by side goes on further pages, to swipe to like the Pixel tiles.
Item {
    id: root
    required property var prefs
    property bool open: true
    property bool editing: false
    property var lit: ({})
    property var stats: null
    property var keeper: null
    property bool counting: false
    readonly property bool busy: held !== "" || sizer.pressed || spacer.pressed
    signal pageRequested(string page)
    HomeButtons { id: list; prefs: root.prefs }
    Theme { id: theme; host: root }
    readonly property bool named: prefs.values.homeNames
    readonly property bool empty: list.shown.length === 0
    visible: !empty || editing
    implicitHeight: tray.height + (editing ? theme.spacing.sm + tools.height : 0)

    // While one is dragged, the order as it would become.
    property string held: ""
    property var trial: []
    readonly property var usual: list.shown.map(b => b.id)
    readonly property var order: held !== "" ? trial : usual
    // Those that can not be used now (the console, switched off) stay in it.
    function save(next) {
        const all = next.slice()
        list.chosen.forEach((id, i) => { if (!usual.includes(id) && !all.includes(id)) all.splice(Math.min(i, all.length), 0, id) })
        list.save(all)
    }
    readonly property int rows: {
        const n = order.length, want = prefs.values.homeRows
        return n < 2 ? 1 : want === "1" ? 1 : want === "2" ? 2 : n > 12 ? 2 : 1
    }
    readonly property int columns: Math.max(1, Math.ceil(order.length / rows))
    // The least room one needs, and the space it gets on top: what was chosen,
    // or as much as fills the card. More than fit side by side can be swiped to.
    // Not in whole pixels, or a wider card could fit one less.
    readonly property real least: Math.max(30 * icons + 6, named ? 4.5 * theme.typography.label * swell : 0) * grown
    readonly property real gap: spacer.pressed ? spacer.value : Number(prefs.values.homeGap ?? -1)
    readonly property int fits: Math.max(1, Math.floor(pager.width / (least + Math.max(0, gap) * grown) + 0.01))
    readonly property bool scrolls: columns > fits
    readonly property real each: scrolls ? pager.width / fits : gap < 0 ? pager.width / columns : least + gap * grown
    readonly property real indent: scrolls ? 0 : (pager.width - columns * each) / 2
    readonly property int pages: Math.ceil(columns / fits)
    function placeX(slot) { return indent + slot % columns * each }
    function placeY(slot) { return Math.floor(slot / columns) * tall }
    onOpenChanged: if (open) { slide.stop(); pager.contentX = 0 }
    readonly property real wanted: sizer.pressed ? sizer.value : Math.max(0.7, Math.min(3, Number(prefs.values.homeIcons) || 1))
    readonly property real icons: wanted
    readonly property real swell: Math.max(1, Math.min(1.35, 0.6 + icons * 0.3))
    readonly property int letters: Math.round(theme.typography.label * grown * swell)
    // A wider card has it all bigger: the same row, not the same with room around it.
    readonly property real grown: Math.max(1, width / 712)
    function px(size) { return Math.round(size * icons * grown) }
    readonly property int tall: Math.round((named ? 14 : 12) * grown) + (named ? letters : 0) + px(30)

    Rectangle {
        id: tray
        width: parent.width
        height: Math.max(1, root.rows) * root.tall + pad * 2 + (dotted ? 12 : 0)
        radius: 22
        color: Qt.alpha(theme.colors.primaryText, 0.05)
        readonly property int pad: 5
        property int at: -1                 // the one under the pointer
        readonly property bool dotted: root.pages > 1 && root.prefs.values.homeDots
        Behavior on height { enabled: root.editing && !sizer.pressed && !spacer.pressed && !Motion.reduced; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        Flickable {
        id: pager
        x: tray.pad; y: tray.pad
        width: Math.max(1, parent.width - tray.pad * 2); height: Math.max(1, root.rows) * root.tall
        contentWidth: Math.max(width, root.scrolls ? root.columns * root.each : width); contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        maximumFlickVelocity: 1             // it slides to a page by itself
        interactive: root.pages > 1 && root.held === ""
        clip: root.pages > 1 && root.held === ""       // the carried one is never cut off
        // The last page ends with the last button, so it can be a short step.
        readonly property real end: Math.max(0, contentWidth - width)
        readonly property int page: contentX > end - 2 ? root.pages - 1 : Math.min(root.pages - 1, Math.round(contentX / width))
        property real goal: 0
        onEndChanged: { slide.stop(); if (contentX > end || contentX < 0) contentX = end > 0 ? Math.max(0, Math.min(end, contentX)) : 0 }
        function go(to) {
            goal = Math.max(0, Math.min(end, Math.max(0, Math.min(root.pages - 1, to)) * width))
            slide.stop()
            if (Motion.reduced) contentX = goal
            else { slide.to = goal; slide.start() }
        }
        NumberAnimation { id: slide; target: pager; property: "contentX"; duration: theme.animation.slow; easing.type: Easing.OutCubic }
        // Let go: a quick flick turns the page, even a short one.
        property int from: 0
        property real fromX: 0
        property real speed: 0
        property real lastX: 0
        property real lastTime: 0
        onDraggingChanged: {
            if (dragging) { slide.stop(); from = page; fromX = lastX = contentX; speed = 0; lastTime = Date.now(); return }
            const moved = contentX - fromX, v = Date.now() - lastTime < 90 ? speed : 0
            cancelFlick()
            const way = Math.abs(v) > 0.3 ? Math.sign(v) : Math.abs(moved) > Math.min(width * 0.3, end * 0.5) ? Math.sign(moved) : 0
            go(Math.sign(way) === -Math.sign(moved) ? from : from + way)
        }
        onContentXChanged: {
            if (!dragging) return
            const now = Date.now(), dt = now - lastTime
            if (dt <= 0) return
            speed = 0.5 * speed + 0.5 * (contentX - lastX) / dt
            lastX = contentX; lastTime = now
        }
        // In what scrolls, so they go along with the page.
        Item {
        Repeater {
            model: list.catalog
            Item {
                id: tile
                required property var modelData
                readonly property var it: modelData
                readonly property int index: root.order.indexOf(it.id)
                readonly property int slot: Math.max(0, index)
                readonly property bool here: tray.at === index && index >= 0 && !root.editing
                readonly property bool lit: !!root.lit[it.id]
                readonly property bool usage: it.id === "usage"
                readonly property bool held: root.held === it.id
                readonly property color ink: lit ? theme.colors.accent : theme.colors.primaryText
                visible: index >= 0
                z: held ? 2 : 1
                x: held ? pager.contentX + mouse.dragX : root.placeX(slot)
                y: held ? mouse.dragY : root.placeY(slot)
                width: root.each; height: root.tall
                Behavior on x { enabled: root.editing && !tile.held && !sizer.pressed && !spacer.pressed && !Motion.reduced; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: root.editing && !tile.held && !sizer.pressed && !spacer.pressed && !Motion.reduced; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                // They pop in one after the other when the card opens.
                property real shown: root.open || Motion.reduced ? 1 : 0
                Behavior on shown {
                    enabled: root.open && !Motion.reduced
                    SequentialAnimation { PauseAnimation { duration: 90 + tile.slot * 16 } NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
                }
                opacity: root.held !== "" && !held && (x < pager.contentX - 2 || x + width > pager.contentX + pager.width + 2) ? 0 : Math.min(1, shown)
                scale: (0.6 + 0.4 * shown) * (held ? 1.16 : mouse.pressed ? theme.animation.pressScale : 1)
                Behavior on scale { enabled: root.editing; NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                SequentialAnimation on rotation {
                    running: root.editing && tile.visible && !tile.held && root.open && !Motion.reduced
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) tile.rotation = 0
                    NumberAnimation { to: 2.2; duration: 110 + tile.slot % 4 * 9; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -2.2; duration: 110 + tile.slot % 4 * 9; easing.type: Easing.InOutSine }
                }
                Rectangle {
                    visible: root.editing
                    anchors.fill: parent; anchors.margins: 2
                    radius: 14
                    color: tile.held ? Qt.rgba(theme.colors.notchHover.r, theme.colors.notchHover.g, theme.colors.notchHover.b, 1) : Qt.alpha(theme.colors.primaryText, 0.07)
                    border.width: tile.held ? 1.5 : 0; border.color: theme.colors.accent
                }

                Item {
                    id: face
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.round((tile.here && !Motion.reduced ? 4 : 6) * root.grown)
                    width: root.px(30); height: width
                    Behavior on y { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutBack } }
                    Glyph { anchors.centerIn: parent; code: tile.it.icon ?? "apps"; size: root.px(tile.usage ? 14 : 21); color: tile.ink }
                    // How busy the processor is, around its icon.
                    Shape {
                        visible: tile.usage
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath { strokeWidth: 3; strokeColor: Qt.alpha(theme.colors.primaryText, 0.16); fillColor: "transparent"; PathAngleArc { centerX: face.width / 2; centerY: centerX; radiusX: face.width / 2 - 2; radiusY: radiusX; sweepAngle: 360 } }
                        ShapePath {
                            strokeWidth: 3; strokeColor: theme.colors.accent; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                            PathAngleArc {
                                centerX: face.width / 2; centerY: centerX; radiusX: face.width / 2 - 2; radiusY: radiusX; startAngle: -90
                                sweepAngle: Math.max(4, 360 * (root.stats ? root.stats.cpu : 0))
                                Behavior on sweepAngle { enabled: !Motion.reduced; NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                    // Running, or switched on.
                    Rectangle { visible: tile.lit; anchors.right: parent.right; width: 6; height: 6; radius: 3; color: theme.colors.accent }
                }
                StyledText {
                    visible: root.named && tile.width > 34
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 3
                    width: Math.min(implicitWidth, tile.width - 2)
                    elide: Text.ElideRight
                    text: tile.usage && tile.here && root.stats ? "CPU " + Math.round(root.stats.cpu * 100) + "%"
                        : tile.it.id === "timer" && root.counting ? (root.keeper.timerRunning ? root.keeper.clock(root.keeper.timerLeft, true) : root.keeper.clock(root.keeper.watchElapsed, false))
                        : tile.it.name ?? ""
                    color: tile.here ? (tile.it.id === "power" ? "white" : theme.colors.primaryText) : theme.colors.secondaryText
                    font.pixelSize: root.letters
                    font.weight: Font.Medium
                    font.features: ({ "tnum": 1 })
                }
                MouseArea {
                    id: mouse
                    property real grabX: 0
                    property real grabY: 0
                    property real dragX: 0
                    property real dragY: 0
                    property point at
                    function place() {
                        const x = slide.running ? pager.goal : pager.contentX
                        const col = Math.max(0, Math.min(root.columns - 1, Math.floor((x + Math.max(0, Math.min(pager.width - 1, at.x)) - root.indent) / root.each)))
                        const row = Math.max(0, Math.min(root.rows - 1, Math.floor(at.y / root.tall)))
                        // Far off the buttons it goes back to where it was.
                        const off = at.y < -40 || at.y > tray.height + 40
                        const to = off ? root.usual.indexOf(tile.it.id) : Math.min(root.trial.length - 1, row * root.columns + col)
                        if (to === tile.index) return
                        const next = root.trial.filter(id => id !== tile.it.id)
                        next.splice(to, 0, tile.it.id)
                        root.trial = next
                    }
                    // Held at a side, the next page comes.
                    Timer {
                        readonly property int way: mouse.at.x < 26 ? -1 : mouse.at.x > pager.width - 26 ? 1 : 0
                        running: tile.held && root.pages > 1 && way !== 0
                        interval: 650; repeat: true
                        onTriggered: {
                            const to = pager.page + way
                            if (to < 0 || to >= root.pages) return
                            pager.go(to)
                            mouse.place()
                        }
                    }
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: root.editing
                    cursorShape: !root.editing ? Qt.PointingHandCursor : tile.held ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onContainsMouseChanged: {
                        if (containsMouse) tray.at = tile.index
                        else if (tray.at === tile.index) tray.at = -1
                    }
                    onClicked: if (!root.editing) root.pageRequested(tile.it.id)
                    onPressed: event => { grabX = event.x; grabY = event.y }
                    onPositionChanged: event => {
                        if (!pressed || !root.editing) return
                        const p = mapToItem(pager, event.x, event.y)
                        if (!tile.held && Math.abs(event.x - grabX) + Math.abs(event.y - grabY) < 6) return
                        dragX = p.x - grabX; dragY = p.y - grabY; at = p
                        if (!tile.held) { root.trial = root.usual; root.held = tile.it.id }
                        place()
                    }
                    onReleased: if (tile.held) { const next = root.trial; root.save(next); root.held = "" }
                    onCanceled: root.held = ""
                }
                Rectangle {
                    visible: root.editing && root.held === ""
                    x: Math.max(1, face.x - 11); y: 1
                    width: 18; height: 18; radius: 9
                    color: minus.containsMouse ? "#ff453a" : Qt.rgba(theme.colors.notchHover.r, theme.colors.notchHover.g, theme.colors.notchHover.b, 1)
                    border.width: 1; border.color: Qt.alpha(theme.colors.primaryText, 0.25)
                    Rectangle { anchors.centerIn: parent; width: 8; height: 2; radius: 1; color: theme.colors.primaryText }
                    MouseArea { id: minus; anchors.fill: parent; anchors.margins: -2; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.save(root.usual.filter(id => id !== tile.it.id)) }
                }
            }
        }
        }
        }
        StyledText { visible: root.empty; anchors.centerIn: parent; text: "No buttons. Bring some back below"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
        // The wheel turns the page, once per notch.
        MouseArea {
            property real sum: 0
            anchors.fill: parent
            enabled: root.pages > 1
            acceptedButtons: Qt.NoButton
            onWheel: wheel => {
                wheel.accepted = true
                const d = Math.abs(wheel.angleDelta.x) > Math.abs(wheel.angleDelta.y) ? wheel.angleDelta.x : wheel.angleDelta.y
                if (d === 0) return
                if (Math.sign(d) !== Math.sign(sum) || !wheelIdle.running) sum = 0
                sum += d
                wheelIdle.restart()
                if (wheelPause.running || Math.abs(sum) < 100) return
                pager.go(pager.page + (sum < 0 ? 1 : -1))
                sum = 0
                wheelPause.restart()
            }
            Timer { id: wheelIdle; interval: 250 }
            Timer { id: wheelPause; interval: 320 }
        }
        Row {
            visible: tray.dotted
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 6
            spacing: 6
            Repeater {
                model: root.pages
                Rectangle {
                    id: spot
                    required property int index
                    readonly property bool on: pager.page === index
                    width: on ? 18 : 6; height: 6; radius: 3
                    color: on ? theme.colors.accent : theme.colors.outlineVariant
                    Behavior on width { NumberAnimation { duration: theme.animation.fast } }
                    MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: pager.go(spot.index) }
                }
            }
        }
    }

    // ---- edit mode: rows, size, and what is hidden ----
    Column {
        id: tools
        visible: root.editing
        y: tray.height + theme.spacing.sm
        width: parent.width
        spacing: theme.spacing.sm
        Item {
            width: parent.width; height: 32
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Repeater {
                    model: [["1", "One row"], ["2", "Two rows"]]
                    Rectangle {
                        id: pick
                        required property var modelData
                        readonly property bool on: String(root.rows) === modelData[0]
                        width: said.width + 24; height: 28; radius: 14
                        color: on ? theme.colors.accent : pickMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                        StyledText { id: said; anchors.centerIn: parent; text: pick.modelData[1]; color: pick.on ? theme.colors.background : theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                        MouseArea { id: pickMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.prefs.values.homeRows = pick.modelData[0] }
                    }
                }
                // The dots under the pages.
                Rectangle {
                    readonly property bool on: root.prefs.values.homeDots
                    visible: root.pages > 1
                    width: dotsSaid.width + 24; height: 28; radius: 14
                    color: on ? theme.colors.accent : dotsMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                    StyledText { id: dotsSaid; anchors.centerIn: parent; text: "Page dots"; color: parent.on ? theme.colors.background : theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                    MouseArea { id: dotsMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.prefs.values.homeDots = !root.prefs.values.homeDots }
                }
            }
            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Size"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
                TraySlider { anchors.verticalCenter: parent.verticalCenter; id: sizer; from: 0.7; to: 3; step: 0.02; now: root.wanted; onChosen: value => root.prefs.values.homeIcons = value }
                Item { width: 6; height: 1 }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Spacing"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
                // A double click spreads them over the card again.
                TraySlider { anchors.verticalCenter: parent.verticalCenter; id: spacer; from: 0; to: 80; step: 1; now: root.gap < 0 ? (root.each - root.least) / root.grown : root.gap; onChosen: value => root.prefs.values.homeGap = value; onReset: root.prefs.values.homeGap = -1 }
            }
        }
        Flow {
            width: parent.width
            spacing: 6
            Repeater {
                model: list.catalog.filter(b => !list.chosen.includes(b.id))
                MusicChip {
                    required property var modelData
                    icon: "add"
                    text: modelData.full ?? modelData.name
                    onClicked: root.save(root.usual.concat(modelData.id))
                }
            }
        }
    }
}
