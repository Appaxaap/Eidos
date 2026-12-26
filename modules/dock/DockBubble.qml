import QtQuick
import "../../ui"
import "../../ui/components"

// One bubble for the whole dock, so two of them can never show at once while
// the icons are growing under the pointer.
Rectangle {
    id: root

    property string text: ""
    property bool shown: false
    // Vertical docks stack the letters (left side) or rotate the label 90
    // degrees (right side, reading top-to-bottom); horizontal docks unchanged.
    property bool vertical: false
    property bool flip: false
    // Title styling from prefs. Empty colour strings fall back to the theme
    // colours, so the original dock (which passes nothing) keeps its look.
    property bool titlesEnabled: true
    // When on, the pill copies the Look tab: background = theme.colors.notch
    // (the Look background at its own transparency), no outline, theme text.
    property bool followTheme: false
    property string bgColor: ""
    property real bgAlpha: 1.0
    property string borderColor: ""
    property real borderAlpha: 1.0
    property string textColor: ""
    property real textAlpha: 1.0

    Theme { id: theme }

    // Qt.rgba needs a real colour, not a hex string: reading .r/.g/.b off a
    // string gives undefined, which turned every picked colour into garbage.
    // Qt.color() parses "#rrggbb" (and named colours); empty means the theme
    // colour, with the transparency applied on top of whichever is used.
    function themed(hex, fallback, alpha) {
        const c = (hex && hex.length > 0) ? Qt.color(hex) : fallback
        return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, alpha)))
    }

    // An empty name means the tile was told to show no title, so the bubble
    // stays away instead of drawing a blank pill.
    readonly property bool hasText: text.trim().length > 0
    // The label has to have been laid out before the pill is drawn. On the first
    // frame after the text arrives its width is still 0, which drew a 16px empty
    // pill for a frame and then snapped out to the real width.
    readonly property bool ready: hasText && label.implicitWidth > 0
    // A short dwell so a pointer sweeping across the dock does not flash a
    // bubble for every icon it passes.
    property bool dwell: false
    readonly property bool active: shown && dwell && ready
    property real rise: active ? 0 : 4


    // Upright stacked letters on vertical docks; pill sizes from the text,
    // floored so it can never collapse to 0x0.
    implicitWidth: Math.max(24, label.implicitWidth + theme.spacing.sm * 2)
    implicitHeight: Math.max(24, label.implicitHeight + theme.spacing.xs * 2)
    width: implicitWidth
    height: implicitHeight
    radius: theme.radius.pill
    color: followTheme ? theme.colors.notch : themed(bgColor, theme.colors.notchRaised, bgAlpha)
    border.width: followTheme ? 0 : 1
    border.color: followTheme ? Qt.rgba(0, 0, 0, 0) : themed(borderColor, theme.colors.outlineVariant, borderAlpha)

    opacity: active ? 1 : 0
    // Never draw the pill while the label has no text or has not been laid out
    // yet: an empty label gives a 16x25 blank pill, and during the fade that
    // follows a name being cleared (Peek has a blank name) that pill sat on
    // screen for a moment. No name, no bubble, whatever the fade is doing.
    visible: root.ready && opacity > 0
    transform: Translate { y: root.rise }

    Timer {
        id: dwellTimer
        interval: theme.animation.hover
        repeat: false
        onTriggered: root.dwell = true
    }

    onShownChanged: {
        if (shown) {
            dwellTimer.restart()
        } else {
            dwellTimer.stop()
            dwell = false
        }
    }

    // A different tile is a different name. Without this the dwell from the
    // previous tile carried over, so the bubble stayed up and flashed the old
    // name (or an empty pill) at the new tile's position for a frame.
    onTextChanged: {
        dwell = false
        if (shown) dwellTimer.restart()
    }

    // Without this the fade-out still runs after the text is gone, which left a
    // thin empty pill on screen for a moment. No text, no animation.
    Behavior on opacity {
        enabled: root.ready
        NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutCubic }
    }
    Behavior on rise { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutCubic } }

    StyledText {
        id: label
        anchors.centerIn: parent
        width: implicitWidth
        height: implicitHeight
        text: root.vertical
              ? root.text.split("").join("\n") : root.text
        color: root.followTheme ? theme.colors.primaryText : root.themed(root.textColor, theme.colors.primaryText, root.textAlpha)
        font.pixelSize: theme.typography.caption
        horizontalAlignment: Text.AlignHCenter
        lineHeight: 0.9
        lineHeightMode: Text.ProportionalHeight
    }
}
