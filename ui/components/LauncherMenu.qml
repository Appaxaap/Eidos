pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import ".."

// Right-click menu for the launcher grid. Rows come from LauncherView as
// [{ id, label, code, separator, header, checked, value, stepper }]; the look
// follows TrayCard's menu.
Rectangle {
    id: root
    property var items: []
    property int rowHeight: 30
    // Tallest the list may grow before it scrolls; 0 means no limit.
    property int maxHeight: 0
    readonly property int pad: theme.spacing.xs
    readonly property int listHeight: root.maxHeight > 0
        ? Math.min(content.implicitHeight, root.maxHeight)
        : content.implicitHeight
    signal picked(string id)
    signal stepped(string id, int delta)

    Theme { id: theme; host: root }
    implicitWidth: 232
    implicitHeight: listHeight + pad * 2
    radius: theme.radius.lg
    // Same fill as the notch/panel it sits on, so it reads as part of the shell.
    color: theme.colors.notch
    border.width: 1
    border.color: theme.colors.outlineVariant
    // The parent owns the state; the card fades in and out with it.
    property bool shown: false
    opacity: shown ? 1 : 0
    visible: opacity > 0
    transformOrigin: Item.TopLeft
    scale: shown ? 1 : 0.94

    Behavior on opacity { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }

    Flickable {
        id: flick
        x: root.pad
        y: root.pad
        width: root.width - root.pad * 2
        height: root.listHeight
        contentWidth: width
        contentHeight: content.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        clip: true

        Column {
            id: content
            width: flick.width
            spacing: 0

            Repeater {
                model: root.items
                delegate: Item {
                    id: row
                    required property var modelData
                    readonly property bool separator: !!modelData.separator
                    readonly property bool header: !!modelData.header
                    readonly property bool stepper: !!modelData.stepper
                    readonly property bool checked: !!modelData.checked
                    readonly property string valueText: modelData.value === undefined || modelData.value === null
                        ? "" : String(modelData.value)
                    readonly property bool usable: modelData.enabled !== false
                    width: content.width
                    height: separator ? 9 : header ? 24 : root.rowHeight
                    opacity: usable ? 1 : 0.45
                    enabled: usable && !separator

                    Rectangle {
                        visible: row.separator
                        anchors.centerIn: parent
                        width: parent.width - theme.spacing.sm * 2
                        height: 1
                        color: theme.colors.notchRaised
                    }

                    StyledText {
                        visible: row.header
                        x: theme.spacing.sm
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.label || ""
                        color: theme.colors.secondaryText
                        font.pixelSize: theme.typography.label
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.4
                    }

                    Rectangle {
                        visible: !row.separator && !row.header
                        width: parent.width
                        height: root.rowHeight
                        radius: theme.radius.sm
                        color: hover.containsMouse ? theme.colors.notchRaised : "transparent"
                        Behavior on color { ColorAnimation { duration: theme.animation.hover } }

                        Glyph {
                            x: theme.spacing.sm
                            anchors.verticalCenter: parent.verticalCenter
                            visible: (row.modelData.code || "").length > 0
                            code: row.modelData.code || ""
                            size: 13
                            color: theme.colors.primaryText
                        }
                        StyledText {
                            x: 32
                            width: parent.width - 32 - (trailing.visible ? trailing.width + theme.spacing.sm : theme.spacing.md)
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.label || ""
                            elide: Text.ElideRight
                            color: theme.colors.primaryText
                            font.pixelSize: theme.typography.caption
                        }
                        MouseArea {
                            id: hover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: row.stepper ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onClicked: if (!row.stepper) root.picked(row.modelData.id)
                        }
                        // The value and the steppers sit above the row's own
                        // click area, so they take their own clicks.
                        Row {
                            id: trailing
                            anchors.right: parent.right
                            anchors.rightMargin: theme.spacing.sm
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: theme.spacing.xs
                            visible: row.checked || row.valueText.length > 0 || row.stepper
                            Glyph {
                                visible: row.checked
                                anchors.verticalCenter: parent.verticalCenter
                                code: "check"
                                size: 13
                                color: theme.colors.accent
                            }
                            StyledText {
                                visible: row.valueText.length > 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.valueText
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                            Row {
                                visible: row.stepper
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Repeater {
                                    model: [{ delta: -1, code: "remove" }, { delta: 1, code: "add" }]
                                    delegate: Rectangle {
                                        id: step
                                        required property var modelData
                                        width: 22
                                        height: 22
                                        radius: theme.radius.xs
                                        color: stepHover.containsMouse ? theme.colors.notchHover : "transparent"
                                        Behavior on color { ColorAnimation { duration: theme.animation.hover } }
                                        Glyph {
                                            anchors.centerIn: parent
                                            code: step.modelData.code
                                            size: 13
                                            color: theme.colors.primaryText
                                        }
                                        MouseArea {
                                            id: stepHover
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.stepped(row.modelData.id, step.modelData.delta)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
