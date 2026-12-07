import QtQuick
import org.kde.plasma.private.battery

Row {
    visible: battery.hasInternalBatteries
    spacing: 4

    BatteryControlModel { id: battery }

    Glyph {
        anchors.verticalCenter: parent.verticalCenter
        size: 18
        code: battery.pluggedIn ? "battery_charging" : "battery_full"
        color: battery.percent <= 15 && !battery.pluggedIn ? "#F7768E" : "#99FFFFFF"
    }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: battery.percent + "%"
        color: "#99FFFFFF"
        font { family: "Noto Sans"; pixelSize: 15 }
    }
}
