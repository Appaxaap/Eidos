pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property alias text: sans.name
    FontLoader { id: sans; source: Qt.resolvedUrl("fonts/GoogleSansFlex.ttf") }

    // The Font card in Look, for the text on the notch, island and bar only.
    // Set from the settings by Notch.qml; StyledText reads them.
    property bool topCustom: false
    property string topFamily: ""
    property int topWeight: -1          // -1: each text keeps its own weight
    property bool topItalic: false
    property bool topUnderline: false
    property bool topStrike: false
    property string topCaps: ""         // "", "upper" or "small"
    property real topSize: 1
    property real topSpacing: 0         // extra letter spacing, in pixels
}
