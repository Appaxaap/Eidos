pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// A settings card: a row of colour swatches for one setting, the last one
// opening the colour picker. "" is the automatic colour, "wallpaper" the
// wallpaper's tint, anything else a colour.
Rectangle {
    id: root
    required property var prefs
    required property string key
    required property string title
    required property var choices          // [{ value, label }]
    property string hint: ""
    property string sliderKey: ""          // a transparency slider under the swatches, for this setting
    property string sliderLabel: ""
    property real sliderMax: 1            // how far the slider goes: 1 is fully see-through
    property color defaultColor: theme.colors.accent
    property color wallpaperColor: Accent.darkTint
    readonly property string current: String(prefs.values[key] || "")
    readonly property bool custom: !choices.some(c => c.value === current)
    height: sliderKey !== "" ? 106 + slider.implicitHeight : 100
    radius: 20
    color: theme.colors.card
    Theme { id: theme; host: root }

    Process {
        id: picker
        command: [Quickshell.shellPath("scripts/colour-picker.sh"), "--title", "Choose a " + root.title.toLowerCase(), "--getcolor", "--default", root.custom ? root.current : root.defaultColor.toString()]
        stdout: StdioCollector { onStreamFinished: { const picked = text.trim(); if (/^#[0-9a-f]{6}$/i.test(picked)) root.prefs.values[root.key] = picked } }
    }

    StyledText { x: theme.spacing.lg; y: theme.spacing.md; text: root.title; color: theme.colors.primaryText; font.pixelSize: theme.typography.body }
    StyledText {
        visible: root.hint !== ""
        anchors.right: parent.right; anchors.rightMargin: theme.spacing.lg
        y: theme.spacing.md
        text: root.hint
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.caption
    }
    TransparencySlider {
        id: slider
        visible: root.sliderKey !== ""
        x: theme.spacing.lg; y: 100; width: parent.width - x * 2
        prefs: root.prefs
        key: root.sliderKey || "backgroundTransparency"
        label: root.sliderLabel
        max: root.sliderMax
    }
    Row {
        id: swatches
        x: theme.spacing.lg; y: 40
        width: parent.width - x * 2
        Gradient {
            id: rainbow
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#E5484D" }
            GradientStop { position: 0.33; color: "#F5D90A" }
            GradientStop { position: 0.66; color: "#30A46C" }
            GradientStop { position: 1; color: "#3E63DD" }
        }
        Repeater {
            model: root.choices
            Item {
                id: swatch
                required property var modelData
                readonly property bool isCustom: modelData.value === "custom"
                readonly property bool chosen: isCustom ? root.custom : root.current === modelData.value
                width: swatches.width / root.choices.length
                height: 52
                // The chosen one has a ring around it and a tick, plain to see
                // on light colours as well as dark.
                Rectangle {
                    visible: swatch.chosen
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -4
                    width: 38; height: 38; radius: 19
                    color: "transparent"
                    border.width: 2
                    border.color: theme.colors.primaryText
                }
                Rectangle {
                    id: dot
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 30; height: 30; radius: 15
                    color: swatch.isCustom ? (root.custom ? root.current : "transparent")
                        : swatch.modelData.value === "" ? Qt.rgba(root.defaultColor.r, root.defaultColor.g, root.defaultColor.b, 1)
                        : swatch.modelData.value === "wallpaper" ? root.wallpaperColor : swatch.modelData.value
                    gradient: swatch.isCustom && !swatch.chosen ? rainbow : null
                    border.width: swatch.chosen ? 0 : 2
                    border.color: swatchMouse.containsMouse ? theme.colors.secondaryText : theme.colors.outlineVariant
                    Glyph {
                        visible: swatch.chosen
                        anchors.centerIn: parent
                        code: "check"
                        size: 14
                        readonly property color under: dot.color
                        color: under.r * 0.299 + under.g * 0.587 + under.b * 0.114 > 0.5 ? "#17171B" : "#F5F5F7"
                    }
                }
                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    text: swatch.modelData.label
                    color: swatch.chosen ? theme.colors.primaryText : theme.colors.secondaryText
                    font.pixelSize: theme.typography.caption
                    font.weight: swatch.chosen ? Font.Bold : Font.Normal
                }
                MouseArea {
                    id: swatchMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (swatch.isCustom) picker.running = true
                        else root.prefs.values[root.key] = swatch.modelData.value
                    }
                }
            }
        }
    }
}
