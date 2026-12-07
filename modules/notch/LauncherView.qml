import QtQuick
import Quickshell
import "../launcher"
import "../../ui"

Column {
    id: root
    property var calculatorResult: null
    signal dismissed()
    spacing: theme.spacing.sm
    Theme { id: theme }
    ApplicationModel { id: apps }

    function reset() {
        search.text = ""
        list.currentIndex = 0
        search.forceActiveFocus()
    }
    function setQuery(value) { search.text = value }
    function isCalculation(value) {
        return /[+*\/=^%()]|\d\s*-\s*\d|\b(sqrt|sin|cos|tan|log|ln)\b|\b\d+\s+(of|in|to)\s+\w+/i.test(value.trim())
    }
    function activate() {
        if (calculatorResult) {
            Quickshell.clipboardText = calculatorResult.result
        } else {
            const app = apps.filteredApplications[list.currentIndex]
            if (!app) return
            app.execute()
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

    Rectangle {
        width: parent.width
        height: 44
        radius: theme.radius.md
        color: theme.colors.notchRaised
        TextInput {
            id: search
            anchors.fill: parent
            anchors.leftMargin: theme.spacing.lg
            anchors.rightMargin: theme.spacing.lg
            verticalAlignment: TextInput.AlignVCenter
            color: theme.colors.primaryText
            font.pixelSize: theme.typography.bodyLarge
            clip: true
            onTextChanged: {
                apps.query = text
                list.currentIndex = 0
                root.calculatorResult = null
                debounce.restart()
            }
            Keys.onDownPressed: list.incrementCurrentIndex()
            Keys.onUpPressed: list.decrementCurrentIndex()
            Keys.onReturnPressed: root.activate()
            Keys.onEnterPressed: root.activate()
            Text {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: search.text.length === 0
                text: "Search apps or calculate…"
                color: theme.colors.secondaryText
                font: search.font
            }
        }
    }

    CalculatorItem {
        width: parent.width
        height: implicitHeight
        visible: root.calculatorResult !== null
        expression: root.calculatorResult ? root.calculatorResult.expression : ""
        result: root.calculatorResult ? root.calculatorResult.result : ""
        selected: true
        onActivated: root.activate()
    }

    ListView {
        id: list
        width: parent.width
        height: 316
        visible: root.calculatorResult === null
        clip: true
        spacing: theme.spacing.xs
        boundsBehavior: Flickable.StopAtBounds
        model: apps.filteredApplications
        keyNavigationWraps: true
        highlightMoveDuration: theme.animation.selection
        highlightMoveVelocity: -1
        highlight: Rectangle { radius: theme.radius.md; color: theme.colors.notchHover }
        delegate: ApplicationItem {
            required property var modelData
            required property int index
            width: list.width
            height: implicitHeight
            application: modelData
            selected: ListView.isCurrentItem
            onHovered: list.currentIndex = index
            onActivated: { list.currentIndex = index; root.activate() }
        }
        Text {
            anchors.centerIn: parent
            visible: list.count === 0
            text: "No applications found"
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.body
        }
    }
}
