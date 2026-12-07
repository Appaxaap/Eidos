import QtQuick
import org.kde.kirigami as Kirigami

// An icon, addressed by name, from the icons folder beside this file.
Kirigami.Icon {
    id: root
    property string code
    property int size: 18

    color: "#CDD3F0"
    width: Math.round(size * 1.1)
    height: width
    implicitWidth: width
    implicitHeight: width
    roundToIconSize: false
    isMask: true
    source: code === "" ? "" : Qt.resolvedUrl("icons/" + code + ".svg")
}
