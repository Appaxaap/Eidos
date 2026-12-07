import QtQuick
import Quickshell.Io

Item {
    id: root
    property string expression: ""
    property string running: ""
    signal completed(string expression, string value)

    function calculate(value) {
        expression = String(value)
        start()
    }
    // One qalc at a time; a newer expression runs when the current one exits.
    function start() {
        if (process.running || !expression.trim()) return
        running = expression
        process.command = ["qalc", "-t", running]
        process.running = true
    }

    Process {
        id: process
        stdout: StdioCollector { id: output }
        onExited: exitCode => {
            if (root.running !== root.expression) { Qt.callLater(root.start); return }
            if (exitCode === 0) root.completed(root.running, output.text.trim())
        }
    }
}
