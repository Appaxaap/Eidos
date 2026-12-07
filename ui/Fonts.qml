pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property alias text: sans.name
    FontLoader { id: sans; source: Qt.resolvedUrl("fonts/GoogleSansFlex.ttf") }
}
