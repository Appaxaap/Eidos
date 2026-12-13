import QtQuick
import org.kde.kwin
import "core.js" as T

// The KWin side of tiling. The layout and window handling live in tiling.js;
// this file gives it its shortcuts and a clock for the gliding movement.
Item {
    Component.onCompleted: {
        T.setReduced(KWin.readConfig("reduceMotion", false));
        T.init(Workspace);
        T.setClock(on => ticker.running = on);
        T.start();
    }

    Timer {
        id: ticker
        interval: 16
        repeat: true
        onTriggered: T.tick()
    }

    ShortcutHandler {
        name: "EidosTilingToggle"
        text: "Eidos: tile windows on this screen and desktop"
        sequence: "Meta+Alt+T"
        onActivated: T.toggle()
    }
    ShortcutHandler {
        name: "EidosTilingFloat"
        text: "Eidos: float or tile the window in front"
        sequence: "Meta+Alt+F"
        onActivated: T.floatFront()
    }
}
