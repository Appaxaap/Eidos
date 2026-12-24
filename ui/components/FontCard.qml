pragma ComponentBehavior: Bound

import QtQuick
import ".."

// Look > Font: the font of the text on the notch, island and bar. Off uses
// Eidos's own (Google Sans Flex). On: a font from the list, its weight,
// italic, underline, strike-through, capitals, size and letter spacing,
// with a preview drawn the way the bar draws it.
Rectangle {
    id: root
    required property var prefs
    readonly property var v: prefs.values
    readonly property bool custom: !!v.topFontCustom
    readonly property string family: String(v.topFontFamily || "")
    property bool listOpen: false
    property string filter: ""
    Theme { id: theme; host: root }

    // Every font installed, once each, A to Z.
    readonly property var families: {
        const seen = {}
        return Qt.fontFamilies().filter(f => {
            const k = f.toLowerCase()
            if (seen[k]) return false
            seen[k] = true
            return true
        }).sort((a, b) => a.localeCompare(b))
    }
    readonly property var shown: filter === "" ? families
        : families.filter(f => f.toLowerCase().includes(filter.toLowerCase()))

    implicitHeight: body.implicitHeight + theme.spacing.md * 2
    radius: 20
    color: theme.colors.card

    component Chip: Rectangle {
        id: chip
        property string label: ""
        property bool chosen: false
        property string fontFamily: ""
        property int fontWeight: Font.Normal
        property bool fontItalic: false
        signal picked()
        width: chipText.implicitWidth + 24
        height: 30
        radius: 15
        color: chosen ? theme.colors.accent : chipMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
        border.width: chosen ? 0 : 1
        border.color: theme.colors.outlineVariant
        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
        Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.label
            color: chip.chosen ? (theme.colors.light ? theme.colors.notch : theme.colors.background) : theme.colors.primaryText
            font.family: chip.fontFamily !== "" ? chip.fontFamily : Fonts.text
            font.pixelSize: theme.typography.caption
            font.weight: chip.fontWeight
            font.italic: chip.fontItalic
        }
        MouseArea { id: chipMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.picked() }
    }

    Column {
        id: body
        x: theme.spacing.lg
        y: theme.spacing.md
        width: parent.width - theme.spacing.lg * 2
        spacing: theme.spacing.md

        // Title, and the switch between Eidos's font and your own.
        Item {
            width: parent.width
            height: 40
            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                StyledText { text: "Font"; color: theme.colors.primaryText; font.pixelSize: theme.typography.body }
                StyledText {
                    text: root.custom ? "Your own, on the notch, island and bar" : "Default: Google Sans Flex. Turn on to choose your own"
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.caption
                }
            }
            Toggle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                checked: root.custom
                onToggled: root.prefs.values.topFontCustom = !root.custom
            }
        }

        // The preview: a strip like the bar, drawn by the same text as the bar.
        Rectangle {
            id: preview
            // Text in here follows the Font card, as on the bar.
            readonly property bool eidosTopFont: true
            width: parent.width
            height: 64
            radius: 14
            color: theme.colors.notch
            clip: true
            Row {
                id: sample
                anchors.centerIn: parent
                spacing: 18
                // A wide font or a big size shrinks to fit the strip.
                scale: Math.min(1, (preview.width - 32) / Math.max(1, implicitWidth))
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Thu 24 Dec"; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "12:31 AM"; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 16; color: theme.colors.outlineVariant }
                StyledText { anchors.verticalCenter: parent.verticalCenter; text: "Episode 693 · The quick brown fox"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            }
        }

        // Everything below only counts with your own font switched on.
        Column {
            width: parent.width
            spacing: theme.spacing.md
            enabled: root.custom
            opacity: root.custom ? 1 : 0.4
            Behavior on opacity { NumberAnimation { duration: theme.animation.fast } }

            // The font: a drop-down list, each name written in its own font.
            Rectangle {
                width: parent.width
                height: 44
                radius: 12
                color: pickMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                border.width: root.listOpen ? 2 : 0
                border.color: theme.colors.accent
                Text {
                    anchors.left: parent.left; anchors.leftMargin: theme.spacing.md
                    anchors.right: arrow.left; anchors.rightMargin: theme.spacing.sm
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: root.family === "" ? "Google Sans Flex (Eidos's own)" : root.family
                    color: theme.colors.primaryText
                    font.family: root.family === "" ? Fonts.text : root.family
                    font.pixelSize: theme.typography.body
                }
                Glyph {
                    id: arrow
                    anchors.right: parent.right; anchors.rightMargin: theme.spacing.md
                    anchors.verticalCenter: parent.verticalCenter
                    code: "expand_more"
                    rotation: root.listOpen ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: theme.animation.fast } }
                    size: 18
                    color: theme.colors.secondaryText
                }
                MouseArea {
                    id: pickMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.listOpen = !root.listOpen
                        if (root.listOpen) { root.filter = ""; search.text = ""; search.forceActiveFocus(); list.positionViewAtIndex(Math.max(0, root.shown.indexOf(root.family)), ListView.Center) }
                    }
                }
            }
            Rectangle {
                visible: root.listOpen
                width: parent.width
                height: 300
                radius: 12
                color: theme.colors.notchRaised
                clip: true
                Rectangle {
                    id: searchBox
                    x: theme.spacing.sm; y: theme.spacing.sm
                    width: parent.width - theme.spacing.sm * 2
                    height: 34
                    radius: 17
                    color: theme.colors.notchHover
                    Glyph { x: 12; anchors.verticalCenter: parent.verticalCenter; code: "search"; size: 16; color: theme.colors.secondaryText }
                    TextInput {
                        id: search
                        anchors.left: parent.left; anchors.leftMargin: 36
                        anchors.right: parent.right; anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        color: theme.colors.primaryText
                        font.family: Fonts.text
                        font.pixelSize: theme.typography.status
                        clip: true
                        onTextChanged: root.filter = text
                        Keys.onEscapePressed: root.listOpen = false
                        Keys.onReturnPressed: if (root.shown.length > 0) { root.prefs.values.topFontFamily = root.shown[0]; root.listOpen = false }
                        StyledText {
                            visible: search.text === ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Search " + root.families.length + " fonts"
                            color: theme.colors.secondaryText
                            font.pixelSize: theme.typography.status
                        }
                    }
                }
                ListView {
                    id: list
                    // The same wheel and flick as the settings pages.
                    flickDeceleration: 650
                    maximumFlickVelocity: 12000
                    FastWheel { flickable: list }
                    anchors.top: searchBox.bottom; anchors.topMargin: theme.spacing.sm
                    anchors.bottom: parent.bottom; anchors.bottomMargin: theme.spacing.sm
                    x: theme.spacing.sm
                    width: parent.width - theme.spacing.sm * 2
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: [""].concat(root.shown)
                    delegate: Rectangle {
                        id: row
                        required property string modelData
                        readonly property bool chosen: modelData === root.family
                        width: list.width
                        height: 38
                        radius: 10
                        color: chosen ? Qt.rgba(theme.colors.accent.r, theme.colors.accent.g, theme.colors.accent.b, 0.22)
                            : rowMouse.containsMouse ? theme.colors.notchHover : "transparent"
                        Text {
                            anchors.left: parent.left; anchors.leftMargin: theme.spacing.md
                            anchors.right: tick.left; anchors.rightMargin: theme.spacing.sm
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: row.modelData === "" ? "Google Sans Flex (Eidos's own)" : row.modelData
                            color: theme.colors.primaryText
                            font.family: row.modelData === "" ? Fonts.text : row.modelData
                            font.pixelSize: 16
                        }
                        Glyph {
                            id: tick
                            anchors.right: parent.right; anchors.rightMargin: theme.spacing.md
                            anchors.verticalCenter: parent.verticalCenter
                            visible: row.chosen
                            code: "check"
                            size: 16
                            color: theme.colors.accent
                        }
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { root.prefs.values.topFontFamily = row.modelData; root.listOpen = false }
                        }
                    }
                }
            }

            // Weight.
            StyledText { text: "Weight"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            Flow {
                width: parent.width
                spacing: theme.spacing.sm
                Repeater {
                    model: [[-1, "As set"], [100, "Thin"], [300, "Light"], [400, "Regular"], [500, "Medium"], [600, "Semibold"], [700, "Bold"], [800, "Extra bold"], [900, "Black"]]
                    Chip {
                        required property var modelData
                        label: modelData[1]
                                                chosen: Number(root.v.topFontWeight ?? -1) === modelData[0]
                        onPicked: root.prefs.values.topFontWeight = modelData[0]
                    }
                }
            }

            // Style and capitals.
            StyledText { text: "Style"; color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
            Flow {
                width: parent.width
                spacing: theme.spacing.sm
                Chip { label: "Italic"; chosen: !!root.v.topFontItalic; onPicked: root.prefs.values.topFontItalic = !root.v.topFontItalic }
                Chip { label: "Underline"; chosen: !!root.v.topFontUnderline; onPicked: root.prefs.values.topFontUnderline = !root.v.topFontUnderline }
                Chip { label: "Strike-through"; chosen: !!root.v.topFontStrike; onPicked: root.prefs.values.topFontStrike = !root.v.topFontStrike }
                Rectangle { width: 1; height: 30; color: theme.colors.outlineVariant }
                Chip { label: "Normal case"; chosen: String(root.v.topFontCaps || "") === ""; onPicked: root.prefs.values.topFontCaps = "" }
                Chip { label: "ALL CAPS"; chosen: root.v.topFontCaps === "upper"; onPicked: root.prefs.values.topFontCaps = "upper" }
                Chip { label: "Small caps"; chosen: root.v.topFontCaps === "small"; onPicked: root.prefs.values.topFontCaps = "small" }
            }

            SizeSlider {
                width: parent.width
                prefs: root.prefs
                key: "topFontSize"
                label: "Text size"
                from: 0.7
                to: 1.5
            }
            SizeSlider {
                width: parent.width
                prefs: root.prefs
                key: "topFontSpacing"
                label: "Letter spacing"
                from: -1
                to: 3
                step: 0.1
                neutral: 0
                unit: "px"
            }
            // Everything back to how it was.
            Chip {
                label: "Reset font settings"
                onPicked: {
                    const p = root.prefs.values
                    p.topFontFamily = ""; p.topFontWeight = -1; p.topFontItalic = false; p.topFontUnderline = false
                    p.topFontStrike = false; p.topFontCaps = ""; p.topFontSize = 1; p.topFontSpacing = 0
                }
            }
        }
    }
}
