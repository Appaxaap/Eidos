import QtQuick
import ".."

// Eidos's text: Google Sans Flex, set slightly tight.
// On the notch, island and bar (their views say so with eidosTopFont), the
// Font card in Look can swap the font and its style.
Text {
    id: styled
    // Much of what is shown comes from outside (device, network and app names),
    // so it is never read as markup.
    textFormat: Text.PlainText
    readonly property bool onTop: {
        for (let p = parent; p; p = p.parent) if (p["eidosTopFont"] === true) return true
        return false
    }
    // The size the bar or notch around it is drawn at; 0 elsewhere.
    readonly property real zoom: {
        for (let p = parent; p; p = p.parent) if (p["eidosZoom"] !== undefined) return p["eidosZoom"]
        return 0
    }
    // Sharper at a fixed size, and nothing there is stretched.
    renderType: zoom > 0 ? Text.NativeRendering : Text.QtRendering
    readonly property bool custom: onTop && Fonts.topCustom
    font.family: custom && Fonts.topFamily !== "" ? Fonts.topFamily : Fonts.text
    font.letterSpacing: (-0.3 + (custom ? Fonts.topSpacing : 0)) * (zoom || 1)
    font.italic: custom && Fonts.topItalic
    font.underline: custom && Fonts.topUnderline
    font.strikeout: custom && Fonts.topStrike
    font.capitalization: !custom ? Font.MixedCase
        : Fonts.topCaps === "upper" ? Font.AllUppercase
        : Fonts.topCaps === "small" ? Font.SmallCaps : Font.MixedCase

    // Size and weight are set by each text itself, so they are changed here
    // from what it asked for, and put back when the custom font is off.
    property real ownSize: 0
    property int ownWeight: -1
    function restyle() {
        const on = custom && (Fonts.topSize !== 1 || Fonts.topWeight > 0)
        if (!on) {
            if (ownSize > 0) { font.pixelSize = ownSize; font.weight = ownWeight; ownSize = 0 }
            return
        }
        if (ownSize === 0) { ownSize = font.pixelSize > 0 ? font.pixelSize : 13; ownWeight = font.weight }
        font.pixelSize = Math.max(6, Math.round(ownSize * Fonts.topSize))
        font.weight = Fonts.topWeight > 0 ? Fonts.topWeight : ownWeight
    }
    onCustomChanged: restyle()
    Component.onCompleted: restyle()
    Connections {
        target: Fonts
        enabled: styled.onTop
        function onTopSizeChanged() { styled.restyle() }
        function onTopWeightChanged() { styled.restyle() }
    }
}
