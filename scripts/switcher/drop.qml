// Eidos Alt+Tab: hangs from the top like the notch, with one large preview.
import QtQuick
import QtQuick.Shapes
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin
import org.kde.kirigami as Kirigami

KWin.TabBoxSwitcher {
    id: tabBox

    Instantiator {
        active: tabBox.visible
        delegate: PlasmaCore.Dialog {
            location: PlasmaCore.Types.Floating
            backgroundHints: PlasmaCore.Dialog.NoBackground
            visible: true
            flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
            x: tabBox.screenGeometry.x + (tabBox.screenGeometry.width - panel.width) / 2
            // The height of the bar it hangs under; the installer sets it.
            y: tabBox.screenGeometry.y + 0 /*TOP*/

            mainItem: Item {
                id: panel
                readonly property color bg: "#000000" /*BG*/
                readonly property bool light: bg.r * 0.299 + bg.g * 0.587 + bg.b * 0.114 > 0.5
                function lift(shade: color): color {
                    const way = light ? -1 : 1
                    return Qt.rgba(bg.r + way * shade.r, bg.g + way * shade.g, bg.b + way * shade.b, bg.a)
                }
                readonly property int flare: 18
                readonly property int corner: 28
                readonly property int step: 60
                readonly property int body: Math.max(620, Math.min(list.count * step + 56, tabBox.screenGeometry.width * 0.8))
                width: body + flare * 2
                height: 442
                NumberAnimation on opacity { from: 0; to: 1; duration: 110 }
                transform: Translate {
                    NumberAnimation on y { from: -28; to: 0; duration: 160; easing.type: Easing.OutCubic }
                }

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: -1
                        fillColor: panel.bg
                        startX: 0; startY: 0
                        PathQuad { x: panel.flare; y: panel.flare; controlX: panel.flare; controlY: 0 }
                        PathLine { x: panel.flare; y: panel.height - panel.corner }
                        PathQuad { x: panel.flare + panel.corner; y: panel.height; controlX: panel.flare; controlY: panel.height }
                        PathLine { x: panel.width - panel.flare - panel.corner; y: panel.height }
                        PathQuad { x: panel.width - panel.flare; y: panel.height - panel.corner; controlX: panel.width - panel.flare; controlY: panel.height }
                        PathLine { x: panel.width - panel.flare; y: panel.flare }
                        PathQuad { x: panel.width; y: 0; controlX: panel.width - panel.flare; controlY: 0 }
                        PathLine { x: 0; y: 0 }
                    }
                }

                // Every window's preview and title, stacked; only the chosen one shows.
                Repeater {
                    model: tabBox.model
                    Item {
                        anchors.fill: parent
                        opacity: index === tabBox.currentIndex ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                        readonly property var parts: String(model.caption).split(/ [—–-] /)
                        Item {
                            x: (panel.width - width) / 2
                            y: 18
                            width: 560
                            height: 280
                            KWin.WindowThumbnail {
                                anchors.fill: parent
                                wId: windowId
                            }
                        }
                        Text {
                            x: 48; y: 310; width: panel.width - 96
                            horizontalAlignment: Text.AlignHCenter
                            text: parts[parts.length - 1]
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: panel.light ? "#17171b" : "#ffffff"
                            font.family: "Google Sans Flex"
                            font.pixelSize: 17
                            font.weight: Font.Bold
                        }
                        Text {
                            x: 48; y: 334; width: panel.width - 96
                            horizontalAlignment: Text.AlignHCenter
                            text: parts.length > 1 ? parts.slice(0, -1).join(" - ") : model.minimized ? "Minimised" : ""
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: panel.lift("#8b8b93")
                            font.family: "Google Sans Flex"
                            font.pixelSize: 12
                        }
                    }
                }

                ListView {
                    id: list
                    x: (panel.width - width) / 2
                    y: 364
                    width: Math.min(count * panel.step, panel.body - 56)
                    height: 60
                    orientation: ListView.Horizontal
                    clip: true
                    focus: true
                    model: tabBox.model
                    currentIndex: tabBox.currentIndex
                    highlightMoveDuration: 140
                    highlightMoveVelocity: -1
                    highlight: Item {
                        Rectangle { anchors.fill: parent; anchors.margins: 2; radius: 18; color: panel.lift("#26262e") }
                    }
                    keyNavigationWraps: true
                    onCurrentIndexChanged: tabBox.currentIndex = currentIndex

                    delegate: Item {
                        id: entry
                        // The panel's colours, read once for everything in this entry.
                        readonly property var look: panel
                        width: panel.step
                        height: list.height
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 18
                            color: !parent.ListView.isCurrentItem && mouse.containsMouse ? entry.look.lift("#17171b") : "transparent"
                        }
                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: 44
                            height: 44
                            source: model.icon
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: tabBox.model.activate(index)
                        }

                        // Closes that window. Drawn by hand so no icon theme is needed.
                        Rectangle {
                            id: closer
                            visible: model.closeable && typeof tabBox.model.close !== "undefined" && (parent.ListView.isCurrentItem || mouse.containsMouse || closeMouse.containsMouse)
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.rightMargin: 4
                            anchors.topMargin: 4
                            width: 20
                            height: 20
                            radius: 10
                            color: closeMouse.containsMouse ? "#e5484d" : Qt.rgba(entry.look.bg.r, entry.look.bg.g, entry.look.bg.b, 0.85)
                            border.width: 1
                            border.color: entry.look.light ? "#33000000" : "#33ffffff"
                            Repeater {
                                model: 2
                                Rectangle {
                                    required property int index
                                    anchors.centerIn: parent
                                    width: 10
                                    height: 1.6
                                    radius: 1
                                    color: panel.light ? "#17171b" : "#ffffff"
                                    rotation: index === 0 ? 45 : -45
                                }
                            }
                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: tabBox.model.close(index)
                            }
                        }
                    }

                    Keys.onLeftPressed: decrementCurrentIndex()
                    Keys.onRightPressed: incrementCurrentIndex()
                }
            }

            // Left empty on purpose: otherwise a graphics reset can crash KWin.
            onSceneGraphError: () => {}
        }
    }
}
