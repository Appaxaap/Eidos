import QtQuick
import Quickshell.Io

Item {
    id: root
    width: 0
    height: 0
    visible: false
    property string expression: ""
    property string result: ""
    property bool calculating: false
    property int requestId: 0
    signal completed(string value)

    function calculate(value) {
        requestId++
        const id = requestId
        expression = String(value)
        result = ""
        calculating = expression.trim().length > 0
        if (!calculating) return
        process.command = ["qalc", "-t", expression]
        process.running = true
        process.requestId = id
    }

    Process {
        id: process
        property int requestId: 0
        command: ["qalc", "-t"]
        stdout: StdioCollector { id: output }
        onExited: (exitCode, exitStatus) => {
            if (requestId !== root.requestId) return
            const value = String(output.text || "").trim()
            root.calculating = false
            root.result = exitCode === 0 ? value : ""
            root.completed(root.result)
        }
    }
}
