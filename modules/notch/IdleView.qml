import QtQuick
import Quickshell.Services.UPower
import "../../ui"
import "../../ui/components"

// Resting notch. Media controls join it only while there is a player.
Item {
    id: root
    property var player: null
    property date now: new Date()
    readonly property var battery: UPower.displayDevice
    implicitWidth: row.implicitWidth + theme.spacing.lg * 2
    Theme { id: theme }

    component MediaButton: IconButton {
        implicitWidth: 26
        implicitHeight: 26
        iconSize: 15
        anchors.verticalCenter: parent.verticalCenter
        color: hovered ? theme.colors.notchHover : "transparent"
    }

    Row {
        id: row
        anchors.centerIn: parent
        height: parent.height
        spacing: theme.spacing.md

        Row {
            visible: root.player !== null
            height: parent.height
            spacing: 2

            // Clicking the title brings the player's window forward.
            Text {
                width: Math.min(implicitWidth, 150)
                anchors.verticalCenter: parent.verticalCenter
                rightPadding: theme.spacing.sm
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: root.player ? root.player.trackTitle || root.player.identity : ""
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (root.player && root.player.canRaise) root.player.raise()
                }
            }
            MediaButton {
                code: 0xF04AE
                opacity: root.player && root.player.canGoPrevious ? 1 : 0.3
                onClicked: if (root.player && root.player.canGoPrevious) root.player.previous()
            }
            MediaButton {
                code: root.player && root.player.isPlaying ? 0xF03E4 : 0xF040A
                onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying()
            }
            MediaButton {
                code: 0xF04AD
                opacity: root.player && root.player.canGoNext ? 1 : 0.3
                onClicked: if (root.player && root.player.canGoNext) root.player.next()
            }
        }
        Rectangle {
            visible: root.player !== null
            width: 1
            height: 14
            anchors.verticalCenter: parent.verticalCenter
            color: theme.colors.outlineVariant
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatTime(root.now, "h:mm AP")
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.status
            font.weight: Font.DemiBold
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: !!(root.battery && root.battery.isLaptopBattery)
            text: visible ? Math.round(root.battery.percentage * 100) + "%" : ""
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.caption
        }
    }
}
