pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// Pending notifications, newest first, each on its own card.
Item {
    id: root
    required property var service
    property bool fill: false   // a column of its own: use all the height given
    property color cardColor: theme.colors.notchRaised
    property color hoverColor: theme.colors.notchHover
    signal replyRequested(var notification)
    // One was clicked and opened: the panel it is on closes, so what it
    // opened (an app, a folder) is in view.
    signal opened()
    implicitHeight: service.count === 0 ? 56 : heading.height + view.anchors.topMargin + view.height
    Theme { id: theme; host: root }

    // "Clear all": the cards leave one after another, then they are dismissed.
    // Only the ones on screen at the click; a new arrival is kept.
    property var leaving: []
    readonly property int step: theme.animation.stagger
    function clearAll() {
        if (Motion.reduced) { service.clear(); return }
        leaving = service.list.map(n => n.id)
        finish.start()
    }
    function dismissLeaving() {
        const ids = leaving
        leaving = []
        for (const n of service.list.filter(n => ids.includes(n.id))) service.dismiss(n)
    }
    Timer { id: finish; interval: theme.animation.normal + Math.min(root.leaving.length, 6) * root.step; onTriggered: root.dismissLeaving() }
    Component.onDestruction: if (finish.running) dismissLeaving()

    Rectangle {
        anchors.fill: parent
        visible: root.service.count === 0
        radius: theme.radius.lg
        color: root.fill ? "transparent" : root.cardColor
        Row {
            anchors.centerIn: parent
            spacing: theme.spacing.sm
            Glyph { anchors.verticalCenter: parent.verticalCenter; code: "notifications"; size: 16; color: theme.colors.secondaryText }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: "All caught up"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
        }
    }

    Item {
        id: heading
        visible: root.service.count > 0
        x: theme.spacing.sm
        width: parent.width - x * 2
        height: 24
        StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Notifications · " + root.service.count; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.Bold }
        StyledText {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "Clear all"
            color: clearMouse.containsMouse ? theme.colors.primaryText : theme.colors.secondaryText
            font.pixelSize: theme.typography.caption
            MouseArea { id: clearMouse; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clearAll() }
        }
    }

    ListView {
        id: view
        visible: root.service.count > 0
        anchors.top: heading.bottom
        anchors.topMargin: theme.spacing.sm
        width: parent.width
        // Under the buttons, three fit before it scrolls.
        height: root.fill ? root.height - heading.height - anchors.topMargin : Math.min(contentHeight, 196)
        spacing: theme.spacing.sm
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 650
        maximumFlickVelocity: 12000
        FastWheel { flickable: view }
        model: root.service.list
        // The ones below slide up into the gap a dismissed one leaves.
        removeDisplaced: Transition { NumberAnimation { property: "y"; duration: theme.animation.normal; easing.type: Easing.OutCubic } }
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            Rise { target: row; order: row.index }
            SequentialAnimation {
                running: root.leaving.includes(row.modelData.id)
                PauseAnimation { duration: Math.min(row.index, 6) * root.step }
                ParallelAnimation {
                    NumberAnimation { target: row; property: "x"; to: row.width; duration: theme.animation.normal; easing.type: Easing.InCubic }
                    NumberAnimation { target: row; property: "opacity"; to: 0; duration: theme.animation.normal; easing.type: Easing.InCubic }
                }
            }
            width: view.width
            height: 60
            // Swipe it away: drag sideways and let go. Thrown hard enough, or
            // past a third of the way, it flies off that side at the speed it
            // was thrown and is dismissed; otherwise it springs back.
            property real lastVx: 0
            property bool gone: false
            function release(vx) {
                const w = width
                const far = Math.abs(card.x) > w * 0.35
                const flung = Math.abs(vx) > 650 && Math.abs(card.x) > 12 && Math.sign(vx) === Math.sign(card.x)
                if (!far && !flung) { springBack.start(); return }
                const dir = Math.sign(card.x) || Math.sign(vx) || 1
                const speed = Math.max(1.4, Math.abs(vx) / 1000)            // pixels a millisecond
                throwAway.to = dir * (w + 60)
                throwAway.duration = Math.max(110, Math.min(300, (w + 60 - Math.abs(card.x)) / speed))
                gone = true
                throwAway.start()
            }
            NumberAnimation {
                id: throwAway
                target: card; property: "x"
                easing.type: Easing.OutQuad
                onFinished: root.service.dismiss(row.modelData)
            }
            NumberAnimation { id: springBack; target: card; property: "x"; to: 0; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 1.6 }

            Rectangle {
                id: card
                width: parent.width
                height: parent.height
                radius: theme.radius.md
                color: hover.hovered || swipe.active ? root.hoverColor : root.cardColor
                // A little tilt and fade the further it goes, like a card in the hand.
                rotation: x / width * 7
                opacity: 1 - Math.min(0.75, Math.abs(x) / width)
                HoverHandler { id: hover }
                MouseArea { anchors.fill: parent; enabled: !row.gone; cursorShape: Qt.PointingHandCursor; onClicked: { if (row.modelData.hasInlineReply) root.replyRequested(row.modelData); else { root.service.open(row.modelData); root.opened() } } }
                DragHandler {
                    id: swipe
                    target: null
                    enabled: !row.gone
                    yAxis.enabled: false   // up and down still scrolls the list
                    dragThreshold: 8
                    cursorShape: Qt.ClosedHandCursor
                    onActiveChanged: {
                        if (active) { throwAway.stop(); springBack.stop(); row.lastVx = 0 }
                        else row.release(row.lastVx)
                    }
                    onActiveTranslationChanged: if (active) card.x = activeTranslation.x
                    onCentroidChanged: if (active) row.lastVx = centroid.velocity.x
                }

                NotificationIcon {
                    id: icon
                    x: theme.spacing.md
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: 36; implicitHeight: 36
                    color: root.hoverColor
                    notification: row.modelData
                }
                Column {
                    anchors.left: icon.right; anchors.leftMargin: theme.spacing.md
                    anchors.right: side.left; anchors.rightMargin: theme.spacing.sm
                    anchors.verticalCenter: parent.verticalCenter
                    StyledText { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.service.plain(row.modelData.summary || root.service.appName(row.modelData)); color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
                    StyledText { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: root.service.plain(row.modelData.body) || root.service.appName(row.modelData); color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                }
                Item {
                    id: side
                    anchors.right: parent.right; anchors.rightMargin: theme.spacing.md
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34; height: 24
                    StyledText { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; visible: !hover.hovered; text: root.service.time(row.modelData); color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                    IconButton { anchors.right: parent.right; visible: hover.hovered; implicitWidth: 24; implicitHeight: 24; iconSize: 13; code: "close"; onClicked: root.service.dismiss(row.modelData) }
                }
            }
        }
    }
}
