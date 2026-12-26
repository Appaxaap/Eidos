import QtQuick
import Quickshell
import Quickshell.Widgets
import ".."

// The notification's picture, else its app's icon, else a bell.
ClippingRectangle {
    id: root
    required property var notification
    Theme { id: theme; host: root }
    implicitWidth: 40
    implicitHeight: 40
    radius: width * 0.3
    color: theme.colors.notchRaised

    // Pictures from this computer only: a web address would be fetched, telling
    // the sender when and where the notification was seen.
    function local(source) { return /^(\/|file:|image:)/.test(source) ? source : "" }
    function resolve(name) {
        if (!name) return ""
        return name.startsWith("/") || name.includes(":") ? local(name) : Quickshell.iconPath(name, true)
    }
    readonly property string picture: notification ? local(notification.image) : ""
    readonly property string appIcon: {
        if (!notification) return ""
        const entry = DesktopEntries.heuristicLookup(notification.desktopEntry || notification.appName)
        return resolve(notification.appIcon) || resolve(entry ? entry.icon : "")
    }

    Glyph { anchors.centerIn: parent; visible: image.status !== Image.Ready; code: "notifications"; size: root.width * 0.45 }
    Image {
        id: image
        anchors.fill: parent
        anchors.margins: root.picture ? 0 : root.width * 0.15
        source: root.picture || root.appIcon
        sourceSize: Qt.size(96, 96)
        fillMode: Image.PreserveAspectCrop
        // Theme icons load on this thread: KDE's icon loader is not thread safe
        // and crashes when another thread uses it at the same time.
        asynchronous: !String(source).startsWith("image://icon")
    }
}
