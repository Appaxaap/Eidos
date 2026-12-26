import QtQuick

// Laid over the bar, notch or island: a click with Ctrl, Shift or Alt held opens
// what is chosen for it (Settings > Keyboard shortcuts). Every other click goes
// through to what lies under it, as if this were not here.
MouseArea {
    id: root
    required property var prefs
    property string page: ""
    signal asked(string page, real x)
    function chosen(modifiers: int): string {
        if (modifiers & Qt.MetaModifier) return ""
        const held = (modifiers & Qt.ControlModifier ? "Ctrl" : "") + (modifiers & Qt.ShiftModifier ? "Shift" : "") + (modifiers & Qt.AltModifier ? "Alt" : "")
        return held === "" || held === "CtrlShiftAlt" ? "" : String(prefs.values["click" + held] || "")
    }
    acceptedButtons: Qt.LeftButton
    onPressed: event => {
        page = chosen(event.modifiers)
        event.accepted = page !== ""
    }
    onClicked: event => asked(page, event.x)
}
