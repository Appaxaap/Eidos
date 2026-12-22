import org.kde.plasma.networkmanagement as PlasmaNM

PlasmaNM.Handler {
    readonly property PlasmaNM.WirelessStatus status: PlasmaNM.WirelessStatus {}
    readonly property string ssid: status.hotspotSSID
}
