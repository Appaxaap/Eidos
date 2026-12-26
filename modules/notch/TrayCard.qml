pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// Apps running in the background. Click opens one, right click shows its menu.
Rectangle {
    id: root
    // The app whose menu is showing, and the menus walked into, deepest last.
    property var selected: null
    property var path: []
    readonly property bool menuOpen: selected !== null && path.length > 0
    readonly property var items: SystemTray.items.values.filter(i => i.status !== Status.Passive)
    property var opener: null   // the deepest level, the one on screen
    signal used()
    signal doubleClicked()      // on the empty part, not on an icon or a menu
    Theme { id: theme; host: root }
    visible: items.length > 0
    implicitHeight: column.implicitHeight + theme.spacing.xs * 2
    radius: theme.radius.lg
    color: theme.colors.notchRaised

    function close() { selected = null; path = [] }
    function openMenu(item) {
        if (selected === item) { close(); return }
        if (!item.hasMenu) return
        selected = item
        path = [item.menu]
    }
    // The app can quit while its menu is open.
    onItemsChanged: if (selected && !items.includes(selected)) close()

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
        x: theme.spacing.xs
        y: theme.spacing.xs
        width: parent.width - theme.spacing.xs * 2
        spacing: theme.spacing.xs

        Item {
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
                            onClicked: event => {
                                const item = button.modelData
                                if (event.button === Qt.RightButton || (event.button === Qt.LeftButton && item.onlyMenu)) root.openMenu(item)
                                else {
                                    if (event.button === Qt.MiddleButton) item.secondaryActivate()
                                    else item.activate()
                                    root.used()
                                }
                            }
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
                    visible: root.path.length > 1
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
