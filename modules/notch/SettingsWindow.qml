import QtQuick
import Quickshell
import "../../ui"
import "../../ui/components"

// Settings as an ordinary window: sections on the left, their options on the right.
FloatingWindow {
    id: window
    required property var prefs
    required property var notifications
    signal dismissed()
    readonly property bool focused: stage.Window.active
    property int page: 0

    title: "Eidos Settings"
    implicitWidth: 760
    implicitHeight: 520
    minimumSize: Qt.size(680, 480)
    color: theme.colors.notch
    onVisibleChanged: if (!visible) dismissed()

    Theme { id: theme }

    readonly property var sounds: [
        { file: "notification", label: "Lo-fi" },
        { file: "glass", label: "Glass" },
        { file: "pop", label: "Pop" },
        { file: "marimba", label: "Marimba" },
        { file: "chime", label: "Chime" }
    ]
    readonly property var shutters: [
        { file: "shutter", label: "Soft click" },
        { file: "camera", label: "Camera" },
        { file: "lofi-tape", label: "Lo-fi tape" },
        { file: "lofi-keys", label: "Lo-fi keys" },
        { file: "lofi-vinyl", label: "Lo-fi vinyl" },
        { file: "lofi-drop", label: "Lo-fi drop" }
    ]

    // needs: switches that must be on. style: only shown for that style.
    // offBar: hidden while the bar already shows the meters.
    readonly property var pages: [
        { title: "Look", icon: "brightness_6", about: "Choose how the top of your screen looks.", options: [
            { key: "barSpread", label: "Use the whole width of the bar", hint: "Off puts everything together in the middle", style: "bar" },
            { key: "corners", label: "Round screen corners", hint: "Makes the corners of the screen curved" },
            { key: "wallpaperAccent", label: "Match colours to your wallpaper", hint: "Off uses the colour set in KDE" },
            { key: "pinsAtSide", label: "Favourite apps beside the app menu", hint: "Off puts them above the list of apps" } ] },
        { title: "Show or hide", icon: "apps", about: "Pick what you want to see at the top.", options: [
            { key: "media", label: "Music and video player", hint: "Shows what is playing" },
            { key: "mediaTitle", label: "Name of the song or video", needs: ["media"] },
            { key: "mediaButtons", label: "Previous, play and next buttons", needs: ["media"] },
            { key: "clock", label: "Clock" },
            { key: "workspaces", label: "Desktop dots", hint: "One dot for each virtual desktop. Click to switch" },
            { key: "notifications", label: "Notifications", hint: "How many are waiting, and the list of them" },
            { key: "notificationsAside", label: "Notifications beside quick settings", hint: "Off puts them under the buttons", needs: ["notifications"] } ] },
        { title: "PC usage", icon: "monitoring", about: "See how busy your processor, memory and disk are.", options: [
            { key: "monitor", label: "Show PC usage", hint: "Off hides it everywhere" },
            { key: "monitorBar", label: "On the top bar", hint: "Always in view, so the menus leave it out", needs: ["monitor"], style: "bar" },
            { key: "monitorControls", label: "In quick settings", hint: "The panel with Wi-Fi and volume", offBar: true, needs: ["monitor"] },
            { key: "monitorLauncher", label: "In the app menu", offBar: true, needs: ["monitor"] },
            { key: "monitorAtBottom", label: "At the bottom of the app menu", offBar: true, hint: "Off puts it at the side", needs: ["monitor", "monitorLauncher"] } ] },
        { title: "Alt + Tab", icon: "keyboard", about: "What you see while switching windows with Alt + Tab.", options: [] },
        { title: "Overview", icon: "window", about: "What opens when you push the mouse into the top left corner of the screen.", options: [] },
        { title: "Lock screen", icon: "lock", about: "What you see while your screen is locked. A change shows the next time you lock.", options: [] },
        { title: "Screenshots", icon: "crop", about: "What opens when you press Print Screen or Windows + Shift + S.", soundKey: "shutterSound", options: [
            { key: "screenshotSound", label: "Play a sound when you capture", hint: "Click a sound below to choose it", eidosOnly: true } ] },
        { title: "Sounds", icon: "notifications", soundKey: "sound", about: "The sound a new notification makes.", options: [
            { key: "notificationSound", label: "Play a sound for notifications", hint: "Click a sound below to choose it" } ] },
        { title: "Mouse and windows", icon: "mouse", about: "How Eidos behaves with your mouse and windows.", options: [
            { key: "hoverOpen", label: "Open when the mouse rests on it", hint: "The clock and player open without a click" },
            { key: "reserveSpace", label: "Keep windows below the top", hint: "Big windows won't hide under it. Bar always does this" } ] },
        { title: "About", icon: "person", about: "", options: [] }
    ]
    readonly property string version: "0.1.0"
    readonly property string repository: "github.com/Appaxaap/eidos"
    // What the keyboard does, for the About page.
    readonly property var shortcuts: [
        ["Windows key", "App menu"], ["Windows + N", "Quick settings"], ["Windows + Shift + N", "These settings"],
        ["Windows + V", "Things you copied"], ["Windows + .", "Emoji"], ["Windows + X", "Shut down, restart, sleep"],
        ["Windows + Alt + 1 to 4", "Open a favourite app"], ["Print Screen", "Take a screenshot"]
    ]
    readonly property var current: pages[page]

    Item {
        id: stage
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: window.dismissed()
        Keys.onUpPressed: window.page = Math.max(0, window.page - 1)
        Keys.onDownPressed: window.page = Math.min(window.pages.length - 1, window.page + 1)

        Rectangle {
            id: sidebar
            width: 200
            height: parent.height
            color: theme.colors.card

            Column {
                x: theme.spacing.md
                y: theme.spacing.lg
                width: parent.width - theme.spacing.md * 2
                spacing: theme.spacing.xs

                StyledText {
                    leftPadding: theme.spacing.md
                    bottomPadding: theme.spacing.md
                    text: "Eidos"
                    color: theme.colors.primaryText
                    font.pixelSize: 20
                    font.weight: Font.Bold
                }
                Repeater {
                    model: window.pages
                    Rectangle {
                        id: tab
                        required property var modelData
                        required property int index
                        readonly property bool chosen: window.page === index
                        width: parent.width
                        height: 36
                        radius: height / 2
                        color: chosen ? theme.colors.accent : tabMouse.containsMouse ? theme.colors.notchHover : "transparent"
                        Glyph {
                            x: theme.spacing.md
                            anchors.verticalCenter: parent.verticalCenter
                            code: tab.modelData.icon
                            size: 15
                            color: tab.chosen ? theme.colors.background : theme.colors.primaryText
                        }
                        StyledText {
                            x: 40
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.title
                            color: tab.chosen ? theme.colors.background : theme.colors.primaryText
                            font.pixelSize: theme.typography.status
                            font.weight: Font.DemiBold
                        }
                        MouseArea { id: tabMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.page = tab.index }
                    }
                }
            }
        }

        Flickable {
            id: scroll
            anchors.left: sidebar.right
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentWidth: width
            contentHeight: content.height + theme.spacing.lg * 2

            Column {
                id: content
                x: 24
                y: theme.spacing.lg
                width: scroll.width - 48
                spacing: theme.spacing.md

                StyledText {
                    text: window.current.title
                    color: theme.colors.primaryText
                    font.pixelSize: 20
                    font.weight: Font.Bold
                }
                StyledText {
                    visible: text !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: window.current.about
                    color: theme.colors.secondaryText
                    font.pixelSize: theme.typography.status
                }

                // The three styles, each as a small picture of a screen.
                Row {
                    id: styles
                    visible: window.page === 0
                    width: parent.width
                    spacing: theme.spacing.md
                    Repeater {
                        model: [["notch", "Notch", "Stuck to the top"], ["island", "Island", "Floats below the top"], ["bar", "Bar", "A strip across the screen"]]
                        Column {
                            id: choice
                            required property var modelData
                            readonly property bool chosen: window.prefs.style === modelData[0]
                            width: (styles.width - styles.spacing * 2) / 3
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 88
                                radius: theme.radius.sm
                                color: choiceMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                border.width: 2
                                border.color: choice.chosen ? theme.colors.accent : "transparent"
                                // The top edge of the screen and what hangs from it.
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    radius: 4
                                    color: "#3a3a44"
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: choice.modelData[0] === "island" ? 5 : 0
                                        width: choice.modelData[0] === "bar" ? parent.width : parent.width * 0.4
                                        height: choice.modelData[0] === "bar" ? 9 : 12
                                        color: "black"
                                        topLeftRadius: choice.modelData[0] === "island" ? 6 : choice.modelData[0] === "bar" ? 4 : 0
                                        topRightRadius: topLeftRadius
                                        bottomLeftRadius: choice.modelData[0] === "bar" ? 0 : 6
                                        bottomRightRadius: bottomLeftRadius
                                    }
                                }
                                MouseArea { id: choiceMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.prefs.values.style = choice.modelData[0] }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: choice.modelData[1]
                                color: choice.chosen ? theme.colors.accent : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: choice.modelData[2]
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }
                }

                // What Alt+Tab looks like, each as a small picture.
                Row {
                    id: switchers
                    visible: window.current.title === "Alt + Tab"
                    width: parent.width
                    spacing: theme.spacing.md
                    Repeater {
                        model: [["cards", "Cards", "All windows side by side"], ["drop", "Drop down", "One big preview from the top"], ["kde", "KDE's own", "The one KDE came with"]]
                        Column {
                            id: switcher
                            required property var modelData
                            readonly property string kind: modelData[0]
                            readonly property bool chosen: window.prefs.values.altTab === kind
                            width: (switchers.width - switchers.spacing * 2) / 3
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 100
                                radius: theme.radius.sm
                                color: switcherMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                border.width: 2
                                border.color: switcher.chosen ? theme.colors.accent : "transparent"
                                Rectangle {
                                    id: screen
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    radius: 4
                                    color: "#3a3a44"
                                    // Cards: three previews in the middle.
                                    Rectangle {
                                        visible: switcher.kind === "cards"
                                        anchors.centerIn: parent
                                        width: parent.width - 16; height: 34; radius: 6
                                        color: "black"
                                        Row {
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Repeater { model: 3; Rectangle { required property int index; width: (screen.width - 36) / 3; height: 22; radius: 3; color: index === 1 ? theme.colors.accent : "#55555f" } }
                                        }
                                    }
                                    // Drop down: one big preview and icons, from the top.
                                    Rectangle {
                                        visible: switcher.kind === "drop"
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: parent.width * 0.6; height: parent.height - 14
                                        bottomLeftRadius: 8; bottomRightRadius: 8
                                        color: "black"
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 6; width: parent.width - 16; height: parent.height - 22; radius: 3; color: "#55555f" }
                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.bottom: parent.bottom; anchors.bottomMargin: 5
                                            spacing: 4
                                            Repeater { model: 4; Rectangle { required property int index; width: 7; height: 7; radius: 2; color: index === 1 ? theme.colors.accent : "#8b8b93" } }
                                        }
                                    }
                                    // KDE's own: the tall list down the side.
                                    Rectangle {
                                        visible: switcher.kind === "kde"
                                        width: parent.width * 0.28; height: parent.height
                                        radius: 4
                                        color: "black"
                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 4
                                            Repeater { model: 3; Rectangle { required property int index; width: screen.width * 0.28 - 10; height: 17; radius: 3; color: index === 0 ? theme.colors.accent : "#55555f" } }
                                        }
                                    }
                                }
                                MouseArea {
                                    id: switcherMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { window.prefs.values.altTab = switcher.kind; window.prefs.applySwitcher() }
                                }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: switcher.modelData[1]
                                color: switcher.chosen ? theme.colors.accent : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: switcher.modelData[2]
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }
                }

                // What the top left corner opens.
                Row {
                    id: overviews
                    visible: window.current.title === "Overview"
                    width: parent.width
                    spacing: theme.spacing.md
                    Repeater {
                        model: [["eidos", "Eidos", "Your desktops and windows drop down from the top"], ["kde", "KDE's own", "The one KDE came with"]]
                        Column {
                            id: overview
                            required property var modelData
                            readonly property bool eidos: modelData[0] === "eidos"
                            readonly property bool chosen: window.prefs.values.overview === modelData[0]
                            width: (overviews.width - overviews.spacing) / 2
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 100
                                radius: theme.radius.sm
                                color: overviewMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                border.width: 2
                                border.color: overview.chosen ? theme.colors.accent : "transparent"
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    radius: 4
                                    color: "#3a3a44"
                                    // Eidos: one panel from the top. KDE: spread over the whole screen.
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: overview.eidos ? parent.width * 0.75 : parent.width
                                        height: overview.eidos ? parent.height - 12 : parent.height
                                        radius: overview.eidos ? 0 : 4
                                        bottomLeftRadius: 8; bottomRightRadius: 8
                                        color: overview.eidos ? "black" : "#26262c"
                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 7
                                            spacing: 4
                                            Repeater { model: 4; Rectangle { required property int index; width: 20; height: 12; radius: 2; color: index === 0 ? theme.colors.accent : "#55555f" } }
                                        }
                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 28
                                            spacing: overview.eidos ? 5 : 9
                                            Repeater { model: 3; Rectangle { required property int index; width: overview.eidos ? 28 : 40; height: overview.eidos || index !== 1 ? 22 : 30; radius: 2; color: "#83838C" } }
                                        }
                                    }
                                }
                                MouseArea {
                                    id: overviewMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { window.prefs.values.overview = overview.modelData[0]; window.prefs.applyOverview() }
                                }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: overview.modelData[1]
                                color: overview.chosen ? theme.colors.accent : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: overview.modelData[2]
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }
                }

                // The two lock screen designs.
                Row {
                    id: locks
                    visible: window.current.title === "Lock screen"
                    width: parent.width
                    spacing: theme.spacing.md
                    Repeater {
                        model: [["island", "Island", "A big clock. Your password types into the island"], ["classic", "Classic", "Your picture between the hours and minutes"]]
                        Column {
                            id: lock
                            required property var modelData
                            readonly property bool island: modelData[0] === "island"
                            readonly property bool chosen: window.prefs.values.lockScreen === modelData[0]
                            width: (locks.width - locks.spacing) / 2
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 124
                                radius: theme.radius.sm
                                color: lockMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                border.width: 2
                                border.color: lock.chosen ? theme.colors.accent : "transparent"
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    radius: 4
                                    color: "#3a3a44"
                                    // Island: the pill at the top, the time large under it.
                                    Item {
                                        visible: lock.island
                                        anchors.fill: parent
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 7; width: 46; height: 14; radius: 7
                                            color: "black"
                                            Row {
                                                anchors.centerIn: parent
                                                spacing: 3
                                                Repeater { model: 4; Rectangle { width: 5; height: 5; radius: 3; color: "white" } }
                                            }
                                        }
                                        StyledText { anchors.horizontalCenter: parent.horizontalCenter; y: 28; text: "09:41"; color: "white"; font.pixelSize: 44; font.weight: Font.Black }
                                    }
                                    // Classic: hours, picture, minutes, then the password.
                                    Item {
                                        visible: !lock.island
                                        anchors.fill: parent
                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 12
                                            spacing: 8
                                            StyledText { text: "09"; color: "white"; font.pixelSize: 44; font.weight: Font.Light }
                                            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 34; height: 34; radius: 17; color: theme.colors.accent }
                                            StyledText { text: "41"; color: "white"; font.pixelSize: 44; font.weight: Font.Light }
                                        }
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 76; width: 80; height: 13; radius: 7; color: "black" }
                                    }
                                }
                                MouseArea {
                                    id: lockMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { window.prefs.values.lockScreen = lock.modelData[0]; window.prefs.applyLockScreen() }
                                }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: lock.modelData[1]
                                color: lock.chosen ? theme.colors.accent : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: lock.modelData[2]
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }
                }

                // Which screenshot tool the keys open.
                Row {
                    id: tools
                    visible: window.current.title === "Screenshots"
                    width: parent.width
                    spacing: theme.spacing.md
                    Repeater {
                        model: [["eidos", "Eidos", "Drag, then copy, save or edit"], ["kde", "KDE's own", "Spectacle, the one KDE came with"]]
                        Column {
                            id: tool
                            required property var modelData
                            readonly property bool chosen: window.prefs.values.screenshotTool === modelData[0]
                            width: (tools.width - tools.spacing) / 2
                            spacing: 6
                            Rectangle {
                                width: parent.width
                                height: 100
                                radius: theme.radius.sm
                                color: toolMouse.containsMouse ? theme.colors.notchHover : theme.colors.notchRaised
                                border.width: 2
                                border.color: tool.chosen ? theme.colors.accent : "transparent"
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    radius: 4
                                    color: "#3a3a44"
                                    // Eidos: a selection with its buttons under it.
                                    Item {
                                        visible: tool.modelData[0] === "eidos"
                                        anchors.fill: parent
                                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 14; width: parent.width * 0.5; height: 42; color: "#55555f"; border.width: 2; border.color: theme.colors.accent }
                                        Rectangle { x: parent.width * 0.75 - width; y: 61; width: 54; height: 12; radius: 6; color: "black" }
                                    }
                                    // Spectacle: its own window, buttons down the side.
                                    Rectangle {
                                        visible: tool.modelData[0] === "kde"
                                        anchors.centerIn: parent
                                        width: parent.width * 0.7
                                        height: parent.height - 18
                                        radius: 3
                                        color: "black"
                                        Rectangle { x: 5; y: 5; width: parent.width * 0.6; height: parent.height - 10; color: "#55555f" }
                                        Column {
                                            anchors.right: parent.right; anchors.rightMargin: 5
                                            y: 7
                                            spacing: 5
                                            Repeater { model: 4; Rectangle { width: 30; height: 7; radius: 3; color: "#83838C" } }
                                        }
                                    }
                                }
                                MouseArea { id: toolMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: window.prefs.values.screenshotTool = tool.modelData[0] }
                            }
                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: tool.modelData[1]
                                color: tool.chosen ? theme.colors.accent : theme.colors.primaryText
                                font.pixelSize: theme.typography.status
                                font.weight: Font.DemiBold
                            }
                            StyledText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: tool.modelData[2]
                                color: theme.colors.secondaryText
                                font.pixelSize: theme.typography.caption
                            }
                        }
                    }
                }

                Rectangle {
                    visible: window.current.options.length > 0
                    width: parent.width
                    height: rows.height + theme.spacing.xs * 2
                    radius: theme.radius.sm
                    color: theme.colors.card

                    Column {
                        id: rows
                        x: theme.spacing.xs
                        y: theme.spacing.xs
                        width: parent.width - theme.spacing.xs * 2
                        Repeater {
                            model: window.current.options
                            Rectangle {
                                id: option
                                required property var modelData
                                width: rows.width
                                height: 48
                                visible: (!modelData.style || window.prefs.style === modelData.style) && !(modelData.offBar && window.prefs.monitorOnBar)
                                enabled: (modelData.needs || []).every(key => window.prefs.values[key]) && !(modelData.eidosOnly && window.prefs.values.screenshotTool === "kde")
                                opacity: enabled ? 1 : 0.4
                                radius: theme.radius.sm
                                color: mouse.containsMouse ? theme.colors.notchRaised : "transparent"
                                function flip() { window.prefs.values[modelData.key] = !window.prefs.values[modelData.key] }
                                MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: option.flip() }
                                Column {
                                    x: theme.spacing.md
                                    anchors.verticalCenter: parent.verticalCenter
                                    StyledText {
                                        text: option.modelData.label
                                        color: theme.colors.primaryText
                                        font.pixelSize: theme.typography.body
                                    }
                                    StyledText {
                                        visible: !!option.modelData.hint
                                        text: option.modelData.hint || ""
                                        color: theme.colors.secondaryText
                                        font.pixelSize: theme.typography.caption
                                    }
                                }
                                Toggle {
                                    anchors.right: parent.right; anchors.rightMargin: theme.spacing.md
                                    anchors.verticalCenter: parent.verticalCenter
                                    checked: window.prefs.values[option.modelData.key]
                                    onToggled: option.flip()
                                }
                            }
                        }
                    }
                }

                // About: what this is, the keys, and who made the parts.
                Column {
                    id: about
                    visible: window.current.title === "About"
                    width: parent.width
                    spacing: theme.spacing.md

                    component Card: Rectangle {
                        default property alias content: inner.data
                        width: about.width
                        height: inner.height + theme.spacing.md * 2
                        radius: theme.radius.sm
                        color: theme.colors.card
                        Column { id: inner; x: theme.spacing.md; y: theme.spacing.md; width: parent.width - x * 2; spacing: theme.spacing.xs }
                    }
                    component Line: Item {
                        property string name
                        property string value
                        property color tint: theme.colors.secondaryText
                        width: parent.width
                        height: 22
                        StyledText { anchors.verticalCenter: parent.verticalCenter; text: parent.name; color: theme.colors.primaryText; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
                        StyledText { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; text: parent.value; color: parent.tint; font.pixelSize: theme.typography.status }
                    }
                    component Heading: StyledText { color: theme.colors.accent; font.pixelSize: theme.typography.caption; font.weight: Font.Bold; bottomPadding: 2 }

                    Card {
                        StyledText { text: "Eidos"; color: theme.colors.primaryText; font.pixelSize: 28; font.weight: Font.Bold }
                        StyledText { text: "Your desktop, given form."; color: theme.colors.accent; font.pixelSize: theme.typography.status; font.weight: Font.DemiBold }
                        StyledText { width: parent.width; wrapMode: Text.Wrap; bottomPadding: theme.spacing.xs; text: "Eidos is a customizable desktop shell built around a unified, floating interface for status, apps, and system controls."; color: theme.colors.secondaryText; font.pixelSize: theme.typography.status }
                        Line { name: "Version"; value: window.version }
                        Line { name: "Made by"; value: "Appaxaap" }
                        Line {
                            name: "GitHub"
                            value: window.repository
                            tint: theme.colors.accent
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Qt.openUrlExternally("https://" + window.repository) }
                        }
                        Line { name: "The name"; value: "Greek for form or shape" }
                    }
                    Card {
                        Heading { text: "Keyboard shortcuts" }
                        Repeater {
                            model: window.shortcuts
                            Line { required property var modelData; name: modelData[0]; value: modelData[1] }
                        }
                    }
                    Card {
                        Heading { text: "Built with" }
                        Line { name: "Quickshell"; value: "Runs Eidos" }
                        Line { name: "Material Symbols"; value: "Google, Apache 2.0" }
                        Line { name: "Google Sans Flex font"; value: "Open Font License" }
                    }
                }

                // Click a name to use it; the play button only previews.
                Rectangle {
                    visible: !!window.current.soundKey
                    enabled: !(window.current.soundKey === "shutterSound" && window.prefs.values.screenshotTool === "kde")
                    opacity: enabled ? 1 : 0.4
                    width: parent.width
                    height: soundRows.height + theme.spacing.xs * 2
                    radius: theme.radius.sm
                    color: theme.colors.card

                    Column {
                        id: soundRows
                        x: theme.spacing.xs
                        y: theme.spacing.xs
                        width: parent.width - theme.spacing.xs * 2
                        Repeater {
                            model: window.current.soundKey === "shutterSound" ? window.shutters : window.sounds
                            Rectangle {
                                id: sound
                                required property var modelData
                                readonly property bool chosen: window.prefs.values[window.current.soundKey] === modelData.file
                                width: soundRows.width
                                height: 40
                                radius: theme.radius.sm
                                color: soundMouse.containsMouse ? theme.colors.notchRaised : "transparent"
                                MouseArea {
                                    id: soundMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { window.prefs.values[window.current.soundKey] = sound.modelData.file; window.notifications.playSound(sound.modelData.file) }
                                }
                                StyledText {
                                    x: theme.spacing.md
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: sound.modelData.label
                                    color: sound.chosen ? theme.colors.accent : theme.colors.primaryText
                                    font.pixelSize: theme.typography.body
                                    font.weight: sound.chosen ? Font.DemiBold : Font.Normal
                                }
                                Glyph {
                                    anchors.right: preview.left; anchors.rightMargin: theme.spacing.md
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: sound.chosen
                                    code: "check"
                                    size: 18
                                    color: theme.colors.accent
                                }
                                IconButton {
                                    id: preview
                                    anchors.right: parent.right; anchors.rightMargin: theme.spacing.sm
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitWidth: 30; implicitHeight: 30
                                    iconSize: 16
                                    code: "play_arrow"
                                    onClicked: window.notifications.playSound(sound.modelData.file)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
