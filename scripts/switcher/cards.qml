// Eidos Alt+Tab: live previews of every window side by side.
import QtQuick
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
            y: tabBox.screenGeometry.y + (tabBox.screenGeometry.height - panel.height) / 2

            mainItem: Rectangle {
                id: panel
                readonly property color bg: "#000000" /*BG*/
                readonly property bool light: bg.r * 0.299 + bg.g * 0.587 + bg.b * 0.114 > 0.5
                function lift(shade: color): color {
                    const way = light ? -1 : 1
                    return Qt.rgba(bg.r + way * shade.r, bg.g + way * shade.g, bg.b + way * shade.b, bg.a)
                }
                readonly property int cardWidth: 236
                // As many cards as fit; the rest scroll into view.
                readonly property int shown: Math.max(1, Math.min(list.count, Math.floor((tabBox.screenGeometry.width * 0.94 - 24) / cardWidth)))
                width: shown * cardWidth + 24
                height: 238
                radius: 28
                color: bg
                NumberAnimation on opacity { from: 0; to: 1; duration: 110 }
                NumberAnimation on scale { from: 0.96; to: 1; duration: 140; easing.type: Easing.OutCubic }

                ListView {
                    id: list
                    x: 12
                    y: 12
                    width: panel.shown * panel.cardWidth
                    height: panel.height - 24
                    orientation: ListView.Horizontal
                    clip: true
                    focus: true
                    model: tabBox.model
                    currentIndex: tabBox.currentIndex
                    highlightMoveDuration: 140
                    highlightMoveVelocity: -1
                    highlight: Item {
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 18
                            color: panel.lift("#1c1c22")
                            border.width: 2
                            border.color: Kirigami.Theme.highlightColor
                        }
                    }
                    keyNavigationWraps: true
                    onCurrentIndexChanged: tabBox.currentIndex = currentIndex

                    delegate: Item {
                        id: card
                        // The panel's colours, read once for everything in this card.
                        readonly property var look: panel
                        width: panel.cardWidth
                        height: list.height
                        // "Page title — App" becomes the app and then the page.
                        readonly property var parts: String(model.caption).split(/ [—–-] /)
                        readonly property bool current: ListView.isCurrentItem

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 18
                            color: !card.current && mouse.containsMouse ? card.look.lift("#121216") : "transparent"
                        }
                        Item {
                            x: 14
                            y: 14
                            width: parent.width - 28
                            height: 132
                            KWin.WindowThumbnail {
                                anchors.fill: parent
                                wId: windowId
                            }
                        }
                        Kirigami.Icon {
                            x: 16
                            y: 162
                            width: 32
                            height: 32
                            source: model.icon
                        }
                        Column {
                            x: 56
                            y: 162
                            width: parent.width - 70
                            Text {
                                width: parent.width
                                text: card.parts[card.parts.length - 1]
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: card.look.light ? "#17171b" : "#ffffff"
                                font.family: "Google Sans Flex"
                                font.pixelSize: 14
                                font.weight: Font.Medium
                            }
                            Text {
                                width: parent.width
                                text: card.parts.length > 1 ? card.parts.slice(0, -1).join(" - ") : model.minimized ? "Minimised" : ""
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: card.look.lift("#8b8b93")
                                font.family: "Google Sans Flex"
                                font.pixelSize: 12
                            }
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
                            visible: model.closeable && typeof tabBox.model.close !== "undefined" && (card.current || mouse.containsMouse || closeMouse.containsMouse)
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.rightMargin: 10
                            anchors.topMargin: 10
                            width: 26
                            height: 26
                            radius: 13
                            color: closeMouse.containsMouse ? "#e5484d" : Qt.rgba(card.look.bg.r, card.look.bg.g, card.look.bg.b, 0.85)
                            border.width: 1
                            border.color: card.look.light ? "#33000000" : "#33ffffff"
                            Repeater {
                                model: 2
                                Rectangle {
                                    required property int index
                                    anchors.centerIn: parent
                                    width: 13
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
