pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../ui"
import "../../ui/components"

FocusScope {
    id: root
    readonly property int current: dial.currentIndex
    property string uptime: ""
    required property var updates
    // True while the keyboard is on the update bar instead of the carousel.
    property bool onUpdate: false
    readonly property bool canUpdate: updates.known && !updates.failed && updates.total > 0
    function gigabytes(bytes) { return (bytes / 1073741824).toFixed(1) + " GB" }
    function update() {
        if (!canUpdate) return
        updates.run()
        root.dismissed()
    }
    signal dismissed()
    implicitHeight: 176
    Theme { id: theme; host: root }

    // Log out, restart and shut down go through Plasma's confirmation prompt.
    readonly property var actions: [
        { label: "Sleep", code: "bedtime", command: ["systemctl", "suspend"] },
        { label: "Log out", code: "logout", command: ["qdbus6", "org.kde.LogoutPrompt", "/LogoutPrompt", "promptLogout"] },
        { label: "Lock", code: "lock", command: ["loginctl", "lock-session"] },
        { label: "Restart", code: "restart_alt", command: ["qdbus6", "org.kde.LogoutPrompt", "/LogoutPrompt", "promptReboot"] },
        { label: "Shut down", code: "power_settings_new", command: ["qdbus6", "org.kde.LogoutPrompt", "/LogoutPrompt", "promptShutDown"] }
    ]

    function reset() {
        // Lock starts in the middle, so a stray Enter does nothing destructive.
        dial.currentIndex = 2
        dial.positionViewAtIndex(2, PathView.Center)
        file.reload()
        onUpdate = false
        updates.refresh()
        forceActiveFocus()
        if (!Motion.reduced) { fan.restart(); labelPop.restart() }
    }
    function activate(index) {
        Quickshell.execDetached(actions[index].command)
        root.dismissed()
    }
    Keys.onLeftPressed: { onUpdate = false; dial.decrementCurrentIndex() }
    Keys.onRightPressed: { onUpdate = false; dial.incrementCurrentIndex() }
    Keys.onDownPressed: onUpdate = canUpdate
    Keys.onUpPressed: onUpdate = false
    Keys.onReturnPressed: onUpdate ? update() : activate(current)
    Keys.onEnterPressed: onUpdate ? update() : activate(current)

    // The buttons open out from the middle, and the name pops in under them.
    SequentialAnimation {
        id: fan
        PropertyAction { target: dial; property: "spread"; value: 0 }
        PauseAnimation { duration: 90 }
        NumberAnimation { target: dial; property: "spread"; to: 1; duration: theme.animation.emphasized + 120; easing.type: Easing.OutBack; easing.overshoot: 1.1 }
    }
    onCurrentChanged: if (!Motion.reduced) labelPop.restart()
    ParallelAnimation {
        id: labelPop
        NumberAnimation { target: nameLabel; property: "opacity"; from: 0; to: 1; duration: theme.animation.normal; easing.type: Easing.OutCubic }
        NumberAnimation { target: nameLabel; property: "yShift"; from: 10; to: 0; duration: theme.animation.slow; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
    }

    FileView {
        id: file
        path: "/proc/uptime"
        onLoaded: {
            const minutes = Math.floor(parseFloat(text()) / 60)
            const hours = Math.floor(minutes / 60)
            root.uptime = "Up " + (hours ? hours + " h " : "") + (minutes % 60) + " min"
        }
    }

    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: root.uptime; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
    // The chosen action always sits in the middle, larger than the rest.
    PathView {
        id: dial
        y: 22
        width: parent.width
        height: 66
        model: root.actions
        currentIndex: 2
        pathItemCount: 5
        interactive: false
        preferredHighlightBegin: 0.5
        preferredHighlightEnd: 0.5
        highlightRangeMode: PathView.StrictlyEnforceRange
        highlightMoveDuration: Motion.reduced ? theme.animation.normal : theme.animation.slow
        property real spread: 1
        opacity: Math.min(1, spread * 2)

        // The ends are transparent, so the button that wraps round fades instead of jumping.
        path: Path {
            startX: dial.width * (0.5 - 0.5 * dial.spread); startY: dial.height / 2
            PathAttribute { name: "size"; value: 30 }
            PathAttribute { name: "fade"; value: 0 }
            PathLine { x: dial.width * (0.5 + (0.1 - 0.5) * dial.spread); y: dial.height / 2 }
            PathAttribute { name: "size"; value: 34 }
            PathAttribute { name: "fade"; value: 0.5 }
            PathLine { x: dial.width * (0.5 + (0.3 - 0.5) * dial.spread); y: dial.height / 2 }
            PathAttribute { name: "size"; value: 44 }
            PathAttribute { name: "fade"; value: 0.8 }
            PathLine { x: dial.width * (0.5 + (0.5 - 0.5) * dial.spread); y: dial.height / 2 }
            PathAttribute { name: "size"; value: 64 }
            PathAttribute { name: "fade"; value: 1 }
            PathLine { x: dial.width * (0.5 + (0.7 - 0.5) * dial.spread); y: dial.height / 2 }
            PathAttribute { name: "size"; value: 44 }
            PathAttribute { name: "fade"; value: 0.8 }
            PathLine { x: dial.width * (0.5 + (0.9 - 0.5) * dial.spread); y: dial.height / 2 }
            PathAttribute { name: "size"; value: 34 }
            PathAttribute { name: "fade"; value: 0.5 }
            PathLine { x: dial.width * (0.5 + 0.5 * dial.spread); y: dial.height / 2 }
            PathAttribute { name: "size"; value: 30 }
            PathAttribute { name: "fade"; value: 0 }
        }

        delegate: IconButton {
            id: btn
            required property var modelData
            required property int index
            width: PathView.size ?? 44
            height: width
            opacity: PathView.fade ?? 1
            iconSize: Math.round(width * 0.43)
            code: modelData.code
            active: PathView.isCurrentItem
            property real bounce: 1
            transform: Scale { origin.x: btn.width / 2; origin.y: btn.height / 2; xScale: btn.bounce; yScale: btn.bounce }
            onActiveChanged: if (active && !Motion.reduced) pop.restart()
            SequentialAnimation { id: pop; NumberAnimation { target: btn; property: "bounce"; to: 1.18; duration: 90; easing.type: Easing.OutCubic } NumberAnimation { target: btn; property: "bounce"; to: 1; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2 } }
            // A side button first moves to the middle; the middle one runs.
            onClicked: PathView.isCurrentItem ? root.activate(index) : dial.currentIndex = index
        }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            property real turned: 0
            onWheel: event => {
                turned += event.angleDelta.y || event.angleDelta.x
                if (Math.abs(turned) < 120) return
                if (turned > 0) dial.decrementCurrentIndex()
                else dial.incrementCurrentIndex()
                turned = 0
            }
        }
    }
    StyledText { id: nameLabel; property real yShift: 0; anchors.horizontalCenter: parent.horizontalCenter; y: 96 + yShift; text: root.actions[root.current].label; color: theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }

    // Pending updates.
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 48
        radius: theme.radius.sm
        color: root.canUpdate && barMouse.containsMouse ? theme.colors.notchRaised : theme.colors.card
        border.width: root.onUpdate ? 1 : 0
        border.color: theme.colors.accent

        MouseArea {
            id: barMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: root.canUpdate ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.update()
        }
        Glyph {
            id: updateIcon
            x: theme.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            code: root.updates.known && !root.updates.failed && root.updates.total === 0 ? "check" : "download"
            size: 20
            color: root.canUpdate && root.updates.tooBig ? "#ff6b6b" : theme.colors.primaryText
        }
        Column {
            anchors.left: updateIcon.right; anchors.leftMargin: theme.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            StyledText {
                text: root.updates.checking || !root.updates.known ? "Checking for updates…"
                    : root.updates.failed ? "Could not check for updates"
                    : root.updates.total === 0 ? "Everything is up to date"
                    : root.updates.total + (root.updates.total === 1 ? " update pending" : " updates pending")
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.status
                font.weight: Font.DemiBold
            }
            StyledText {
                visible: root.canUpdate && !root.updates.checking
                text: root.updates.tooBig
                    ? "Low disk: needs " + root.gigabytes(root.updates.download) + ", " + root.gigabytes(root.updates.free) + " free"
                    : [[root.updates.repo, "system"], [root.updates.aur, "AUR"], [root.updates.flatpak, "Flatpak"]]
                        .filter(part => part[0] > 0).map(part => part.join(" ")).join("  ·  ")
                color: root.updates.tooBig ? "#ff6b6b" : theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
        }
        StyledText {
            visible: root.canUpdate && !root.updates.checking
            anchors.right: parent.right; anchors.rightMargin: theme.spacing.md
            anchors.verticalCenter: parent.verticalCenter
            text: "Update"
            color: theme.colors.accent
            font.pixelSize: theme.typography.status
            font.weight: Font.Bold
        }
    }
}
