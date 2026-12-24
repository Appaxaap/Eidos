pragma ComponentBehavior: Bound

import QtQuick
import ".."

// A small picture of the bar's right side. Each icon is lit when it is shown
// and faded with a line through it when it is hidden. Click one to flip it.
Rectangle {
    id: root
    required property var prefs
    Theme { id: theme; host: root }

    readonly property var items: [
        { key: "barWifi", code: "wifi", name: "Wi-Fi" },
        { key: "barBluetooth", code: "bluetooth", name: "Bluetooth" },
        { key: "barSound", code: "volume_up", name: "Sound" },
        { key: "barBattery", code: "", name: "Battery" }
    ]

    implicitHeight: 92
    radius: 16
    color: theme.colors.notchRaised

    // The bar, with a hint of the left side so it reads as the top of the screen.
    Rectangle {
        id: strip
        x: theme.spacing.md; y: theme.spacing.md
        width: parent.width - x * 2
        height: 36
        radius: 18
        color: theme.colors.notch
        border.width: 1
        border.color: theme.colors.border
        Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 46; height: 6; radius: 3; color: theme.colors.outlineVariant }
        Rectangle { x: 68; anchors.verticalCenter: parent.verticalCenter; width: 26; height: 6; radius: 3; color: theme.colors.outlineVariant; opacity: 0.6 }

        Row {
            anchors.right: parent.right
            anchors.rightMargin: theme.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Repeater {
                model: root.items
                Item {
                    id: slot
                    required property var modelData
                    readonly property bool on: root.prefs.values[modelData.key]
                    width: modelData.code === "" ? 44 : 30
                    height: 30
                    opacity: on ? 1 : 0.3
                    Behavior on opacity { enabled: !Motion.reduced; NumberAnimation { duration: theme.animation.fast } }
                    scale: tap.pressed ? theme.animation.pressScale : 1
                    Behavior on scale { NumberAnimation { duration: theme.animation.press } }
                    Rectangle {
                        anchors.fill: parent
                        radius: 15
                        color: slot.on ? theme.colors.accent : theme.colors.notchHover
                        opacity: slot.on ? 0.22 : 0.5
                    }
                    Glyph {
                        visible: slot.modelData.code !== ""
                        anchors.centerIn: parent
                        code: slot.modelData.code
                        size: 14
                        color: theme.colors.primaryText
                    }
                    StyledText {
                        visible: slot.modelData.code === ""
                        anchors.centerIn: parent
                        text: "87%"
                        color: theme.colors.primaryText
                        font.pixelSize: theme.typography.label
                        font.weight: Font.DemiBold
                    }
                    // The line through a hidden icon.
                    Rectangle {
                        visible: !slot.on
                        anchors.centerIn: parent
                        width: parent.width - 6; height: 2; radius: 1
                        rotation: -30
                        color: theme.colors.primaryText
                    }
                    MouseArea {
                        id: tap
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.prefs.values[slot.modelData.key] = !slot.on
                    }
                }
            }
        }
    }

    StyledText {
        x: theme.spacing.md
        anchors.top: strip.bottom
        anchors.topMargin: theme.spacing.xs
        width: parent.width - x * 2
        text: "What shows on the right of your bar. Click an icon to turn it off or on."
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.caption
        elide: Text.ElideRight
    }
}
