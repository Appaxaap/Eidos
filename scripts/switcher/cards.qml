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
                readonly property int cardWidth: 236
                // As many cards as fit; the rest scroll into view.
                readonly property int shown: Math.max(1, Math.min(list.count, Math.floor((tabBox.screenGeometry.width * 0.94 - 24) / cardWidth)))
                width: shown * cardWidth + 24
                height: 238
                radius: 28
                color: "#000000"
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
                            color: "#1c1c22"
                            border.width: 2
                            border.color: Kirigami.Theme.highlightColor
                        }
                    }
                    keyNavigationWraps: true
                    onCurrentIndexChanged: tabBox.currentIndex = currentIndex

                    delegate: Item {
                        id: card
                        width: panel.cardWidth
                        height: list.height
                        // "Page title — App" becomes the app and then the page.
                        readonly property var parts: String(model.caption).split(/ [—–-] /)
                        readonly property bool current: ListView.isCurrentItem

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 18
                            color: !card.current && mouse.containsMouse ? "#121216" : "transparent"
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
                                color: "#ffffff"
                                font.family: "Google Sans Flex"
                                font.pixelSize: 14
                                font.weight: Font.Medium
                            }
                            Text {
                                width: parent.width
                                text: card.parts.length > 1 ? card.parts.slice(0, -1).join(" - ") : model.minimized ? "Minimised" : ""
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: "#8b8b93"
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
