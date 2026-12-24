pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Services.UPower
import "../../ui"
import "../../ui/components"

// How the battery is doing, and the power mode.
Column {
    id: root
    property int listHeight: 280
    // The real battery knows its health; the combined one Plasma shows does not.
    readonly property var battery: UPower.devices.values.find(d => d.isLaptopBattery) ?? UPower.displayDevice
    readonly property bool charging: battery.state === UPowerDeviceState.Charging
    readonly property var modes: [
        { profile: PowerProfile.PowerSaver, code: "eco", title: "Eco", about: "Longest battery life. Things may feel a bit slower." },
        { profile: PowerProfile.Balanced, code: "balanced", title: "Balanced", about: "Good for everyday use." },
        { profile: PowerProfile.Performance, code: "turbo", title: "Turbo", about: "Full speed. Uses more battery and runs warmer." }
    ].filter(m => m.profile !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)
    readonly property var mode: modes.find(m => m.profile === PowerProfiles.profile) ?? null
    property bool backable: true   // off when opened on its own from the bar
    signal back()
    spacing: theme.spacing.md
    Theme { id: theme; host: root }

    function duration(seconds) {
        const minutes = Math.round(seconds / 60)
        return minutes < 60 ? minutes + " min" : Math.floor(minutes / 60) + " h " + (minutes % 60) + " min"
    }
    readonly property string status: charging
        ? (battery.timeToFull > 0 ? duration(battery.timeToFull) + " until full" : "Charging")
        : UPower.onBattery ? (battery.timeToEmpty > 0 ? "About " + duration(battery.timeToEmpty) + " left" : "On battery")
        : battery.state === UPowerDeviceState.FullyCharged ? "Fully charged" : "Plugged in, not charging"

    PageHeader {
        backable: root.backable
        width: parent.width
        title: "Battery"
        switchable: false
        onBack: root.back()
    }

    Rectangle {
        width: parent.width
        height: 88
        radius: theme.radius.lg
        color: theme.colors.notchRaised
        StyledText {
            id: percent
            x: theme.spacing.lg; y: 10
            text: Math.round(root.battery.percentage * 100) + "%"
            color: theme.colors.primaryText
            font.pixelSize: 32
            font.weight: Font.Black
        }
        StyledText {
            anchors.right: parent.right; anchors.rightMargin: theme.spacing.lg
            anchors.baseline: percent.baseline
            text: root.status
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.status
        }
        Rectangle {
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            anchors.margins: theme.spacing.lg
            height: 8
            radius: 4
            color: theme.colors.notchHover
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, root.battery.percentage))
                height: parent.height
                radius: 4
                color: UPower.onBattery && root.battery.percentage <= 0.2 ? "#ff6b6b" : theme.colors.accent
            }
        }
    }

    Row {
        id: choices
        width: parent.width
        spacing: theme.spacing.sm
        Repeater {
            model: root.modes
            Rectangle {
                id: choice
                required property var modelData
                readonly property bool chosen: PowerProfiles.profile === modelData.profile
                width: (choices.width - choices.spacing * (root.modes.length - 1)) / root.modes.length
                height: 70
                radius: theme.radius.lg
                color: chosen ? theme.colors.accent : choiceMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                Behavior on color { ColorAnimation { duration: theme.animation.fast } }
                Column {
                    anchors.centerIn: parent
                    spacing: 4
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; code: choice.modelData.code; size: 20; color: choice.chosen ? theme.colors.background : theme.colors.primaryText }
                    StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: choice.modelData.title; color: choice.chosen ? theme.colors.background : theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                }
                MouseArea { id: choiceMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: PowerProfiles.profile = choice.modelData.profile }
            }
        }
    }
    StyledText {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: root.mode ? root.mode.about : ""
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.caption
    }

    Column {
        width: parent.width
        Repeater {
            model: [
                { label: root.charging ? "Charging speed" : "Power use", value: Math.abs(root.battery.changeRate) >= 0.5 ? Math.abs(root.battery.changeRate).toFixed(1) + " W" : "" },
                { label: "Battery health", value: root.battery.healthSupported ? Math.round(root.battery.healthPercentage) + "% of new" : "" }
            ].filter(line => line.value)
            Item {
                id: line
                required property var modelData
                width: parent.width
                height: 26
                StyledText { x: theme.spacing.sm; anchors.verticalCenter: parent.verticalCenter; text: line.modelData.label; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
                StyledText { anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm; anchors.verticalCenter: parent.verticalCenter; text: line.modelData.value; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
            }
        }
    }
}
