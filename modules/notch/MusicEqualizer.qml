pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../../ui"
import "../../ui/components"

// The music player's own equalizer: only what it plays goes through it. The
// presets are shared with the one for everything you hear.
Rectangle {
    id: root
    required property var player
    required property var equalizer
    readonly property bool both: player.eq.on && equalizer.on
    signal menuAsked(Item from, var items)
    signal nameAsked()
    radius: 20
    color: Qt.alpha(theme.colors.primaryText, 0.05)
    Theme { id: theme; host: root }

    function presetMenu() {
        const list = equalizer.presets.map((p, i) => ({ text: p.name, icon: "", ticked: player.preset === p.name, run: () => player.setEq({ gains: p.gains.slice(), on: true }) }))
        if (player.preset === "") list.unshift({ text: "Save as preset…", icon: "save", run: () => root.nameAsked() })
        return list
    }

    MusicChip { id: onChip; x: 14; y: 14; text: root.player.eq.on ? "On" : "Off"; chosen: root.player.eq.on; onClicked: root.player.setEq({ on: !root.player.eq.on }) }
    // Winamp's Auto: here it keeps boosts from crackling.
    MusicChip { id: autoChip; anchors.left: onChip.right; anchors.leftMargin: 6; y: 14; text: "Auto level"; chosen: root.player.eq.auto; onClicked: root.player.setEq({ auto: !root.player.eq.auto }) }
    MusicChip { id: presetChip; anchors.right: parent.right; anchors.rightMargin: 14; y: 14; icon: "expand_more"; text: root.player.preset || "Presets"; onClicked: root.menuAsked(presetChip, root.presetMenu()) }

    Item {
        id: board
        x: 8; y: 56; width: parent.width - 16; height: 156
        opacity: root.player.eq.on ? 1 : 0.5
        Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
        readonly property real slot: width / 11.5
        Rectangle { x: board.slot * 1.25; y: 22; width: 1; height: 112; color: Qt.alpha(theme.colors.primaryText, 0.12) }
        // The shape of the sound: a line through all ten, filled down to the bottom.
        Shape {
            id: curve
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            readonly property var line: {
                const at = root.player.eq.gains.map((g, i) => Qt.point(board.slot * (i + 2), 22 + 112 * (1 - (g + 12) / 24)))
                const out = []
                for (let i = 0; i < at.length - 1; i++) {
                    const a = at[Math.max(0, i - 1)], b = at[i], c = at[i + 1], d = at[Math.min(at.length - 1, i + 2)]
                    for (let t = 0; t < 1; t += 0.1) {
                        const y = 0.5 * (2 * b.y + (c.y - a.y) * t + (2 * a.y - 5 * b.y + 4 * c.y - d.y) * t * t + (3 * b.y - a.y - 3 * c.y + d.y) * t * t * t)
                        out.push(Qt.point(b.x + (c.x - b.x) * t, Math.max(22, Math.min(134, y))))
                    }
                }
                out.push(at[at.length - 1])
                return out
            }
            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    y1: 22; y2: 134
                    GradientStop { position: 0; color: Qt.alpha(theme.colors.accent, 0.38) }
                    GradientStop { position: 1; color: Qt.alpha(theme.colors.accent, 0) }
                }
                PathPolyline { path: curve.line.concat([Qt.point(board.slot * 11, 134), Qt.point(board.slot * 2, 134), curve.line[0]]) }
            }
            ShapePath {
                strokeColor: Qt.alpha(theme.colors.accent, 0.8); strokeWidth: 2; fillColor: "transparent"; joinStyle: ShapePath.RoundJoin; capStyle: ShapePath.RoundCap
                PathPolyline { path: curve.line }
            }
        }
        Repeater {
            model: 11                      // Preamp, then the ten bands
            Item {
                id: band
                required property int index
                readonly property bool pre: index === 0
                readonly property real gain: pre ? root.player.eq.preamp : root.player.eq.gains[index - 1]
                readonly property real knobY: 22 + 112 * (1 - (gain + 12) / 24)
                function put(g: real) {
                    const to = Math.abs(g) < 0.6 ? 0 : Math.max(-12, Math.min(12, Math.round(g * 2) / 2))
                    if (pre) { root.player.setEq({ preamp: to }); return }
                    const next = root.player.eq.gains.slice()
                    next[index - 1] = to
                    root.player.setEq({ gains: next })
                }
                x: pre ? 0 : board.slot * (index + 0.5); width: board.slot; height: board.height
                StyledText { anchors.horizontalCenter: parent.horizontalCenter; text: (band.gain > 0 ? "+" : "") + (band.gain % 1 ? band.gain.toFixed(1) : band.gain.toFixed(0)); color: band.gain ? theme.colors.primaryText : theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 22; width: 2; height: 112; radius: 1; color: Qt.alpha(theme.colors.primaryText, 0.14) }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: band.knobY - height / 2
                    width: 18; height: 18; radius: 9
                    color: band.pre ? theme.colors.primaryText : theme.colors.accent
                    scale: grab.pressed ? 1.15 : grab.containsMouse ? 1.08 : 1
                    Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: theme.colors.background }
                }
                StyledText {
                    anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom
                    readonly property int hertz: band.pre ? 0 : root.equalizer.bands[band.index - 1]
                    text: band.pre ? "Pre" : hertz >= 1000 ? hertz / 1000 + "k" : hertz
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.label
                }
                MouseArea {
                    id: grab
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: Qt.PointingHandCursor
                    onPressed: event => band.put(12 - 24 * (event.y - 22) / 112)
                    onPositionChanged: event => { if (pressed) band.put(12 - 24 * (event.y - 22) / 112) }
                    onDoubleClicked: band.put(0)
                    onWheel: event => band.put(band.gain + (event.angleDelta.y > 0 ? 1 : -1))
                }
            }
        }
    }
    StyledText {
        visible: root.both
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 8
        text: "The equalizer for everything you hear is on too, so both change the music"
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.label
    }
}
