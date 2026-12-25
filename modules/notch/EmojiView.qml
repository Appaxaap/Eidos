pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../../ui"
import "../../ui/components"

// Emoji picker. Click or Enter copies; with Shift it collects several.
Column {
    id: root
    required property var prefs
    property var all: []
    property int group: 0          // 0 is "recently used"
    property string collected: ""
    signal dismissed()
    spacing: theme.spacing.sm
    Theme { id: theme; host: root }

    // Colour emoji fonts hold pictures in fixed sizes, so draw one large and shrink it.
    component Emoji: Item {
        property alias text: glyph.text
        property real size: 26
        width: size; height: size
        Text {
            id: glyph
            anchors.centerIn: parent
            font.family: root.emojiFont
            font.pixelSize: 64
            padding: 10   // some pictures reach past their box
            scale: parent.size / 64
            layer.enabled: true
            layer.smooth: true
            layer.mipmap: true
        }
    }

    // Apple's emoji if that font is installed, otherwise Google's.
    readonly property string emojiFont: Qt.fontFamilies().includes("Apple Color Emoji") ? "Apple Color Emoji" : "Noto Color Emoji"
    readonly property var groups: [[0, "schedule"], [1, "mood"], [2, "waving_hand"], [4, "pets"], [5, "lunch_dining"],
        [6, "directions_car"], [7, "sports_soccer"], [8, "lightbulb"], [9, "emoji_symbols"], [10, "flag"]]
    readonly property var recent: prefs.values.recentEmoji.split(" ").filter(e => e)
    readonly property var shown: {
        const query = search.text.toLowerCase().trim()
        if (query) {
            const words = query.split(/\s+/)
            const found = all.filter(e => words.every(w => (e[1] + " " + e[3]).toLowerCase().includes(w)))
            const rank = e => e[1] === query ? 0 : e[1].startsWith(query) ? 1 : e[1].includes(query) ? 2 : 3
            return found.sort((a, b) => rank(a) - rank(b))
        }
        if (group === 0) return recent.map(r => all.find(e => e[0] === r || e[4].includes(r))).filter(e => e)
        return all.filter(e => e[2] === group)
    }
    function toned(entry) {
        const tone = prefs.values.skinTone
        return tone > 0 && entry[4].length === 5 ? entry[4][tone - 1] : entry[0]
    }

    function reset() {
        search.text = ""
        collected = ""
        group = recent.length ? 0 : 1
        grid.currentIndex = 0
        grid.positionViewAtBeginning()
        search.forceActiveFocus()
    }
    function pick(entry, more) {
        if (!entry) return
        const value = toned(entry)
        collected += value
        Quickshell.execDetached(["wl-copy", "--", collected])
        const list = [value].concat(recent.filter(e => e !== value)).slice(0, 36)
        // While collecting, the grid must not reorder under the pointer.
        if (!more || group !== 0) prefs.values.recentEmoji = list.join(" ")
        if (!more) root.dismissed()
    }

    Process {
        running: true
        command: ["python3", Quickshell.shellPath("scripts/emoji.py")]
        stdout: StdioCollector { onStreamFinished: { try { root.all = JSON.parse(text) } catch (e) {} } }
    }

    Item {
        width: parent.width
        height: 36
        Glyph { x: theme.spacing.xs; anchors.verticalCenter: parent.verticalCenter; code: "search"; size: 18; color: theme.colors.secondaryText }
        TextInput {
            id: search
            anchors.fill: parent
            anchors.leftMargin: 36
            anchors.rightMargin: toneButton.width + theme.spacing.sm
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            color: theme.colors.primaryText
            font.family: Fonts.text
            font.letterSpacing: -0.3
            font.pixelSize: theme.typography.bodyLarge
            onTextChanged: { grid.currentIndex = 0; grid.positionViewAtBeginning() }
            Keys.onLeftPressed: grid.moveCurrentIndexLeft()
            Keys.onRightPressed: grid.moveCurrentIndexRight()
            Keys.onUpPressed: grid.moveCurrentIndexUp()
            Keys.onDownPressed: grid.moveCurrentIndexDown()
            Keys.onReturnPressed: event => root.pick(root.shown[grid.currentIndex], event.modifiers & Qt.ShiftModifier)
            Keys.onEnterPressed: event => root.pick(root.shown[grid.currentIndex], event.modifiers & Qt.ShiftModifier)
            StyledText {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: search.text.length === 0
                text: "Search emoji…"
                color: theme.colors.secondaryText
                font: search.font
            }
        }
        // Skin tone: click to go through them.
        Rectangle {
            id: toneButton
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 32; height: 32; radius: 16
            color: toneMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
            Emoji { anchors.centerIn: parent; size: 18; text: ["✋", "✋🏻", "✋🏼", "✋🏽", "✋🏾", "✋🏿"][root.prefs.values.skinTone] }
            MouseArea { id: toneMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.prefs.values.skinTone = (root.prefs.values.skinTone + 1) % 6 }
        }
    }

    Row {
        width: parent.width
        Repeater {
            model: root.groups
            Item {
                id: tab
                required property var modelData
                readonly property bool current: !search.text && root.group === modelData[0]
                width: parent.width / root.groups.length
                height: 30
                Rectangle { anchors.centerIn: parent; width: 30; height: 30; radius: 15; color: tab.current ? theme.colors.notchRaised : "transparent" }
                Glyph { anchors.centerIn: parent; code: tab.modelData[1]; size: 16; color: tab.current ? theme.colors.accent : theme.colors.secondaryText }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { search.text = ""; root.group = tab.modelData[0]; grid.currentIndex = 0; grid.positionViewAtBeginning() }
                }
            }
        }
    }

    Rectangle { width: parent.width; height: 1; color: theme.colors.border }

    GridView {
        id: grid
        width: parent.width
        height: 264
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: width / 9
        cellHeight: 44
        model: root.shown
        highlightMoveDuration: 0
        highlight: Rectangle { radius: theme.radius.sm; color: theme.colors.notchHover }
        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            width: grid.cellWidth
            height: grid.cellHeight
            Emoji {
                anchors.centerIn: parent; size: 27; text: root.toned(cell.modelData)
                scale: pick.pressed ? theme.animation.pressScale : grid.currentIndex === cell.index && !Motion.reduced ? 1.25 : 1
                Behavior on scale { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutBack } }
            }
            MouseArea {
                id: pick
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: grid.currentIndex = cell.index
                onClicked: event => root.pick(cell.modelData, event.modifiers & Qt.ShiftModifier)
            }
        }
        StyledText {
            anchors.centerIn: parent
            visible: grid.count === 0
            text: search.text ? "Nothing found" : "Emoji you use show up here"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.body
        }
    }

    StyledText {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: root.collected ? "Copied " + root.collected + "  ·  paste with Ctrl+V"
            : root.shown[grid.currentIndex] ? root.shown[grid.currentIndex][1] + "  ·  Shift to pick several" : ""
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.caption
    }
}
