// Eidos overview: push the pointer into the top left corner. A black panel
// drops from the top with your desktops, the windows on this one and a search.
// It runs inside KWin, the only place that can show live window previews.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami

Item {
    id: root
    property bool open: false
    property bool switching: false   // while we make KWin move around ourselves

    function toggle() { open = !open }

    KWin.ScreenEdgeHandler {
        edge: KWin.ScreenEdgeHandler.TopLeftEdge
        onActivated: root.toggle()
    }

    // No key by default. It can be given one in KDE's shortcut settings.
    KWin.ShortcutHandler {
        name: "Eidos Overview"
        text: "Open the Eidos overview"
        sequence: ""
        onActivated: root.toggle()
    }

    // Nothing exists while it is closed.
    Instantiator {
        active: root.open
        delegate: PlasmaCore.Dialog {
            id: dialog
            readonly property rect screen: KWin.Workspace.activeScreen.geometry
            type: PlasmaCore.Dialog.OnScreenDisplay
            location: PlasmaCore.Types.Floating
            backgroundHints: PlasmaCore.Types.NoBackground
            flags: Qt.Popup | Qt.FramelessWindowHint   // a popup is given the keyboard
            outputOnly: false
            x: screen.x
            y: screen.y
            visible: true
            // KWin may put a popup away by itself.
            onVisibleChanged: if (!visible && !root.switching) root.open = false
            // Left empty on purpose: otherwise a graphics reset can crash KWin.
            onSceneGraphError: () => {}

            mainItem: Item {
                id: view
                width: dialog.screen.width
                height: dialog.screen.height

                readonly property color accent: Kirigami.Theme.highlightColor

                readonly property color bg: "#000000" /*BG*/

                readonly property bool light: bg.r * 0.299 + bg.g * 0.587 + bg.b * 0.114 > 0.5

                function lift(shade: color): color {

                    const way = light ? -1 : 1

                    return Qt.rgba(bg.r + way * shade.r, bg.g + way * shade.g, bg.b + way * shade.b, bg.a)

                }
                property var all: []       // every window worth showing, newest first
                property string query: ""
                property int chosen: -1    // the card under the pointer or the arrow keys
                property var aimed: null   // the desktop a dragged window is over

                readonly property var shown: {
                    const words = query.trim().toLowerCase()
                    if (words) return all.filter(w => (w.caption + " " + w.resourceClass).toLowerCase().includes(words))
                    const desktop = KWin.Workspace.currentDesktop
                    return all.filter(w => view.isOn(w, desktop))
                }

                function isOn(w, desktop) { return w.desktops.length === 0 || w.desktops.indexOf(desktop) >= 0 }
                function collect() {
                    all = Array.from(KWin.Workspace.stackingOrder).filter(w =>
                        w && !w.deleted && (w.normalWindow || w.dialog) && !w.skipSwitcher
                        && (w.activities.length === 0 || w.activities.indexOf(KWin.Workspace.currentActivity) >= 0)).reverse()
                    chosen = Math.min(chosen, all.length - 1)
                }
                function activate(w) {
                    if (!w) return
                    w.minimized = false
                    root.switching = true   // closing is done here, below
                    KWin.Workspace.activeWindow = w
                    root.switching = false
                    root.open = false
                }

                // KWin puts popups away on a desktop change, so bring it back.
                function switchTo(desktop) {
                    query = ""
                    search.text = ""
                    chosen = -1
                    root.switching = true
                    KWin.Workspace.currentDesktop = desktop
                    dialog.visible = true
                    root.switching = false
                    search.forceActiveFocus()
                    Qt.callLater(dialog.requestActivate)
                }

                Component.onCompleted: {
                    collect()
                    search.forceActiveFocus()
                    Qt.callLater(dialog.requestActivate)
                }
                Connections {
                    target: KWin.Workspace
                    function onWindowAdded() { view.collect() }
                    function onWindowRemoved() { Qt.callLater(view.collect) }
                }

                // A click beside the panel closes it.
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(view.bg.r, view.bg.g, view.bg.b, 0.6)
                    NumberAnimation on opacity { from: 0; to: 1; duration: 140 }
                    MouseArea { anchors.fill: parent; onClicked: root.open = false }
                }

                Item {
                    id: panel
                    readonly property int flare: 18
                    readonly property int corner: 28
                    readonly property int count: view.shown.length
                    readonly property int columns: Math.max(1, count <= 4 ? count : Math.ceil(Math.sqrt(count * 1.8)))
                    readonly property int rows: Math.max(1, Math.ceil(count / columns))
                    readonly property int gap: 24
                    // The height of the bar it hangs under; the installer sets it.
                    readonly property int hang: 0 /*TOP*/
                    readonly property real roomHeight: view.height * 0.86 - hang - desktops.height - 150
                    readonly property real cardWidth: Math.floor(Math.min(320,
                        (width - 64 - gap * (columns - 1)) / columns,
                        ((roomHeight - gap * (rows - 1)) / rows - 40) * 1.6))
                    readonly property real cardHeight: Math.round(cardWidth * 0.625) + 40
                    readonly property real gridHeight: rows * cardHeight + (rows - 1) * gap

                    anchors.horizontalCenter: parent.horizontalCenter
                    y: hang
                    width: Math.min(view.width - 120, 1320)
                    height: desktops.height + gridHeight + 144
                    Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    transform: Translate {
                        NumberAnimation on y { from: -60; to: 0; duration: 200; easing.type: Easing.OutCubic }
                    }
                    NumberAnimation on opacity { from: 0; to: 1; duration: 120 }

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeWidth: -1
                            fillColor: view.bg
                            startX: -panel.flare; startY: 0
                            PathQuad { x: 0; y: panel.flare; controlX: 0; controlY: 0 }
                            PathLine { x: 0; y: panel.height - panel.corner }
                            PathQuad { x: panel.corner; y: panel.height; controlX: 0; controlY: panel.height }
                            PathLine { x: panel.width - panel.corner; y: panel.height }
                            PathQuad { x: panel.width; y: panel.height - panel.corner; controlX: panel.width; controlY: panel.height }
                            PathLine { x: panel.width; y: panel.flare }
                            PathQuad { x: panel.width + panel.flare; y: 0; controlX: panel.width; controlY: 0 }
                            PathLine { x: -panel.flare; y: 0 }
                        }
                    }
                    MouseArea { anchors.fill: parent }   // clicks on the panel stay here

                    // The virtual desktops. Click to switch, or drop a window on one.
                    Row {
                        id: desktops
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 22
                        spacing: 14
                        Repeater {
                            id: minis
                            model: KWin.Workspace.desktops
                            Rectangle {
                                id: mini
                                required property var modelData
                                required property int index
                                readonly property bool current: KWin.Workspace.currentDesktop === modelData
                                readonly property real ratio: width / view.width
                                width: Math.min(160, (panel.width - 64) / minis.count - desktops.spacing)
                                height: Math.round(width * view.height / view.width)
                                radius: 10
                                color: view.aimed === modelData ? view.lift("#3a3a46") : miniMouse.containsMouse ? view.lift("#24242b") : view.lift("#17171b")
                                clip: true

                                Repeater {
                                    model: view.all.filter(w => !w.minimized && view.isOn(w, mini.modelData)).reverse()
                                    KWin.WindowThumbnail {
                                        required property var modelData
                                        wId: modelData.internalId
                                        x: (modelData.x - dialog.screen.x) * mini.ratio
                                        y: (modelData.y - dialog.screen.y) * mini.ratio
                                        width: modelData.width * mini.ratio
                                        height: modelData.height * mini.ratio
                                    }
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: "transparent"
                                    border.width: mini.current || view.aimed === mini.modelData ? 2 : 0
                                    border.color: view.accent
                                }
                                Text {
                                    x: 8
                                    y: parent.height - height - 4
                                    text: mini.index + 1
                                    color: view.light ? "#17171b" : "#ffffff"
                                    style: Text.Outline
                                    styleColor: view.light ? "#ffffff" : "#000000"
                                    font.family: "Google Sans Flex"
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: miniMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (mini.current) root.open = false
                                        else view.switchTo(mini.modelData)
                                    }
                                }
                            }
                        }
                    }

                    Rectangle { x: 32; y: desktops.height + 40; width: parent.width - 64; height: 1; color: view.lift("#25252b") }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: desktops.height + 58 + panel.gridHeight / 2 - height / 2
                        visible: panel.count === 0
                        text: view.query ? "No window with that name" : "Nothing open on this desktop"
                        color: view.lift("#83838c")
                        font.family: "Google Sans Flex"
                        font.pixelSize: 14
                    }

                    Grid {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: desktops.height + 62
                        z: 2
                        columns: panel.columns
                        columnSpacing: panel.gap
                        rowSpacing: panel.gap
                        Repeater {
                            model: view.shown
                            Item {
                                id: card
                                required property var modelData
                                required property int index
                                readonly property bool hot: view.chosen === index
                                readonly property real boxHeight: panel.cardHeight - 40
                                // The preview keeps the window's own shape.
                                readonly property real fit: Math.min(panel.cardWidth / Math.max(1, modelData.width), boxHeight / Math.max(1, modelData.height))
                                property real dragX: 0
                                property real dragY: 0
                                property bool dragging: false
                                width: panel.cardWidth
                                height: panel.cardHeight
                                z: dragging ? 3 : 0

                                // A short last row sits in the middle, not on the left.
                                readonly property int lastRow: Math.floor((view.shown.length - 1) / panel.columns) * panel.columns
                                transform: Translate {
                                    x: card.lastRow > 0 && card.index >= card.lastRow
                                        ? (panel.columns - view.shown.length + card.lastRow) * (panel.cardWidth + panel.gap) / 2 : 0
                                }

                                Item {
                                    id: preview
                                    width: Math.round(card.modelData.width * card.fit)
                                    height: Math.round(card.modelData.height * card.fit)
                                    x: (card.width - width) / 2 + card.dragX
                                    y: (card.boxHeight - height) / 2 + card.dragY
                                    scale: card.dragging ? 0.4 : 1
                                    opacity: card.dragging ? 0.85 : card.modelData.minimized ? 0.6 : 1
                                    Behavior on scale { NumberAnimation { duration: 120 } }
                                    KWin.WindowThumbnail { anchors.fill: parent; wId: card.modelData.internalId }
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.margins: -5
                                        radius: 12
                                        color: "transparent"
                                        border.width: card.hot && !card.dragging ? 3 : 0
                                        border.color: view.accent
                                    }
                                }

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: card.boxHeight + 14
                                    width: Math.min(name.implicitWidth + 24, card.width)
                                    height: 26
                                    radius: 13
                                    color: card.hot ? view.accent : "transparent"
                                    Text {
                                        id: name
                                        anchors.centerIn: parent
                                        width: Math.min(implicitWidth, card.width - 24)
                                        text: card.modelData.caption
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        color: card.hot ? Kirigami.Theme.highlightedTextColor : view.light ? "#17171b" : "#ececef"
                                        font.family: "Google Sans Flex"
                                        font.pixelSize: 12
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: card.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                    preventStealing: true
                                    property point from
                                    onEntered: view.chosen = card.index
                                    onPressed: event => from = Qt.point(event.x, event.y)
                                    onPositionChanged: event => {
                                        if (!pressed) { view.chosen = card.index; return }
                                        if (!card.dragging && Math.hypot(event.x - from.x, event.y - from.y) < 10) return
                                        card.dragging = true
                                        card.dragX = event.x - from.x
                                        card.dragY = event.y - from.y
                                        let over = null
                                        for (let i = 0; i < minis.count; i++) {
                                            const mini = minis.itemAt(i)
                                            const at = mapToItem(mini, event.x, event.y)
                                            if (mini.contains(at)) over = mini.modelData
                                        }
                                        view.aimed = over
                                    }
                                    onReleased: {
                                        if (!card.dragging) { view.activate(card.modelData); return }
                                        const to = view.aimed
                                        const w = card.modelData
                                        card.dragging = false
                                        card.dragX = 0
                                        card.dragY = 0
                                        view.aimed = null
                                        if (to) {
                                            // Queued first: moving it takes this card away.
                                            Qt.callLater(view.collect)
                                            w.desktops = [to]
                                        }
                                    }
                                }

                                // Above the card's mouse area, so it gets its own clicks.
                                Rectangle {
                                    visible: card.hot && !card.dragging && card.modelData.closeable
                                    x: preview.x + preview.width - 18
                                    y: preview.y - 14
                                    width: 30
                                    height: 30
                                    radius: 15
                                    color: closeMouse.containsMouse ? "#d9455f" : view.bg
                                    border.width: 1
                                    border.color: view.light ? "#40000000" : "#40ffffff"
                                    Repeater {
                                        model: [45, -45]
                                        Rectangle {
                                            required property int modelData
                                            anchors.centerIn: parent
                                            width: 13
                                            height: 1.6
                                            radius: 1
                                            rotation: modelData
                                            color: view.light ? "#17171b" : "#ffffff"
                                        }
                                    }
                                    MouseArea {
                                        id: closeMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: view.chosen = card.index
                                        onClicked: card.modelData.closeWindow()
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: panel.height - 60
                        width: 360
                        height: 40
                        radius: 20
                        color: view.lift("#17171b")
                        Kirigami.Icon {
                            x: 15
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
                            source: "search-symbolic"
                            isMask: true
                            color: view.lift("#83838c")
                        }
                        Text {
                            x: 42
                            anchors.verticalCenter: parent.verticalCenter
                            visible: search.text === ""
                            text: "Type to find a window"
                            color: view.lift("#83838c")
                            font.family: "Google Sans Flex"
                            font.pixelSize: 13
                        }
                        TextInput {
                            id: search
                            x: 42
                            width: parent.width - 58
                            anchors.verticalCenter: parent.verticalCenter
                            clip: true
                            color: view.light ? "#17171b" : "#ececef"
                            selectionColor: view.accent
                            font.family: "Google Sans Flex"
                            font.pixelSize: 13
                            onTextEdited: {
                                view.query = text
                                view.chosen = text ? 0 : -1
                            }
                            Keys.onEscapePressed: root.open = false
                            Keys.onReturnPressed: view.activate(view.shown[Math.max(0, view.chosen)])
                            Keys.onEnterPressed: view.activate(view.shown[Math.max(0, view.chosen)])
                            Keys.onTabPressed: view.chosen = (view.chosen + 1) % Math.max(1, view.shown.length)
                            Keys.onRightPressed: view.chosen = Math.min(view.chosen + 1, view.shown.length - 1)
                            Keys.onLeftPressed: view.chosen = Math.max(view.chosen - 1, 0)
                            Keys.onDownPressed: view.chosen = Math.min(view.chosen + panel.columns, view.shown.length - 1)
                            Keys.onUpPressed: view.chosen = Math.max(view.chosen - panel.columns, 0)
                        }
                    }
                }
            }
        }
    }
}
