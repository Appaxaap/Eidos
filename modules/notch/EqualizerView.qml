pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../../ui"
import "../../ui/components"

// The equalizer: a slider for each of ten bands, what they do together drawn
// above them, and presets below. services/Equalizer.qml does the work.
Column {
    id: root
    required property var equalizer
    required property var prefs
    property bool open: true
    property bool backable: false        // in quick settings: a way back to the tiles
    property real fill: 0                // and the height to fit in
    signal back()
    signal dismissed()
    property bool naming: false
    readonly property bool typing: naming   // holds the keyboard for the name
    readonly property bool eidosPixel: prefs.values.quickStyle === "pixel"
    readonly property bool live: equalizer.on
    onOpenChanged: if (!open) naming = false
    Theme { id: theme; host: root }
    spacing: theme.spacing.md

    // Room between the header and the presets; the sliders take what there is.
    readonly property real railHeight: fill > 0 ? Math.max(70, Math.min(150, fill - 32 - 176 - chips.height - footer.height - theme.spacing.md * 3 - (problem.visible ? problem.height + theme.spacing.md : 0))) : 140
    function sign(g) { return (g > 0 ? "+" : "") + g.toFixed(1) }
    function choose(name) {
        const moved = root.equalizer.preset !== name
        root.equalizer.choose(name)
        if (!root.equalizer.on) root.prefs.values.equalizer = true
        if (moved && root.prefs.values.equalizerSparks) lightning.play()
    }

    component Caption: StyledText { color: theme.colors.secondaryText; font.pixelSize: theme.typography.caption }
    component Chip: Rectangle {
        id: chip
        property string text: ""
        property string icon: ""
        property bool chosen: false
        property bool removable: false
        signal clicked()
        signal removed()
        width: inside.width + 24; height: 32; radius: 16
        color: chosen ? theme.colors.accent : chipMouse.containsMouse || cross.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
        scale: chipMouse.pressed ? theme.animation.pressScale : 1
        MouseArea { id: chipMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.clicked() }
        Row {
            id: inside
            anchors.centerIn: parent
            spacing: 6
            readonly property color ink: chip.chosen ? theme.colors.background : theme.colors.primaryText
            Glyph { visible: chip.icon !== ""; anchors.verticalCenter: parent.verticalCenter; code: chip.icon; size: 14; color: inside.ink }
            StyledText { anchors.verticalCenter: parent.verticalCenter; text: chip.text; color: inside.ink; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
            Glyph {
                visible: chip.removable
                anchors.verticalCenter: parent.verticalCenter
                code: "close"; size: 12; color: inside.ink; opacity: cross.containsMouse ? 1 : 0.6
                MouseArea { id: cross; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: chip.removed() }
            }
        }
    }

    PageHeader {
        width: parent.width
        title: "Equalizer"
        backable: root.backable
        checked: root.equalizer.on
        onBack: root.back()
        onToggled: root.prefs.values.equalizer = !root.prefs.values.equalizer
    }

    StyledText {
        id: problem
        visible: root.equalizer.problem !== ""
        width: parent.width
        leftPadding: theme.spacing.sm
        wrapMode: Text.Wrap
        text: root.equalizer.problem
        color: "#ff6b6b"
        font.pixelSize: theme.typography.caption
    }

    Rectangle {
        width: parent.width
        height: 164 + root.railHeight + 12
        radius: 20
        color: theme.colors.card

        // What all ten do together, from 20 Hz to 20 kHz.
        Item {
            id: curve
            x: 16; y: 12; width: parent.width - 32; height: 60
            opacity: root.live ? 1 : 0.4
            Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
            // Follows the knobs while they glide.
            readonly property var line: {
                const list = []
                for (let i = 0; i < knobs.count; i++) list.push(knobs.itemAt(i)?.shown ?? 0)
                const out = []
                for (let i = 0; i <= 80; i++) {
                    const db = root.equalizer.response(list, 20 * Math.pow(1000, i / 80))
                    out.push(Qt.point(curve.width * i / 80, curve.height / 2 * (1 - Math.max(-1, Math.min(1, db / 15))) ))
                }
                return out
            }
            Rectangle { y: parent.height / 2; width: parent.width; height: 1; color: theme.colors.outlineVariant; opacity: 0.6 }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "transparent"
                    fillGradient: LinearGradient {
                        y1: 0; y2: curve.height
                        GradientStop { position: 0; color: Qt.alpha(theme.colors.accent, 0.45) }
                        GradientStop { position: 1; color: Qt.alpha(theme.colors.accent, 0) }
                    }
                    PathPolyline { path: curve.line.concat([Qt.point(curve.width, curve.height), Qt.point(0, curve.height), curve.line[0]]) }
                }
                ShapePath {
                    strokeColor: theme.colors.accent; strokeWidth: 2; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap
                    PathPolyline { path: curve.line }
                }
            }
        }

        Item {
            id: board
            x: 8; y: 80; width: parent.width - 16; height: 24 + root.railHeight + 24
            readonly property real railTop: 28
            readonly property real railBottom: 28 + root.railHeight - 8
            opacity: root.live ? 1 : 0.5
            Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }

            Lightning {
                id: lightning
                anchors.fill: parent
                accent: theme.colors.accent
                core: theme.colors.primaryText
                railTop: board.railTop
                railBottom: board.railBottom
                points: {
                    const out = []
                    for (let i = 0; i < knobs.count; i++) { const k = knobs.itemAt(i); if (k) out.push(Qt.point(k.x + k.width / 2, k.knobY)) }
                    return out
                }
            }
            Repeater {
                id: knobs
                model: root.equalizer.bands.length
                Item {
                    id: band
                    required property int index
                    readonly property real gain: root.equalizer.gains[index]
                    readonly property int hertz: root.equalizer.bands[index]
                    property real shown: gain
                    Behavior on shown { enabled: !Motion.reduced && !grab.pressed; NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
                    readonly property real knobY: board.railTop + (board.railBottom - board.railTop) * (1 - (shown + root.equalizer.most) / (2 * root.equalizer.most))
                    readonly property real strike: lightning.strikeAt(index)
                    readonly property real middle: (board.railTop + board.railBottom) / 2
                    x: index * width; width: board.width / knobs.count; height: board.height
                    Caption { anchors.horizontalCenter: parent.horizontalCenter; text: root.sign(band.gain); font.pixelSize: 11; color: band.gain ? theme.colors.primaryText : theme.colors.secondaryText }
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: board.railTop; width: 4; height: board.railBottom - y; radius: 2; color: theme.colors.outlineVariant }
                    // From the middle to the knob.
                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: Math.min(band.middle, band.knobY); width: 4; height: Math.abs(band.knobY - band.middle); radius: 2; color: theme.colors.accent }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: band.knobY - height / 2
                        width: 28; height: 14; radius: 7
                        color: theme.colors.accent
                        scale: 1 + band.strike * 0.35 + (grab.pressed ? 0.15 : grab.containsMouse ? 0.08 : 0)
                        Rectangle { anchors.centerIn: parent; width: 10; height: 2; radius: 1; color: theme.colors.background }
                    }
                    Caption { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; text: band.hertz >= 1000 ? band.hertz / 1000 + "k" : band.hertz }
                    MouseArea {
                        id: grab
                        anchors.fill: parent
                        hoverEnabled: true
                        preventStealing: true
                        cursorShape: Qt.PointingHandCursor
                        function move(y: real) {
                            const g = root.equalizer.most * (1 - 2 * (y - board.railTop) / (board.railBottom - board.railTop))
                            // Half steps, and it catches on zero.
                            root.equalizer.setBand(band.index, Math.abs(g) < 0.6 ? 0 : Math.round(g * 2) / 2)
                        }
                        onPressed: event => move(event.y)
                        onPositionChanged: event => { if (pressed) move(event.y) }
                        onDoubleClicked: root.equalizer.setBand(band.index, 0)
                        onWheel: event => root.equalizer.setBand(band.index, band.gain + (event.angleDelta.y > 0 ? 0.5 : -0.5))
                    }
                }
            }
        }
        Caption { x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; text: "Bass"; font.pixelSize: 11 }
        Caption { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; text: "Middle"; font.pixelSize: 11 }
        Caption { anchors.right: parent.right; anchors.rightMargin: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; text: "Treble"; font.pixelSize: 11 }
    }

    Flow {
        id: chips
        width: parent.width
        spacing: 6
        Repeater {
            model: root.equalizer.presets
            Chip {
                required property var modelData
                required property int index
                text: modelData.name
                chosen: root.equalizer.preset === modelData.name
                removable: index >= root.equalizer.builtIn.length
                onClicked: root.choose(modelData.name)
                onRemoved: root.equalizer.forget(modelData.name)
            }
        }
    }

    // Keep what the sliders say, under a name.
    Item {
        id: footer
        width: parent.width; height: 32
        Caption {
            visible: !root.naming
            x: theme.spacing.sm
            anchors.verticalCenter: parent.verticalCenter
            text: !root.live ? "Off. Pick a preset to turn it on" : root.equalizer.preset === "" ? "Your own setting" : "Double click a slider for zero"
        }
        Chip { visible: !root.naming && root.equalizer.preset === ""; anchors.right: parent.right; icon: "save"; text: "Save as preset"; onClicked: { name.text = ""; root.naming = true; name.forceActiveFocus() } }
        Rectangle {
            visible: root.naming
            width: parent.width - buttons.width - 8; height: 32; radius: 16
            color: theme.colors.notchRaised
            TextInput {
                id: name
                anchors.fill: parent
                anchors.leftMargin: 14; anchors.rightMargin: 14
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                maximumLength: 24
                color: theme.colors.primaryText
                selectionColor: theme.colors.accent
                font.family: Fonts.text
                font.pixelSize: theme.typography.caption
                property bool refused: false
                onTextChanged: refused = false
                onAccepted: { if (root.equalizer.keep(text)) root.naming = false; else refused = true }
                Keys.onEscapePressed: event => { root.naming = false; event.accepted = true }
                Caption { anchors.verticalCenter: parent.verticalCenter; visible: name.text === ""; text: name.refused ? "Give it a name first" : "Name" }
                Caption { anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; visible: name.refused && name.text !== ""; text: "That name is taken" }
            }
        }
        Row {
            id: buttons
            visible: root.naming
            anchors.right: parent.right
            spacing: 6
            Chip { chosen: true; text: "Save"; onClicked: name.accepted() }
            Chip { text: "Cancel"; onClicked: root.naming = false }
        }
    }
}
