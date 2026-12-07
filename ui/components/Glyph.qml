import QtQuick
import ".."

// Material Design icon from a Nerd Font, addressed by code point.
Text {
    required property int code
    property int size: 16
    Theme { id: theme }
    text: String.fromCodePoint(code)
    color: theme.colors.primaryText
    font.family: theme.iconFont
    font.pixelSize: size
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
}
