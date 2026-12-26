pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// Apps running in the background. Click opens one, right click shows its menu.
// As a strip of icons, or listed by name under a header with the way back.
Rectangle {
    id: root
    // The app whose menu is showing, and the menus walked into, deepest last.
    property var selected: null
    property var path: []
    readonly property bool menuOpen: selected !== null && path.length > 0
    readonly property var items: SystemTray.items.values.filter(i => i.status !== Status.Passive)
    property var opener: null   // the deepest level, the one on screen
    property bool listed: false
    property bool named: true
    property var pointed: null  // listed without names: the one under the pointer, named at the top
    property int least: 0       // as tall as what it stands in for
    signal back()
    signal used()
    signal doubleClicked()      // on the empty part, not on an icon or a menu
    Theme { id: theme; host: root }
    visible: items.length > 0
    readonly property int inset: listed ? theme.spacing.md : theme.spacing.xs
    implicitHeight: Math.max(least, column.implicitHeight + inset * 2)
    radius: theme.radius.lg
    color: theme.colors.notchRaised

    function close() { selected = null; path = [] }
    function openMenu(item) {
        if (selected === item) { close(); return }
        if (!item.hasMenu) return
        selected = item
        path = [item.menu]
    }
    // Some only give a name for the computer: "steam_tray" is Steam.
    function nameOf(item) {
        if (!item) return ""
        const plain = String(item.title || item.tooltipTitle || item.id || "An app").split("\n")[0].trim()
        const said = plain === item.id ? plain.replace(/[-_](tray|indicator|status|icon).*$/i, "").replace(/[-_]+/g, " ") : plain
        return said.replace(/^./, c => c.toUpperCase())
    }
    function press(item, button) {
        if (button === Qt.RightButton || (button === Qt.LeftButton && item.onlyMenu)) { openMenu(item); return }
        if (button === Qt.MiddleButton) item.secondaryActivate()
        else item.activate()
        used()
    }
    // The app can quit while its menu is open.
    onItemsChanged: { if (selected && !items.includes(selected)) close(); if (pointed && !items.includes(pointed)) pointed = null }

    // One per level walked into: a submenu empties if its parent is let go.
    Instantiator {
        id: levels
        model: root.path.length
        delegate: QsMenuOpener {
            required property int index
            menu: root.path[index] ?? null
        }
        onObjectAdded: root.opener = levels.objectAt(levels.count - 1)
        onObjectRemoved: root.opener = levels.count ? levels.objectAt(levels.count - 1) : null
    }

    MouseArea { anchors.fill: parent; enabled: !root.menuOpen; onDoubleClicked: root.doubleClicked() }
    Column {
        id: column
        x: root.inset
        y: root.inset
        width: parent.width - root.inset * 2
        spacing: theme.spacing.xs

        // Listed: the way back, out of a menu first.
        Item {
            visible: root.listed
            width: parent.width; height: 32
            Rectangle {
                id: backButton
                width: 32; height: 32; radius: 16
                color: Qt.alpha(theme.colors.primaryText, backMouse.containsMouse ? 0.13 : 0.06)
                Glyph { anchors.centerIn: parent; code: "arrow_back"; size: 15; color: theme.colors.primaryText }
                MouseArea {
                    id: backMouse
                    anchors.fill: parent; anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { if (!root.menuOpen) root.back(); else if (root.path.length > 1) root.path = root.path.slice(0, -1); else root.close() }
                }
            }
            IconImage { id: whose; visible: root.menuOpen; anchors.left: backButton.right; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter; implicitSize: 18; source: root.selected ? root.selected.icon : "" }
            StyledText {
                anchors.left: root.menuOpen ? whose.right : backButton.right; anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: root.menuOpen ? root.nameOf(root.selected) : !root.named && root.pointed ? root.nameOf(root.pointed) : "Active apps"
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body
                font.weight: Font.DemiBold
            }
        }
        Flickable {
            id: listArea
            visible: root.listed && !root.menuOpen
            width: parent.width
            height: Math.max(44, root.least - root.inset * 2 - 32 - column.spacing)
            contentHeight: names.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            FastWheel { flickable: listArea; step: 48 }
            readonly property bool more: contentHeight > height + 1
            // More than fit: a thin bar says so.
            Rectangle {
                parent: listArea.parent.parent
                visible: listArea.visible && listArea.more
                x: root.width - 9; width: 3; radius: 1.5
                height: Math.max(18, listArea.height * listArea.visibleArea.heightRatio)
                y: root.inset + 32 + column.spacing + (listArea.height - height) * (listArea.contentY / Math.max(1, listArea.contentHeight - listArea.height))
                color: Qt.alpha(theme.colors.primaryText, 0.35)
            }
            Item {
                id: names
                width: parent.width
                // With names two side by side; only icons as many as fit, close
                // together, every row in the middle, the last one too.
                readonly property int count: root.items.length
                readonly property int across: root.named ? 2 : Math.max(1, Math.min(count, Math.floor(width / 50)))
                readonly property int rows: Math.ceil(count / across)
                readonly property real cell: root.named ? (width + 6) / 2 : 50
                readonly property int line: root.named ? 48 : 50
                implicitHeight: rows * line - (root.named ? 6 : 0)
                height: implicitHeight
                y: root.named ? 0 : Math.max(0, Math.round((listArea.height - height) / 2))
                function placeX(i) {
                    const row = Math.floor(i / across), here = row < rows - 1 ? across : count - row * across
                    return Math.round((root.named ? 0 : (width - here * cell) / 2) + i % across * cell)
                }
                Repeater {
                    model: root.listed ? root.items : []
                    Rectangle {
                        id: app
                        required property var modelData
                        required property int index
                        x: names.placeX(index); y: Math.floor(index / names.across) * names.line
                        width: root.named ? names.cell - 6 : names.cell; height: root.named ? 42 : 50; radius: 16
                        color: !root.named ? "transparent" : Qt.alpha(theme.colors.primaryText, appMouse.containsMouse || dotsMouse.containsMouse ? 0.13 : 0.06)
                        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
                        IconImage { id: appIcon; x: root.named ? 10 : (parent.width - width) / 2; anchors.verticalCenter: parent.verticalCenter; implicitSize: root.named ? 28 : 38; scale: root.named ? 1 : appMouse.pressed ? 0.94 : appMouse.containsMouse ? 1.14 : 1; Behavior on scale { enabled: !Motion.reduced; NumberAnimation { duration: 160; easing.type: Easing.OutBack } } source: app.modelData.icon }
                        StyledText {
                            visible: root.named
                            anchors.left: appIcon.right; anchors.leftMargin: 10
                            anchors.right: parent.right; anchors.rightMargin: app.modelData.hasMenu ? 34 : 10
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: root.nameOf(app.modelData)
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.status
                        }
                        MouseArea { id: appMouse; anchors.fill: parent; hoverEnabled: true; onContainsMouseChanged: { if (containsMouse) root.pointed = app.modelData; else if (root.pointed === app.modelData) root.pointed = null } cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton; onClicked: event => root.press(app.modelData, event.button) }
                        // Its menu, for those who do not think of a right click.
                        Item {
                            visible: root.named && app.modelData.hasMenu
                            anchors.right: parent.right
                            width: 32; height: parent.height
                            Glyph { anchors.centerIn: parent; code: "more_horiz"; rotation: 90; size: 15; color: dotsMouse.containsMouse ? theme.colors.primaryText : theme.colors.secondaryText }
                            MouseArea { id: dotsMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.openMenu(app.modelData) }
                        }
                    }
                }
            }
        }

        Item {
            visible: !root.listed
            width: parent.width
            height: Math.max(32, icons.implicitHeight)
            StyledText {
                x: theme.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                visible: root.menuOpen
                text: root.menuOpen ? root.selected.title || root.selected.id : ""
                width: Math.min(implicitWidth, 130)
                elide: Text.ElideRight
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
            Item {
                id: icons
                readonly property int count: root.items.length
                // How many fit in a row; every row is centred, the last one too.
                readonly property int most: Math.max(1, Math.floor((parent.width - (root.menuOpen ? 140 : 16) + 4) / 36))
                readonly property int perRow: Math.min(count, most)
                readonly property int rows: Math.ceil(count / most)
                // Centred, moving right to make room for the name while a menu is open.
                x: root.menuOpen ? parent.width - width : (parent.width - width) / 2
                // Room for the app's name only while its menu is open.
                width: perRow * 36 - 4
                implicitHeight: rows * 36 - 4
                height: implicitHeight
                Repeater {
                    model: root.items
                    Rectangle {
                        id: button
                        required property var modelData
                        required property int index
                        readonly property int row: Math.floor(index / icons.most)
                        readonly property int inRow: row < icons.rows - 1 ? icons.most : icons.count - row * icons.most
                        x: (icons.width - (inRow * 36 - 4)) / 2 + (index % icons.most) * 36
                        y: row * 36
                        width: 32; height: 32; radius: 16
                        color: root.selected === modelData || mouse.containsMouse ? theme.colors.notchHover : "transparent"
                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: 18
                            source: button.modelData.icon
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            onClicked: event => root.press(button.modelData, event.button)
                        }
                    }
                }
            }
        }

        Flickable {
            width: parent.width
            height: Math.min(entries.implicitHeight, 280)
            contentHeight: entries.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            visible: root.menuOpen
            Column {
                id: entries
                width: parent.width
                MenuRow {
                    visible: root.path.length > 1 && !root.listed
                    code: "chevron_left"
                    label: "Back"
                    onClicked: root.path = root.path.slice(0, -1)
                }
                Repeater {
                    model: root.opener ? root.opener.children : null
                    Item {
                        id: entry
                        required property var modelData
                        width: entries.width
                        height: modelData.isSeparator ? 9 : row.height
                        Rectangle {
                            visible: entry.modelData.isSeparator
                            anchors.centerIn: parent
                            width: parent.width - theme.spacing.md
                            height: 1
                            color: theme.colors.notchHover
                        }
                        MenuRow {
                            id: row
                            visible: !entry.modelData.isSeparator
                            enabled: entry.modelData.enabled
                            label: entry.modelData.text
                            code: entry.modelData.checkState === Qt.Checked ? "check" : ""
                            more: entry.modelData.hasChildren
                            onClicked: {
                                if (entry.modelData.hasChildren) { root.path = root.path.concat([entry.modelData]); return }
                                entry.modelData.triggered()
                                root.close()
                                root.used()
                            }
                        }
                    }
                }
            }
        }
    }

    component MenuRow: Rectangle {
        id: menuRow
        property string label
        property string code: ""
        property bool more: false
        signal clicked()
        width: parent ? parent.width : 0
        height: 30
        radius: theme.radius.sm
        color: hover.containsMouse && enabled ? theme.colors.notchHover : "transparent"
        opacity: enabled ? 1 : 0.45
        Glyph {
            x: theme.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            visible: menuRow.code !== ""
            code: menuRow.code
            size: 13
            color: theme.colors.primaryText
        }
        StyledText {
            x: 32
            width: parent.width - 60
            anchors.verticalCenter: parent.verticalCenter
            text: menuRow.label
            elide: Text.ElideRight
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.caption
        }
        Glyph {
            anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            visible: menuRow.more
            code: "chevron_right"
            size: 13
            color: theme.colors.secondaryText
        }
        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: menuRow.clicked()
        }
    }
}
