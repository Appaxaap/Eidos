import QtQuick
import ".."

// An upright slider that fills from the bottom. The arrow opens KDE's settings.
Rectangle {
    id: tall
    property string code
    property real value: 0
    property bool dimmed: false
    property bool iconClicks: false
    property bool chevron: true
    signal moved(real value)
    signal iconClicked()
    signal opened()
    Theme { id: theme; host: tall }
    // The fill never gets shorter than this, so the icon always sits on it.
    readonly property int foot: 66
    // Text and icons on the fill, which is dark on a light background.
    readonly property color ink: theme.colors.light ? Qt.alpha(theme.colors.notch, 1) : theme.colors.background
    readonly property real filled: foot + (height - foot) * Math.max(0, Math.min(1, value))
    width: 62
    radius: 22
    color: theme.colors.notchRaised

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: tall.filled
        radius: tall.radius
        color: tall.dimmed ? theme.colors.secondaryText : theme.colors.primaryText
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function update(y) { tall.moved(Math.max(0, Math.min(1, (height - y - tall.foot / 2) / (height - tall.foot)))) }
        onPressed: event => update(event.y)
        onPositionChanged: event => update(event.y)
        onWheel: event => tall.moved(Math.max(0, Math.min(1, tall.value + (event.angleDelta.y > 0 ? 0.05 : -0.05))))
    }
    Glyph {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 12
        code: tall.code
        size: 19
        color: tall.ink
        MouseArea { anchors.fill: parent; anchors.margins: -10; enabled: tall.iconClicks; cursorShape: Qt.PointingHandCursor; onClicked: tall.iconClicked() }
    }
    StyledText {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 40
        text: Math.round(tall.value * 100) + "%"
        color: tall.ink
        font.pixelSize: theme.typography.caption
        font.weight: Font.Bold
    }
    Glyph {
        visible: tall.chevron
        anchors.horizontalCenter: parent.horizontalCenter
        y: 8
        code: "chevron_right"
        size: 12
        // On the fill once it reaches up here.
        color: tall.filled > tall.height - 20 ? tall.ink : theme.colors.secondaryText
        MouseArea { anchors.fill: parent; anchors.margins: -7; cursorShape: Qt.PointingHandCursor; onClicked: tall.opened() }
    }
}
