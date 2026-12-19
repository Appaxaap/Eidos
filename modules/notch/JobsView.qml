pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// What is running in the background: each one with how long it has been going,
// a way back to where it was started, and a way to put it away.
Column {
    id: root
    required property var activity   // services/Activity
    required property var apps       // services/ActiveApp
    signal dismissed()
    spacing: theme.spacing.xs
    Theme { id: theme }

    readonly property var jobs: activity.shown
    onJobsChanged: if (!jobs.length) dismissed()

    function status(job) {
        if (job.state !== "running") return job.state === "done" ? "Done" : "Failed"
        const s = Math.max(0, Math.floor((activity.now - job.since) / 1000))
        const time = (s >= 3600 ? Math.floor(s / 3600) + " h " : "") + (s >= 60 ? Math.floor(s / 60) % 60 + " min" : s + " s")
        return (job.detail || "Running") + " · " + time
    }

    Repeater {
        model: root.jobs.length
        Rectangle {
            id: row
            required property int index
            // Looked up by place, so the rows stay put as the clock ticks.
            readonly property var job: root.jobs[index] ?? ({ key: "", name: "", state: "running", detail: "", since: 0, window: "" })
            readonly property bool reachable: job.window !== ""
            readonly property color tint: job.state === "running" ? "#0a84ff" : job.state === "done" ? "#30d158" : "#ff453a"
            function go() { root.apps.activate(job.window); root.dismissed() }
            width: root.width
            height: 46
            radius: 12
            color: rowMouse.containsMouse && reachable ? theme.colors.notchHover : theme.colors.notchRaised

            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: row.reachable
                cursorShape: Qt.PointingHandCursor
                onClicked: row.go()
            }
            Rectangle {
                id: dot
                x: theme.spacing.md
                anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: 4
                color: row.tint
            }
            Column {
                anchors.left: dot.right
                anchors.leftMargin: theme.spacing.sm
                anchors.right: buttons.left
                anchors.rightMargin: theme.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                StyledText {
                    width: parent.width
                    text: row.job.name
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    color: theme.colors.primaryText
                    font.pixelSize: theme.typography.body
                    font.weight: Font.DemiBold
                }
                StyledText {
                    width: parent.width
                    text: root.status(row.job)
                    elide: Text.ElideRight
                    color: row.job.state === "running" ? theme.colors.secondaryText : row.tint
                    font.pixelSize: theme.typography.caption
                }
            }
            Row {
                id: buttons
                anchors.right: parent.right
                anchors.rightMargin: theme.spacing.sm
                anchors.verticalCenter: parent.verticalCenter
                spacing: theme.spacing.xs
                IconButton {
                    visible: row.reachable
                    width: 28; height: 28; iconSize: 14
                    code: "window"
                    onClicked: row.go()
                }
                IconButton {
                    width: 28; height: 28; iconSize: 14
                    code: "close"
                    onClicked: root.activity.hide(row.job.key)
                }
            }
        }
    }
}
