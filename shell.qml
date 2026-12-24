import QtQuick
import Quickshell
import "services"
import "modules/notch"

ShellRoot {
    Prefs { id: appPrefs }
    Notch { prefs: appPrefs }
}
