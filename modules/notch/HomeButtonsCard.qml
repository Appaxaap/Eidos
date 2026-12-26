pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// Settings: the buttons of the hover card. Drag to order them, click one to
// take it off, and the others are below to add.
Rectangle {
    id: root
    required property var prefs
    width: parent.width
    height: list.height + theme.spacing.md * 2
    radius: 20
    color: theme.colors.card
    Theme { id: theme; host: root }
    HomeButtons { id: buttons; prefs: root.prefs }
    // While dragging, the order as it would become.
    property var order: buttons.chosen
    property string held: ""
    Connections { target: buttons; function onChosenChanged() { if (root.held === "") root.order = buttons.chosen } }

    Column {
        id: list
        x: theme.spacing.md; y: theme.spacing.md
        width: parent.width - x * 2
        spacing: 8
        Item {
            width: parent.width; height: 20
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Buttons"; color: theme.colors.accent; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
            TextLink { visible: root.prefs.values.homeButtons !== ""; anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; text: "Reset"; onClicked: buttons.reset() }
        }
        Item {
            id: grid
            readonly property int across: Math.max(1, Math.floor(width / 62))
            readonly property real cell: width / across
            readonly property int tall: 58
            width: parent.width
            height: Math.max(1, Math.ceil(root.order.length / across)) * tall
            StyledText { visible: root.order.length === 0; anchors.centerIn: parent; text: "No buttons. Add some below"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            Repeater {
                model: buttons.catalog
                Item {
                    id: tile
                    required property var modelData
                    readonly property int place: root.order.indexOf(modelData.id)
                    readonly property bool held: root.held === modelData.id
                    visible: place >= 0
                    z: held ? 1 : 0
                    width: grid.cell; height: grid.tall
                    x: held ? spot.dragX : Math.max(0, place) % grid.across * grid.cell
                    y: held ? spot.dragY : Math.floor(Math.max(0, place) / grid.across) * grid.tall
                    Behavior on x { enabled: !tile.held && tile.visible && !Motion.reduced; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on y { enabled: !tile.held && tile.visible && !Motion.reduced; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 2
                        radius: 14
                        color: tile.held || spot.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                        scale: tile.held ? 1.06 : 1
                        Behavior on scale { NumberAnimation { duration: theme.animation.fast } }
                        Glyph { anchors.horizontalCenter: parent.horizontalCenter; y: 8; code: tile.modelData.icon; size: 18 }
                        StyledText { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; width: Math.min(implicitWidth, parent.width - 4); elide: Text.ElideRight; text: tile.modelData.name; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                        Glyph { visible: spot.containsMouse && !tile.held; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 2; code: "close"; size: 10; color: theme.colors.secondaryText }
                    }
                    MouseArea {
                        id: spot
                        property real grabX: 0
                        property real grabY: 0
                        property real dragX: 0
                        property real dragY: 0
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: tile.held ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                        onPressed: event => { grabX = event.x; grabY = event.y }
                        onPositionChanged: event => {
                            if (!pressed) return
                            const p = mapToItem(grid, event.x, event.y)
                            if (!tile.held) {
                                if (Math.abs(event.x - grabX) + Math.abs(event.y - grabY) < 8) return
                                dragX = p.x - grabX; dragY = p.y - grabY
                                root.held = tile.modelData.id
                            }
                            dragX = Math.max(0, Math.min(grid.width - tile.width, p.x - grabX))
                            dragY = Math.max(0, Math.min(grid.height - tile.height, p.y - grabY))
                            const col = Math.max(0, Math.min(grid.across - 1, Math.floor((dragX + tile.width / 2) / grid.cell)))
                            const row = Math.max(0, Math.floor((dragY + tile.height / 2) / grid.tall))
                            const to = Math.min(root.order.length - 1, row * grid.across + col)
                            if (to === tile.place) return
                            const next = root.order.filter(id => id !== tile.modelData.id)
                            next.splice(to, 0, tile.modelData.id)
                            root.order = next
                        }
                        onReleased: {
                            if (tile.held) { root.held = ""; buttons.save(root.order) }
                            else buttons.save(root.order.filter(id => id !== tile.modelData.id))
                        }
                        onCanceled: { root.held = ""; root.order = buttons.chosen }
                    }
                }
            }
        }
        StyledText { width: parent.width; wrapMode: Text.Wrap; text: "Drag to move one, click to take it off." + (root.order.length > 12 ? " What does not fit side by side goes on another page: swipe or turn the wheel. More than 12 make two rows, unless you choose otherwise below." : ""); color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
        SizeSlider { width: parent.width; prefs: root.prefs; key: "homeIcons"; label: "Size of the icons"; from: 0.7; to: 3 }
        SizeSlider { width: parent.width; prefs: root.prefs; key: "homeGap"; label: "Space between them (double click spreads them out evenly)"; from: 0; to: 80; step: 1; neutral: -1; unit: "px"; under: "Spread out" }
        TextLink { visible: root.prefs.values.homeSize !== "" && root.prefs.values.homeSize !== "744x126"; text: "Give the card its usual size again"; onClicked: root.prefs.values.homeSize = "" }
        Flow {
            width: parent.width
            spacing: 6
            Repeater {
                model: buttons.catalog.filter(b => !root.order.includes(b.id))
                MusicChip {
                    required property var modelData
                    icon: "add"
                    text: modelData.full ?? modelData.name
                    onClicked: buttons.save(root.order.concat(modelData.id))
                }
            }
        }
    }
}
