pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../launcher"
import "../../ui"
import "../../ui/components"
import "../../services"

Column {
    id: root
    required property var prefs
    required property var stats
    readonly property bool monitoring: prefs.values.monitor && prefs.anyMeter && prefs.values.monitorLauncher && !prefs.monitorOnBar
    readonly property bool metersAtSide: monitoring && !prefs.values.monitorAtBottom
    readonly property bool metersAtBottom: monitoring && prefs.values.monitorAtBottom
    property var calculatorResult: null
    // Fixed places, so that each shortcut keeps opening the same app.
    readonly property int maxPins: 8
    readonly property var pinned: {
        const ids = prefs.values.pinnedApps.split(",")
        return Array.from({ length: maxPins }, (_, i) => ids[i] || "")
    }
    // Four places at first; more appear as they are filled.
    readonly property int pinPlaces: Math.max(4, ...pinned.map((id, i) => id ? i + 1 : 0))
    // Hidden while searching, except to show why another pin was refused.
    readonly property bool showPins: search.text.length === 0 || full
    property bool full: false
    readonly property bool pinsAtSide: prefs.values.pinsAtSide
    signal dismissed()
    spacing: theme.spacing.sm
    Theme { id: theme }
    ApplicationModel { id: apps }

    function reset() {
        search.text = ""
        full = false
        list.currentIndex = 0
        search.forceActiveFocus()
    }
    function setQuery(value) { search.text = value }
    function appFor(slot) {
        const id = pinned[slot]
        // The list is read too, so that tiles fill in once apps have loaded.
        return id && DesktopEntries.applications.values.length ? DesktopEntries.byId(id) : null
    }
    function launch(slot) {
        const app = appFor(slot)
        if (!app) return false
        Launch.app(app)
        root.dismissed()
        return true
    }
    function togglePin(app) {
        if (!app || app.isSetting) return
        const next = pinned.slice()
        let slot = next.indexOf(app.id)
        if (slot >= 0) next[slot] = ""
        else {
            slot = next.findIndex((id, i) => !appFor(i))
            full = slot < 0
            if (full) return
            next[slot] = app.id
        }
        full = false
        prefs.values.pinnedApps = next.join(",")
    }
    // The place a dragged pin would land in, -1 when none is dragged.
    property int dropSlot: -1
    function movePin(from, to) {
        const next = pinned.slice()
        next.splice(to, 0, next.splice(from, 1)[0])
        prefs.values.pinnedApps = next.join(",")
    }
    function unpin(slot) {
        const next = pinned.slice()
        next[slot] = ""
        full = false
        prefs.values.pinnedApps = next.join(",")
    }
    function isCalculation(value) {
        // Never hand qalc its program starter or quoted text.
        if (/command|["'`]/i.test(value)) return false
        return /[+*\/=^%()]|\d\s*-\s*\d|\b(sqrt|sin|cos|tan|log|ln)\b|\b\d+\s+(of|in|to)\s+\w+/i.test(value.trim())
    }
    function activate() {
        if (calculatorResult) {
            Quickshell.clipboardText = calculatorResult.result
        } else {
            const app = apps.filteredApplications[list.currentIndex]
            if (!app) return
            if (app.isSetting) app.execute()
            else Launch.app(app)
        }
        root.dismissed()
    }

    CalculatorService {
        id: calculator
        onCompleted: (expression, value) => {
            if (expression === search.text && value.length > 0)
                root.calculatorResult = { result: value, expression: expression }
        }
    }
    Timer {
        id: debounce
        interval: 150
        onTriggered: if (root.isCalculation(search.text)) calculator.calculate(search.text)
    }

    Item {
        width: parent.width
        height: 36
        Glyph { x: theme.spacing.xs; anchors.verticalCenter: parent.verticalCenter; code: "search"; size: 18; color: theme.colors.secondaryText }
        Row {
            id: pins
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            visible: !root.pinsAtSide && root.showPins
            Repeater {
                model: root.pinPlaces
                PinChip { launcher: root; gap: pins.spacing }
            }
        }
        TextInput {
            font.family: Fonts.text
            font.letterSpacing: -0.3
            id: search
            anchors.fill: parent
            anchors.leftMargin: 36
            anchors.rightMargin: pins.visible ? pins.width + theme.spacing.sm : theme.spacing.sm
            verticalAlignment: TextInput.AlignVCenter
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.bodyLarge
            clip: true
            onTextChanged: {
                apps.query = text
                root.full = false
                list.currentIndex = 0
                root.calculatorResult = null
                debounce.restart()
            }
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onReturnPressed: root.activate()
            Keys.onEnterPressed: root.activate()
            Keys.onPressed: event => {
                if (!(event.modifiers & Qt.ControlModifier)) return
                if (event.key === Qt.Key_P) root.togglePin(apps.filteredApplications[list.currentIndex])
                else if (event.key >= Qt.Key_1 && event.key < Qt.Key_1 + root.maxPins) root.launch(event.key - Qt.Key_1)
                else return
                event.accepted = true
            }
            StyledText {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: search.text.length === 0
                text: root.full ? root.maxPins + " pins used, right-click one" : "Search…"
                color: theme.colors.secondaryText
                font: search.font
            }
        }
    }

    Rectangle { width: parent.width; height: 1; color: theme.colors.border }

    CalculatorItem {
        width: parent.width
        height: implicitHeight
        visible: root.calculatorResult !== null
        expression: root.calculatorResult ? root.calculatorResult.expression : ""
        result: root.calculatorResult ? root.calculatorResult.result : ""
        selected: true
        onActivated: root.activate()
    }

    Item {
        width: parent.width
        // Grows with the pins at the side, and stays so while searching hides them.
        height: Math.max(root.metersAtBottom ? 274 : 340, root.pinsAtSide ? rail.y + root.pinPlaces * (44 + rail.spacing) - rail.spacing : 0)
        visible: root.calculatorResult === null

        SystemCard {
            id: meters
            visible: root.metersAtSide
            anchors.right: parent.right
            width: 64
            height: parent.height
            vertical: true
            stats: root.stats
            shown: root.prefs.shownMeters
            onOpened: root.dismissed()
        }

        Column {
            id: rail
            y: 3
            spacing: theme.spacing.sm
            visible: root.pinsAtSide && root.showPins
            Repeater {
                model: root.pinPlaces
                PinChip { launcher: root; size: 44; vertical: true; gap: rail.spacing }
            }
        }

        ListView {
            id: list
            x: rail.visible ? rail.width + theme.spacing.sm : 0
            width: parent.width - x - (root.metersAtSide ? meters.width + theme.spacing.sm : 0)
            height: parent.height
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: apps.filteredApplications
            keyNavigationWraps: true
            highlightMoveDuration: theme.animation.selection
            highlightMoveVelocity: -1
            highlight: Rectangle {
                radius: theme.radius.sm
                color: theme.colors.notchRaised
                Rectangle { x: 2; width: 3; height: parent.height - 20; radius: 1.5; anchors.verticalCenter: parent.verticalCenter; color: theme.colors.accent }
            }
            delegate: ApplicationItem {
                required property var modelData
                required property int index
                width: list.width
                height: implicitHeight
                application: modelData
                selected: ListView.isCurrentItem
                onHovered: list.currentIndex = index
                onActivated: { list.currentIndex = index; root.activate() }
                pinned: !modelData.isSetting && root.pinned.includes(modelData.id)
                onPinToggled: root.togglePin(modelData)
            }
            StyledText {
                anchors.centerIn: parent
                visible: list.count === 0
                text: "Nothing found"
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.body
            }
        }
    }

    SystemCard {
        visible: root.metersAtBottom
        width: parent.width
        stats: root.stats
        shown: root.prefs.shownMeters
        onOpened: root.dismissed()
    }
}
