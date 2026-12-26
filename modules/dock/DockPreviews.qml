pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import "../../ui"
import "../../ui/components"

// Window previews for one dock icon: a card per open window with a picture,
// its title and a close button. Clicking a card brings that window up.
// Pictures are still frames from scripts/window-thumb.py, named after the
// window id in thumbDir; `ready` maps each id to the stamp of its newest one.
Rectangle {
    id: root

    property var windows: []
    property string appName: ""
    property string iconSource: ""
    property string thumbDir: ""
    property var ready: ({})    // window id -> stamp of its finished picture
    property bool shown: false
    property int maxColumns: 5

    readonly property bool hovered: hover.hovered

    signal activated(string id)
    signal closeRequested(string id)

    Theme { id: theme }

    readonly property int cardWidth: 216
    readonly property int thumbHeight: 122

    implicitWidth: cards.width + theme.spacing.md * 2
    implicitHeight: header.height + cards.height + theme.spacing.md * 2 + theme.spacing.xs
    width: implicitWidth
    height: implicitHeight

    radius: theme.radius.lg
    color: theme.colors.notch

    // Same entrance as the folder popup.
    opacity: shown ? 1 : 0
    visible: opacity > 0
    scale: shown ? 1 : 0.94
    transformOrigin: Item.Bottom
    Behavior on opacity { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: theme.animation.fast; easing.type: Easing.OutCubic } }

    HoverHandler { id: hover }

    // The cards' own list, updated in place by window id. Handing the
    // Repeater each new `windows` array would rebuild every card (and reload
    // every picture) on any window change, which shows as a stutter.
    ListModel { id: cardModel }
    function syncCards() {
        const list = root.windows || []
        const ids = list.map(w => String(w.id))
        for (let i = cardModel.count - 1; i >= 0; i--)
            if (ids.indexOf(cardModel.get(i).wid) < 0) cardModel.remove(i)
        for (let i = 0; i < list.length; i++) {
            const wid = ids[i]
            const title = String(list[i].title || "")
            let at = -1
            for (let j = 0; j < cardModel.count; j++)
                if (cardModel.get(j).wid === wid) { at = j; break }
            if (at < 0) {
                cardModel.insert(Math.min(i, cardModel.count), { wid: wid, wtitle: title })
                continue
            }
            if (at !== i) cardModel.move(at, i, 1)
            if (cardModel.get(i).wtitle !== title) cardModel.setProperty(i, "wtitle", title)
        }
    }
    onWindowsChanged: syncCards()
    Component.onCompleted: syncCards()

    StyledText {
        id: header
        x: theme.spacing.md + 4
        y: theme.spacing.md
        width: root.width - x * 2
        text: root.appName
        elide: Text.ElideRight
        color: theme.colors.secondaryText
        font.pixelSize: theme.typography.label
        font.weight: Font.DemiBold
        font.letterSpacing: 0.4
    }

    Grid {
        id: cards
        x: theme.spacing.md
        y: header.y + header.height + theme.spacing.xs
        columns: Math.max(1, Math.min(cardModel.count, root.maxColumns))
        spacing: theme.spacing.sm

        Repeater {
            model: cardModel

            delegate: Rectangle {
                id: card

                required property string wid
                required property string wtitle

                width: root.cardWidth
                height: thumb.y + root.thumbHeight + 8
                radius: theme.radius.md
                color: cardMouse.containsMouse || closeMouse.containsMouse
                    ? theme.colors.notchRaised : "transparent"

                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activated(card.wid)
                }

                StyledText {
                    id: title
                    x: 10
                    y: 8
                    width: card.width - x - closeBtn.width - 12
                    text: card.wtitle.length > 0 ? card.wtitle : root.appName
                    elide: Text.ElideRight
                    color: theme.colors.primaryText
                    font.pixelSize: theme.typography.caption
                }

                Rectangle {
                    id: closeBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    y: 4
                    width: 24
                    height: 24
                    radius: 12
                    color: closeMouse.containsMouse ? theme.colors.error : theme.colors.notchRaised
                    opacity: cardMouse.containsMouse || closeMouse.containsMouse ? 1 : 0.55
                    Glyph {
                        anchors.centerIn: parent
                        code: "close"
                        size: 14
                        color: theme.colors.primaryText
                    }
                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.closeRequested(card.wid)
                    }
                }

                Item {
                    id: thumb
                    x: 8
                    y: title.y + Math.max(title.height, closeBtn.height) + 6
                    width: card.width - 16
                    height: root.thumbHeight

                    // The newest finished picture for this window. Each one gets
                    // a new ?stamp, so caching never shows a stale frame.
                    readonly property var stamp: root.ready[card.wid]
                    readonly property string latest: root.thumbDir.length > 0 && stamp !== undefined
                        ? "file://" + root.thumbDir + "/"
                            + card.wid.replace(/[{}]/g, "") + ".png?" + stamp
                        : ""

                    // Loads each new picture out of sight; the visible one
                    // only switches once it is ready, so a refresh never
                    // blinks blank or shows the icon in between.
                    Image {
                        id: incoming
                        visible: false
                        asynchronous: true
                        cache: true
                        source: thumb.latest
                        onStatusChanged: if (status === Image.Ready) picture.source = source
                    }
                    Image {
                        id: picture
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectFit
                        cache: true
                        smooth: true
                        mipmap: true
                    }

                    // The app icon only if no picture has come at all after a
                    // short wait (KWin could not capture the window), never as
                    // a flash before the picture.
                    property bool waited: false
                    Timer {
                        interval: 700
                        running: root.shown && picture.status !== Image.Ready
                        onTriggered: thumb.waited = true
                    }
                    IconImage {
                        anchors.centerIn: parent
                        visible: thumb.waited && picture.status !== Image.Ready
                        implicitSize: 48
                        source: root.iconSource
                    }
                }
            }
        }
    }
}
