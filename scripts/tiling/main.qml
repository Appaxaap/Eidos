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
        T.setNotify(json => { report.arguments = [json]; report.call() });
        T.start();
    }

    // Tells Eidos where the gap between two tiled windows is, for its resize pill.
    DBusCall {
        id: report
        service: "io.github.eidos.Tiling"
        path: "/Tiling"
        dbusInterface: "io.github.eidos.Tiling"
        method: "Splits"
    }

    Timer { interval: 1000; running: true; repeat: true; onTriggered: T.beat() }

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
    // Eidos writes "screen|ratio" to kwinrc, reloads it, then triggers this.
    ShortcutHandler {
        name: "EidosTilingResize"
        text: "Eidos: move the split between two tiled windows"
        onActivated: T.resize(KWin.readConfig("resize", ""))
    }
    ShortcutHandler {
        name: "EidosTilingFloat"
        text: "Eidos: float or tile the window in front"
        sequence: "Meta+Alt+F"
        onActivated: T.floatFront()
    }
}
