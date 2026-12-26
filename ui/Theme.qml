import QtQuick
import "."

QtObject {
    id: themeRoot
    // Where this theme is used: give it the item it sits in (`host: parent`).
    // Inside Pixel style quick settings (an item with eidosPixel: true) the
    // cards take Pixel's own colour and transparency, not the Look tab's.
    property Item host: null
    // Drawn bigger or smaller (Top bar size): text sizes and gaps come out in
    // whole pixels at that size, instead of being stretched, which blurs them.
    property real zoom: 1
    function z(size: real): int { return Math.max(1, Math.ceil(size * zoom - 0.5)) }
    readonly property bool pixel: {
        for (let p = host; p; p = p.parent) if (p["eidosPixel"] === true) return true
        return false
    }

    component Colors: QtObject {
        property bool pixel: false
        readonly property color background: "#090B0C"
        readonly property color notch: Qt.rgba(Accent.background.r, Accent.background.g, Accent.background.b, 1 - Accent.backgroundTransparency)
        // The boxes on panels (quick settings, toasts, menus): the card colour.
        readonly property color notchRaised: raised("#17171B", false)
        readonly property color notchHover: raised("#25252B", true)
        readonly property color surface: fade("#66111416")
        readonly property color elevatedSurface: fade("#661A1D1F")
        readonly property color surfaceContainer: fade("#6616191B")
        readonly property color surfaceContainerHigh: fade("#66222629")
        readonly property color primaryContainer: fade("#6625292B")
        readonly property color primaryContainerText: "#F1F3F4"
        readonly property color secondaryContainer: fade("#66202426")
        readonly property color secondaryContainerText: "#E2E5E7"
        // Cards: the shade lighter than the background, or the colour picked
        // for them; either way their own transparency adds to the background's.
        readonly property color card: raised("#0E0E11", false)
        readonly property color border: lift("#1E1E23")
        readonly property color outlineVariant: lift("#3A3F42")
        readonly property color primaryText: light ? "#17171B" : "#ECECEF"
        readonly property color secondaryText: lift("#83838C")
        readonly property color accent: light ? Qt.darker(Accent.color, 1.4) : Accent.color
        readonly property color success: "#C8CBCB"
        readonly property color warning: "#D2D2D2"
        readonly property color error: "#B9B9B9"
        readonly property color info: "#C7C7C7"
        readonly property bool light: notch.r * 0.299 + notch.g * 0.587 + notch.b * 0.114 > 0.5
        // Shades are given as they look on black: added to a dark background, taken from a light one.
        function lift(shade: color): color {
            const way = light ? -1 : 1
            return Qt.rgba(notch.r + way * shade.r, notch.g + way * shade.g, notch.b + way * shade.b, 1 - Accent.backgroundTransparency)
        }
        // A card shade: as before, or the picked card colour (a step lighter or
        // darker under the mouse). The card transparency adds to the background's.
        function raised(shade: color, hover: bool): color {
            let base = lift(shade)
            const custom = pixel ? Accent.pixelCardCustom : Accent.cardCustom
            const see = pixel ? Accent.pixelCardTransparency : Accent.cardTransparency
            if (custom) {
                const c = pixel ? Accent.pixelCardColor : Accent.cardColor
                const step = hover ? (c.r * 0.299 + c.g * 0.587 + c.b * 0.114 > 0.5 ? -0.07 : 0.07) : 0
                base = Qt.rgba(Math.max(0, Math.min(1, c.r + step)), Math.max(0, Math.min(1, c.g + step)), Math.max(0, Math.min(1, c.b + step)), 1)
            }
            return Qt.rgba(base.r, base.g, base.b, (1 - Accent.backgroundTransparency) * (1 - see))
        }
        function fade(value: color): color {
            return Qt.rgba(value.r, value.g, value.b, value.a * (1 - Accent.backgroundTransparency))
        }
    }

    component Radius: QtObject {
        readonly property int xs: 8
        readonly property int sm: 12
        readonly property int md: 16
        readonly property int lg: 20
        readonly property int xl: 28
        readonly property int xxl: 36
        readonly property int pill: 9999
    }

    component Spacing: QtObject {
        property real zoom: 1
        readonly property int xs: Math.ceil(4 * zoom - 0.5)
        readonly property int sm: Math.ceil(8 * zoom - 0.5)
        readonly property int md: Math.ceil(12 * zoom - 0.5)
        readonly property int lg: Math.ceil(16 * zoom - 0.5)
        readonly property int xl: Math.ceil(24 * zoom - 0.5)
        readonly property int xxl: Math.ceil(32 * zoom - 0.5)
    }

    component Typography: QtObject {
        property real zoom: 1
        readonly property int display: Math.ceil(32 * zoom - 0.5)
        readonly property int heading1: Math.ceil(24 * zoom - 0.5)
        readonly property int heading2: Math.ceil(18 * zoom - 0.5)
        readonly property int bodyLarge: Math.ceil(16 * zoom - 0.5)
        readonly property int body: Math.ceil(14 * zoom - 0.5)
        readonly property int caption: Math.ceil(12 * zoom - 0.5)
        readonly property int label: Math.ceil(11 * zoom - 0.5)
        readonly property int status: Math.ceil(13 * zoom - 0.5)
    }

    component Timing: QtObject {
        readonly property int fast: 120
        readonly property int normal: 180
        readonly property int slow: 300
        readonly property int spring: 260
        readonly property real springDamping: 0.82
        readonly property real springVelocity: 0.8
        readonly property int selection: 180
        readonly property int emphasized: 320
        readonly property int morph: 420
        readonly property int press: 110       // squeeze when pressed
        readonly property int hover: 150       // grow when hovered
        readonly property int stagger: 45      // delay between items entering
        readonly property real hoverScale: Motion.reduced ? 1 : 1.04
        readonly property real pressScale: Motion.reduced ? 1 : 0.95
        readonly property real expressiveSpring: 3.2
        readonly property real expressiveDamping: 0.34
    }

    component Elevation: QtObject {
        readonly property color e1: "#40000000"
        readonly property color e2: "#59000000"
        readonly property color e3: "#73000000"
        readonly property int e1Offset: 2
        readonly property int e1Spread: 8
        readonly property int e2Offset: 8
        readonly property int e2Spread: 24
        readonly property int e3Offset: 16
        readonly property int e3Spread: 40
    }

    readonly property color accentGlow: "#40000000"

    component NotchSizes: QtObject {
        readonly property int idleWidth: 88
        readonly property int idleHeight: 32
        readonly property int gap: 6
        readonly property int flare: 12  // notch corners into the screen edge
    }

    // Each group has its own type, so tools can check names like theme.colors.card.
    readonly property Colors colors: Colors { pixel: themeRoot.pixel }
    readonly property Radius radius: Radius {}
    readonly property Spacing spacing: Spacing { zoom: themeRoot.zoom }
    readonly property Typography typography: Typography { zoom: themeRoot.zoom }
    readonly property Timing animation: Timing {}
    readonly property Elevation elevation: Elevation {}
    readonly property NotchSizes notch: NotchSizes {}
}
