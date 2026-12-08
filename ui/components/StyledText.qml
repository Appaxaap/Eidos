import QtQuick
import ".."

// Eidos's text: Google Sans Flex, set slightly tight.
Text {
    // Much of what is shown comes from outside (device, network and app names),
    // so it is never read as markup.
    textFormat: Text.PlainText
    font.family: Fonts.text
    font.letterSpacing: -0.3
}
