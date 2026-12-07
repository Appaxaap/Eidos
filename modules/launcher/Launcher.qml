import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Wayland
import Quickshell.WindowManager
import "../../ui"
import "../../ui/components"

PanelWindow {
    id: root
    property bool open: false
    property string feedbackMode: "idle"
    property real displayedVolume: 0
    property bool displayedMuted: false
    property real displayedBrightness: 0
    property int selectedIndex: 0
    property string currentTime: ""
    property string currentDate: ""
    readonly property int idleWidth: 128
    readonly property var workspaceProjection: root.screen ? WindowManager.screenProjection(root.screen) : null
    readonly property var workspaces: root.workspaceProjection ? root.workspaceProjection.windowsets : []
    readonly property var results: calculatorResult ? [calculatorResult] : appModel.filteredApplications
    property var calculatorResult: null
    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    visible: true
    color: "transparent"
    implicitWidth: 1
    implicitHeight: root.open ? island.implicitHeight : 44

    exclusionMode: ExclusionMode.Normal
    // Only the app bar reserves screen space; contextual cards float below it.
    exclusiveZone: 44
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors.top: true
    anchors.left: true
    anchors.right: true
    margins.top: 0
    margins.left: 0
    margins.right: 0

    Theme { id: theme }
    ApplicationModel { id: appModel }
    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.currentTime = Qt.formatTime(new Date(), "h:mm AP")
            root.currentDate = Qt.formatDate(new Date(), "ddd, MMM d")
        }
    }
    Timer {
        id: volumeTimer
        interval: 1000
        repeat: false
        onTriggered: root.feedbackMode = "idle"
    }

    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property real audioVolume: audioSink && audioSink.audio ? Math.max(0, Math.min(1, audioSink.audio.volume)) : 0
    readonly property bool audioMuted: audioSink && audioSink.audio ? audioSink.audio.muted : false
    readonly property var mediaPlayer: Mpris.players && Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    readonly property string mediaTitle: root.mediaPlayer && root.mediaPlayer.trackTitle ? root.mediaPlayer.trackTitle : "No media"

    property real brightnessMaximum: 0
    property real brightnessValue: 0
    property string brightnessDevicePath: ""
    property bool brightnessInitialized: false

    Process {
        id: brightnessProbe
        command: ["brightnessctl", "-m", "-c", "backlight"]
        running: true
        stdout: StdioCollector { id: brightnessProbeOutput }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) return
            const fields = String(brightnessProbeOutput.text || "").trim().split(",")
            if (fields.length < 5 || !fields[0]) return
            root.brightnessDevicePath = "/sys/class/backlight/" + fields[0]
            root.brightnessMaximum = Number(fields[4])
            if (!isFinite(root.brightnessMaximum) || root.brightnessMaximum <= 0)
                root.brightnessDevicePath = ""
        }
    }

    FileView {
        id: brightnessFile
        path: root.brightnessDevicePath ? root.brightnessDevicePath + "/brightness" : ""
        preload: true
        printErrors: false
        onLoaded: root.updateBrightness()
        onFileChanged: root.updateBrightness()
    }

    Process {
        id: brightnessEvents
        command: ["inotifywait", "-m", "-e", "modify", root.brightnessDevicePath + "/brightness"]
        running: root.brightnessDevicePath.length > 0
        stdout: StdioCollector {
            waitForEnd: false
            onDataChanged: brightnessFile.reload()
        }
    }

    Connections {
        target: root.audioSink && root.audioSink.audio ? root.audioSink.audio : null
        function onVolumesChanged() { root.showVolumeState() }
        function onMutedChanged() { root.showVolumeState() }
    }
    Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() { root.showVolumeState() }
    }

    IpcHandler {
        target: "launcher"

        function openCalculator(): void {
            root.open = true
            search.text = ""
            search.forceActiveFocus()
        }
    }

    // PipeWire changes made by KDE's volume keys do not emit the audio-node
    // signal on every backend. This is an event subscription, not polling;
    // the displayed value still comes from the native Pipewire object above.
    Process {
        id: audioEvents
        command: ["pw-cli", "subscribe"]
        running: true
        stdout: StdioCollector {
            waitForEnd: false
            onDataChanged: root.showVolumeState()
        }
    }
    CalculatorService {
        id: calculator
        onCompleted: value => {
            if (root.isCalculatorQuery(search.text) && value.length > 0)
                root.calculatorResult = { result: value, expression: search.text }
        }
    }
    Timer {
        id: calculatorDebounce
        interval: 150
        repeat: false
        onTriggered: {
            if (root.isCalculatorQuery(search.text)) calculator.calculate(search.text)
        }
    }

    function launch(index) {
        const app = results[index]
        if (!app) return
        if (calculatorResult) { root.copyResult(); return }
        app.execute()
        root.open = false
    }
    function showVolumeState() {
        if (root.open) return
        root.displayedVolume = root.audioVolume
        root.displayedMuted = root.audioMuted
        root.feedbackMode = "volume"
        volumeTimer.restart()
    }
    function updateBrightness() {
        if (!root.brightnessDevicePath || root.brightnessMaximum <= 0) return
        const value = Number(brightnessFile.text())
        if (!isFinite(value)) return
        const normalized = Math.max(0, Math.min(1, value / root.brightnessMaximum))
        const changed = root.brightnessInitialized && Math.abs(normalized - root.brightnessValue) > 0.0001
        root.brightnessValue = normalized
        root.displayedBrightness = normalized
        root.brightnessInitialized = true
        if (changed) root.showBrightnessState()
    }
    function showBrightnessState() {
        if (root.open) return
        root.displayedBrightness = root.brightnessValue
        root.feedbackMode = "brightness"
        volumeTimer.restart()
    }
    function copyResult() {
        if (calculatorResult)
            Quickshell.clipboardText = calculatorResult.result
    }
    function isCalculatorQuery(value) {
        return /[+*\/=^%()]|\b(sqrt|sin|cos|tan|log|ln)\b|\b\d+\s+(of|in)\s+\w+/i.test(value.trim())
    }
    function moveSelection(delta) {
        if (results.length === 0) { selectedIndex = 0; return }
        selectedIndex = (selectedIndex + delta + results.length) % results.length
    }
    onOpenChanged: {
        selectedIndex = 0
        if (open) {
            feedbackMode = "idle"
            volumeTimer.stop()
            search.forceActiveFocus()
        } else {
            calculatorResult = null
        }
    }
    onResultsChanged: selectedIndex = Math.min(selectedIndex, Math.max(0, results.length - 1))

    Item {
        id: island
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        width: root.width
        height: launcherSurface.implicitHeight
        scale: 1
        opacity: 1
        y: 0
        Behavior on scale { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: theme.animation.normal } }
        Behavior on y { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }

        FloatingSurface {
            id: launcherSurface
            width: parent.width
            height: implicitHeight
            implicitHeight: root.open ? searchArea.height + resultsColumn.height + theme.spacing.lg * 2 + theme.spacing.sm : 44
            cornerRadius: 0
            surfaceOpacity: 0.96
            surfaceColor: theme.colors.surface
            borderColor: theme.colors.surface
            clip: false
            elevationColor: "#00000000"
            Behavior on width { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }

            Item {
                id: idleContent
                anchors.fill: parent
                visible: !root.open && root.feedbackMode === "idle"

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: theme.spacing.md
                    anchors.verticalCenter: parent.verticalCenter
                    text: "AITHER"
                    color: theme.colors.primaryText
                    font.pixelSize: theme.typography.caption
                    font.weight: Font.DemiBold
                }

                FloatingSurface {
                    id: workspaceContainer
                    anchors.left: parent.left
                    anchors.leftMargin: theme.spacing.sm
                    anchors.verticalCenter: parent.verticalCenter
                    width: workspaceRow.implicitWidth + theme.spacing.sm * 2
                    height: 32
                    visible: root.workspaces.length > 0
                    cornerRadius: theme.radius.xl
                    surfaceColor: theme.colors.surfaceContainer
                    borderColor: theme.colors.outlineVariant
                    elevationColor: theme.elevation.e1

                    Row {
                        id: workspaceRow
                        anchors.centerIn: parent
                        spacing: theme.spacing.xs
                        Repeater {
                            model: root.workspaces
                            delegate: Rectangle {
                                width: modelData.active ? 30 : 22
                                height: 22
                                radius: modelData.active ? theme.radius.md : height / 2
                                color: modelData.active ? theme.colors.accent : "transparent"
                                border.width: modelData.active ? 0 : 1
                                border.color: theme.colors.outlineVariant
                                Behavior on width {
                                    SpringAnimation { spring: theme.animation.expressiveSpring; damping: theme.animation.expressiveDamping }
                                }
                                Behavior on radius { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.name || (index + 1)
                                    color: modelData.active ? theme.colors.background : theme.colors.secondaryText
                                    font.pixelSize: theme.typography.label
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: modelData.canActivate
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: modelData.activate()
                                }
                            }
                        }
                    }
                }

                Row {
                    id: statusCluster
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: theme.spacing.xs

                    FloatingSurface {
                        width: 220
                        height: 32
                        cornerRadius: theme.radius.pill
                        surfaceColor: theme.colors.primaryContainer
                        borderColor: theme.colors.primaryContainer
                        elevationColor: theme.elevation.e1
                        Row {
                            id: musicRow
                            width: parent.width - theme.spacing.md * 2
                            height: 24
                            anchors.centerIn: parent
                            spacing: theme.spacing.xs
                            Rectangle {
                                width: 20; height: 20
                                radius: width / 2
                                color: theme.colors.accent
                                Text {
                                    anchors.fill: parent
                                    text: "♫"
                                    color: theme.colors.background
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }
                            }
                            Text {
                                id: musicLabel
                                text: root.mediaTitle
                                color: theme.colors.primaryContainerText
                                font.pixelSize: theme.typography.caption
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                width: parent.width - 20 - theme.spacing.xs - 24 - theme.spacing.xs
                                maximumLineCount: 1
                            }
                            Rectangle {
                                id: playbackButton
                                width: 24; height: 24
                                radius: width / 2
                                color: playbackMouse.containsMouse ? theme.colors.outlineVariant : theme.colors.surfaceContainerHigh
                                visible: root.mediaPlayer && root.mediaPlayer.canTogglePlaying
                                border.width: 1
                                border.color: theme.colors.outlineVariant
                                Behavior on color { ColorAnimation { duration: theme.animation.fast } }
                                Text {
                                    anchors.centerIn: parent
                                    text: root.mediaPlayer && root.mediaPlayer.isPlaying ? "❚❚" : "▶"
                                    color: theme.colors.primaryText
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                }
                                MouseArea {
                                    id: playbackMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.mediaPlayer.togglePlaying()
                                }
                            }
                        }
                    }

                    FloatingSurface {
                        width: dateText.implicitWidth + theme.spacing.md * 2
                        height: 32
                        cornerRadius: theme.radius.lg
                        surfaceColor: theme.colors.surfaceContainerHigh
                        borderColor: theme.colors.outlineVariant
                        elevationColor: theme.elevation.e1
                        Text {
                            id: dateText
                            anchors.centerIn: parent
                            text: root.currentDate
                            color: theme.colors.secondaryContainerText
                            font.pixelSize: theme.typography.caption
                            font.weight: Font.DemiBold
                        }
                    }

                    FloatingSurface {
                        width: timeText.implicitWidth + theme.spacing.md * 2
                        height: 32
                        cornerRadius: theme.radius.pill
                        surfaceColor: theme.colors.accent
                        borderColor: theme.colors.accent
                        elevationColor: theme.elevation.e1
                        Text {
                            id: timeText
                            anchors.centerIn: parent
                            text: root.currentTime
                            color: theme.colors.background
                            font.pixelSize: theme.typography.status
                            font.weight: Font.Bold
                        }
                    }
                }

                Row {
                    id: appbarIndicators
                    anchors.right: parent.right
                    anchors.rightMargin: theme.spacing.sm
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: theme.spacing.xs

                    FloatingSurface {
                        width: 32; height: 32
                        cornerRadius: theme.radius.pill
                        surfaceColor: theme.colors.surfaceContainerHigh
                        borderColor: theme.colors.outlineVariant
                        elevationColor: theme.elevation.e1
                        Image {
                            width: 17; height: 17
                            anchors.centerIn: parent
                            source: Quickshell.iconPath("notifications", "dialog-information")
                            fillMode: Image.PreserveAspectFit
                        }
                    }

                    FloatingSurface {
                        width: 34; height: 32
                        cornerRadius: theme.radius.md
                        surfaceColor: theme.colors.secondaryContainer
                        borderColor: theme.colors.outlineVariant
                        elevationColor: theme.elevation.e1
                        Image {
                            width: 18; height: 18
                            anchors.centerIn: parent
                            source: Quickshell.iconPath("network-wireless", "network-wired")
                            fillMode: Image.PreserveAspectFit
                        }
                    }

                    FloatingSurface {
                        width: 34; height: 32
                        cornerRadius: theme.radius.sm
                        surfaceColor: theme.colors.surfaceContainerHigh
                        borderColor: theme.colors.outlineVariant
                        elevationColor: theme.elevation.e1
                        Text {
                            anchors.centerIn: parent
                            text: "▰"
                            color: theme.colors.secondaryText
                            font.pixelSize: theme.typography.label
                        }
                    }

                }
            }

            Row {
                id: volumeContent
                width: Math.min(320, parent.width - theme.spacing.xl * 2)
                height: parent.height
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.leftMargin: theme.spacing.lg
                anchors.rightMargin: theme.spacing.lg
                spacing: theme.spacing.md
                visible: !root.open && root.feedbackMode === "volume"
                opacity: visible ? 1 : 0
                scale: visible ? 1 : 0.96
                Behavior on opacity { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }

                Item {
                    width: 36
                    height: 36
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle { x: 5; y: 13; width: 10; height: 11; radius: 1; color: theme.colors.accent }
                    Canvas {
                        id: speakerCanvas
                        anchors.fill: parent
                        onPaint: {
                            const ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            ctx.strokeStyle = theme.colors.primaryText
                            ctx.lineWidth = 3
                            ctx.lineCap = "round"
                            if (!root.displayedMuted && root.displayedVolume > 0) {
                                ctx.strokeStyle = theme.colors.accent
                                ctx.beginPath(); ctx.arc(10, 18, 9, -0.75, 0.75); ctx.stroke()
                                if (root.displayedVolume > 0.35) {
                                    ctx.beginPath(); ctx.arc(10, 18, 14, -0.65, 0.65); ctx.stroke()
                                }
                            }
                        }
                        Connections { target: root; function onDisplayedVolumeChanged() { speakerCanvas.requestPaint() } function onDisplayedMutedChanged() { speakerCanvas.requestPaint() } }
                    }
                }

                Rectangle {
                    id: volumeTrack
                    width: parent.width - 36 - theme.spacing.md - volumePercentage.width - theme.spacing.md
                    height: 10
                    anchors.verticalCenter: parent.verticalCenter
                    radius: height / 2
                    color: theme.colors.background
                    clip: true
                    Rectangle {
                        width: volumeTrack.width * root.displayedVolume
                        height: parent.height
                        radius: parent.radius
                        color: theme.colors.accent
                        Behavior on width { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
                    }
                }

                Text {
                    id: volumePercentage
                    width: 42
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(root.displayedVolume * 100) + "%"
                    color: theme.colors.primaryText
                    font.pixelSize: theme.typography.status
                    font.weight: Font.Medium
                    horizontalAlignment: Text.AlignRight
                }
            }

            FloatingSurface {
                id: brightnessSurface
                width: Math.min(320, parent.width - theme.spacing.xl * 2)
                height: 52
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                visible: !root.open && root.feedbackMode === "brightness"
                opacity: visible ? 1 : 0
                scale: visible ? 1 : 0.96
                cornerRadius: 0
                surfaceColor: theme.colors.surface
                elevationColor: theme.elevation.e3
                Behavior on opacity { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }

                Row {
                    id: brightnessContent
                    anchors.fill: parent
                    anchors.leftMargin: theme.spacing.sm
                    anchors.rightMargin: theme.spacing.sm
                    spacing: theme.spacing.sm

                    Image {
                        width: 20
                        height: 20
                        anchors.verticalCenter: parent.verticalCenter
                        source: Quickshell.iconPath("display-brightness", "brightness-high")
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }

                    Rectangle {
                        id: brightnessTrack
                        width: parent.width - 20 - theme.spacing.sm - brightnessPercentage.width - theme.spacing.sm
                        height: 6
                        anchors.verticalCenter: parent.verticalCenter
                        radius: height / 2
                        color: theme.colors.background
                        clip: true
                        Rectangle {
                            width: brightnessTrack.width * root.displayedBrightness
                            height: parent.height
                            radius: parent.radius
                            color: theme.colors.accent
                            Behavior on width { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
                        }
                    }

                    Text {
                        id: brightnessPercentage
                        width: 42
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(root.displayedBrightness * 100) + "%"
                        color: theme.colors.primaryText
                        font.pixelSize: theme.typography.status
                        font.weight: Font.Medium
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }

            Column {
                anchors.fill: parent
                visible: root.open
                anchors.margins: theme.spacing.md
                spacing: theme.spacing.sm
                Rectangle {
                    id: searchArea
                    width: parent.width
                    height: 52
                    radius: theme.radius.md
                    color: theme.colors.background
                    border.width: 1
                    border.color: theme.colors.border
                    TextInput {
                        id: search
                        anchors.fill: parent
                        anchors.leftMargin: theme.spacing.lg
                        anchors.rightMargin: theme.spacing.lg
                        verticalAlignment: TextInput.AlignVCenter
                        color: theme.colors.primaryText

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Search..."
                            color: theme.colors.secondaryText
                            font: search.font
                            visible: search.text.length === 0
                        }
                        font.pixelSize: theme.typography.bodyLarge
                        font.weight: Font.Medium
                        focus: root.open
                        onTextChanged: {
                            appModel.query = text
                            root.selectedIndex = 0
                            root.calculatorResult = null
                            calculatorDebounce.restart()
                        }
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Down) { root.moveSelection(1); event.accepted = true }
                            else if (event.key === Qt.Key_Up) { root.moveSelection(-1); event.accepted = true }
                            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { root.launch(root.selectedIndex); event.accepted = true }
                            else if (event.key === Qt.Key_Escape) { root.open = false; event.accepted = true }
                        }
                    }
                }
                Rectangle { width: parent.width; height: 1; color: theme.colors.border }
                ListView {
                    id: resultsColumn
                    width: parent.width
                    height: Math.min(360, Math.max(root.calculatorResult ? 112 : 60, contentHeight))
                    clip: true
                    spacing: theme.spacing.xs
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.results
                    currentIndex: root.selectedIndex
                    highlightFollowsCurrentItem: true
                    highlightMoveDuration: theme.animation.selection
                    highlightMoveVelocity: -1
                    highlight: Rectangle {
                        width: resultsColumn.width
                        height: root.calculatorResult ? 112 : 60
                        radius: theme.radius.md
                        color: theme.colors.elevatedSurface
                        opacity: root.results.length > 0 ? 1 : 0
                        Rectangle { width: 2; height: parent.height - theme.spacing.md; anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; radius: 1; color: theme.colors.accent }
                    }
                    delegate: Loader {
                        width: resultsColumn.width
                        height: root.calculatorResult ? 112 : 60
                        sourceComponent: root.calculatorResult ? calculatorDelegate : applicationDelegate
                        property bool selected: ListView.isCurrentItem
                        property var entry: modelData
                        onLoaded: { item.selected = selected; item.hovered.connect(() => root.selectedIndex = index); item.activated.connect(() => root.launch(index)) }
                        onSelectedChanged: if (item) item.selected = selected
                        Behavior on y { SpringAnimation { spring: 2; damping: theme.animation.springDamping; velocity: theme.animation.springVelocity } }
                    }
                    Component {
                        id: applicationDelegate
                        ApplicationItem {
                            application: entry
                            selected: false
                        }
                    }
                    Component {
                        id: calculatorDelegate
                        CalculatorItem {
                            expression: root.calculatorResult.expression
                            result: root.calculatorResult.result
                            selected: false
                        }
                    }
                    Text {
                        anchors.fill: parent
                        text: "No applications found"
                        visible: root.results.length === 0
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: theme.colors.secondaryText
                        font.pixelSize: theme.typography.body
                    }
                    Behavior on height { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
                }
            }
        }
    }
}
