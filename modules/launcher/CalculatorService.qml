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
        // qalc can start programs (command()) and take options from the text, so
        // it runs locked down: it may read files, but not write or start any.
        process.command = ["timeout", "5", "setpriv", "--landlock-access", "fs",
            "--landlock-rule", "path-beneath:read-file,read-dir:/",
            "--landlock-rule", "path-beneath:execute:/usr/lib",
            "--landlock-rule", "path-beneath:execute:/usr/bin/qalc",
            "/usr/bin/qalc", "-t", "--", running]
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
