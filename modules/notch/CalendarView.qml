pragma ComponentBehavior: Bound

import QtQuick
import "../../ui"
import "../../ui/components"

// The month, and beside it the chosen day hour by hour.
Row {
    id: root
    required property var prefs
    required property var meetings   // services/Meetings
    signal dismissed()
    property date now: new Date()
    property int offset: 0
    readonly property date month: new Date(now.getFullYear(), now.getMonth() + offset, 1)
    property var picked: null        // the day clicked, or null for today
    property string opened: ""       // the event shown in full
    readonly property bool agenda: prefs.agenda
    // Numbers, so the list is only made again when the day changes, not with every tick.
    readonly property double dayStart: midnight(picked || now, 0)
    readonly property double dayEnd: midnight(picked || now, 1)
    readonly property var dayEvents: agenda ? meetings.between(dayStart, dayEnd) : []
    onDayStartChanged: { opened = ""; list.contentY = 0; settle.restart() }
    spacing: theme.spacing.lg
    Theme { id: theme; host: root }

    function reset() { offset = 0; picked = null; opened = "" }
    // Day shown in grid cell `index`; weeks start on Monday.
    function day(index) {
        const lead = (month.getDay() + 6) % 7
        return new Date(month.getFullYear(), month.getMonth(), 1 - lead + index)
    }
    function midnight(date, later) { return new Date(date.getFullYear(), date.getMonth(), date.getDate() + later).getTime() / 1000 }
    function pick(date) {
        picked = date
        offset = (date.getFullYear() - now.getFullYear()) * 12 + date.getMonth() - now.getMonth()
    }
    function time(seconds) { return Qt.formatTime(new Date(seconds * 1000), prefs.timeFormat) }
    // Two lines for the left of an event; one that runs past midnight only shows the end that is on this day.
    function hours(event) {
        const before = event.start < dayStart, after = event.end > dayEnd
        if (event.allDay || (before && after)) return ["All day", ""]
        if (before) return ["Until", time(event.end)]
        return [time(event.start), after ? "" : time(event.end)]
    }

    Column {
        id: sheet
        width: 304
        spacing: theme.spacing.sm
        Item {
            width: parent.width
            height: 32
            IconButton { code: "arrow_back"; onClicked: root.offset-- }
            StyledText {
                anchors.centerIn: parent
                text: Qt.formatDate(root.month, "MMMM yyyy")
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body
                font.weight: Font.Bold
                MouseArea { anchors.fill: parent; onClicked: root.reset() }
            }
            IconButton { anchors.right: parent.right; code: "arrow_forward"; onClicked: root.offset++ }
        }
        Row {
            Repeater {
                model: ["M", "T", "W", "T", "F", "S", "S"]
                StyledText {
                    required property string modelData
                    width: sheet.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.label
                    font.weight: Font.Bold
                }
            }
        }
        Grid {
            columns: 7
            Repeater {
                model: 42
                Item {
                    id: cell
                    required property int index
                    readonly property date date: root.day(index)
                    readonly property bool today: date.toDateString() === root.now.toDateString()
                    readonly property bool inMonth: date.getMonth() === root.month.getMonth()
                    readonly property bool chosen: root.agenda && root.midnight(date, 0) === root.dayStart
                    readonly property int marks: !root.prefs.calendarLinked || !root.prefs.values.calendarDots ? 0
                        : Math.min(3, root.meetings.between(root.midnight(date, 0), root.midnight(date, 1)).length)
                    width: sheet.width / 7
                    height: 33
                    Rise { target: cell; order: Math.floor(cell.index / 7); distance: 6 }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 30; height: 30; radius: 15
                        color: cell.today ? theme.colors.accent : cell.chosen || cellMouse.containsMouse ? theme.colors.notchHover : "transparent"
                        border.width: cell.chosen && !cell.today ? 1.5 : 0
                        border.color: theme.colors.accent
                        Behavior on color { ColorAnimation { duration: theme.animation.fast } }
                    }
                    StyledText {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: cell.marks > 0 ? -2 : 0
                        text: cell.date.getDate()
                        color: cell.today ? theme.colors.background : cell.inMonth ? theme.colors.primaryText : theme.colors.secondaryText
                        font.pixelSize: theme.typography.caption
                        font.weight: cell.today ? Font.Bold : Font.Medium
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 23
                        spacing: 2
                        opacity: cell.inMonth ? 1 : 0.5
                        Repeater {
                            model: cell.marks
                            Rectangle { width: 4; height: 4; radius: 2; color: cell.today ? theme.colors.background : theme.colors.accent }
                        }
                    }
                    MouseArea {
                        id: cellMouse
                        anchors.fill: parent
                        enabled: root.agenda
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pick(cell.date)
                    }
                }
            }
        }
    }

    Rectangle { visible: root.agenda; width: 1; height: sheet.height; color: theme.colors.border }
    Column {
        visible: root.agenda
        width: 400
        height: sheet.height
        spacing: theme.spacing.sm
        Item {
            width: parent.width
            height: 32
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: Qt.formatDate(new Date(root.dayStart * 1000), "dddd, d MMMM")
                color: theme.colors.primaryText
                font.pixelSize: theme.typography.body
                font.weight: Font.Bold
            }
            StyledText {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                readonly property int count: root.dayEvents.length
                text: count === 0 ? "" : count + (count === 1 ? " event" : " events")
                color: theme.colors.secondaryText
                font.pixelSize: theme.typography.caption
            }
        }
        Flickable {
            id: list
            width: parent.width
            height: parent.height - y
            contentHeight: rows.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // Today opens at the event that is on, or the next one, once the rows have their places.
            readonly property bool filled: root.dayEvents.length > 0
            onFilledChanged: settle.restart()
            function toNow() {
                const clock = root.now.getTime() / 1000
                if (clock < root.dayStart || clock >= root.dayEnd) return
                const row = events.itemAt(root.dayEvents.findIndex(e => !e.allDay && e.end > clock))
                if (row) glide.to = Math.max(0, Math.min(row.y, contentHeight - height))
                if (row) glide.restart()
            }
            Timer { id: settle; interval: 60; running: true; onTriggered: list.toNow() }
            NumberAnimation { id: glide; target: list; property: "contentY"; duration: Motion.reduced ? 0 : theme.animation.slow; easing.type: Easing.OutCubic }
            onMovementStarted: glide.stop()

            // A thin bar at the edge, only when there is more to scroll to.
            Rectangle {
                id: scrollBar
                visible: list.contentHeight > list.height
                x: list.width - width
                y: list.contentY + list.visibleArea.yPosition * list.height
                width: 3
                height: Math.max(16, list.visibleArea.heightRatio * list.height)
                radius: 1.5
                color: theme.colors.secondaryText
                opacity: list.moving ? 0.8 : 0.4
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }
            Column {
                visible: !list.filled
                width: list.width
                y: (list.height - height) / 2
                spacing: theme.spacing.sm
                Glyph { anchors.horizontalCenter: parent.horizontalCenter; code: "calendar_month"; size: 24; color: theme.colors.secondaryText }
                StyledText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.meetings.read ? "Nothing planned" : root.meetings.problem || "Looking…"
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.caption
                }
            }
            // An event that grew past the bottom is moved up, but never past its own top.
            function reveal(row) { contentY = Math.max(contentY, Math.min(row.y, row.y + row.height - height)) }

            Column {
                id: rows
                width: list.width - (scrollBar.visible ? 9 : 0)
                spacing: theme.spacing.xs
                Repeater {
                    id: events
                    model: root.dayEvents.length
                    Rectangle {
                        id: row
                        required property int index
                        // Looked up by place, so the rows stay put when the calendar is read again.
                        readonly property var event: root.dayEvents[index] ?? ({ title: "", start: 0, end: 0, allDay: false, link: "", page: "", place: "", people: "", notes: "" })
                        readonly property var times: root.hours(event)
                        readonly property double clock: root.now.getTime() / 1000
                        readonly property bool past: event.end <= clock
                        readonly property bool running: !event.allDay && event.start <= clock && !past
                        readonly property bool full: root.opened === root.meetings.key(event)
                        readonly property bool bare: event.place === "" && event.people === "" && event.notes === ""
                        readonly property bool more: !bare || full || title.truncated
                        readonly property bool webPage: event.page !== "" && event.page !== event.link
                        width: rows.width
                        height: details.height + theme.spacing.sm * 2
                        onHeightChanged: if (full) list.reveal(row)
                        radius: 12
                        color: rowMouse.containsMouse && more ? theme.colors.notchHover : theme.colors.notchRaised
                        opacity: past ? 0.55 : 1

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: row.more
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.opened = row.full ? "" : root.meetings.key(row.event)
                        }
                        Column {
                            x: theme.spacing.sm + 2
                            y: theme.spacing.sm
                            StyledText { text: row.times[0]; color: row.running ? theme.colors.accent : theme.colors.primaryText; font.pixelSize: theme.typography.caption; font.weight: Font.DemiBold }
                            StyledText { text: row.times[1]; color: theme.colors.secondaryText; font.pixelSize: theme.typography.label }
                        }
                        Rectangle {
                            x: 68
                            y: theme.spacing.sm
                            width: 3
                            height: details.height
                            radius: 1.5
                            color: theme.colors.accent
                        }
                        Column {
                            id: details
                            x: 80
                            y: theme.spacing.sm
                            width: parent.width - x - theme.spacing.sm - (actions.width > 0 ? actions.width + theme.spacing.sm : 0)
                            spacing: 2
                            StyledText {
                                id: title
                                width: parent.width
                                text: row.event.title
                                elide: Text.ElideRight
                                wrapMode: Text.Wrap
                                maximumLineCount: row.full ? 4 : 1
                                color: theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            Detail { code: "location_on"; text: row.event.place; full: row.full }
                            Detail { code: "person"; text: row.event.people; full: row.full }
                            Detail { code: "notes"; text: row.event.notes; full: row.full }
                            // Keeps room for both times beside a bare title.
                            Item { visible: row.bare && title.lineCount < 2; width: 1; height: 12 }
                        }
                        Row {
                            id: actions
                            anchors.right: parent.right
                            anchors.rightMargin: theme.spacing.sm
                            y: theme.spacing.sm
                            spacing: theme.spacing.xs + 2
                            Rectangle {
                                visible: row.event.link !== "" && !row.past
                                width: joinText.implicitWidth + 20
                                height: 26
                                radius: 13
                                color: theme.colors.accent
                                scale: joinMouse.pressed ? theme.animation.pressScale : joinMouse.containsMouse ? theme.animation.hoverScale : 1
                                Behavior on scale { NumberAnimation { duration: theme.animation.hover; easing.type: Easing.OutBack } }
                                StyledText { id: joinText; anchors.centerIn: parent; text: "Join"; color: theme.colors.background; font.pixelSize: theme.typography.caption; font.weight: Font.Bold }
                                MouseArea { id: joinMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { root.meetings.open(row.event.link); root.dismissed() } }
                            }
                            // The event's own page in the browser.
                            IconButton {
                                visible: row.webPage
                                width: 26; height: 26; iconSize: 13
                                code: "calendar_month"
                                border.width: 1
                                border.color: theme.colors.outlineVariant
                                onClicked: { root.meetings.open(row.event.page); root.dismissed() }
                            }
                        }
                    }
                }
            }
        }
    }

    // One line about an event, or all of it once the event is clicked.
    component Detail: Item {
        id: detail
        required property string code
        required property string text
        required property bool full
        visible: text !== ""
        width: parent.width
        height: words.height
        Glyph { y: 1; code: detail.code; size: 10; color: theme.colors.secondaryText }
        StyledText {
            id: words
            x: 17
            width: parent.width - x
            text: detail.full ? detail.text : detail.text.replace(/\n/g, " ")
            elide: Text.ElideRight
            wrapMode: Text.Wrap
            maximumLineCount: detail.full ? 12 : 1
            color: theme.colors.secondaryText
            font.pixelSize: theme.typography.label
        }
    }
}
