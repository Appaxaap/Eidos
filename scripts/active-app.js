// A KWin script: tells Eidos which app is in front. "" means none.
function report(window) {
    // Menus and panels, Eidos's own included, take the focus for a moment:
    // keep showing the app behind them.
    if (window && !window.desktopWindow
        && (String(window.resourceClass).indexOf("quickshell") >= 0 || (!window.normalWindow && !window.dialog))) return;
    const app = window && !window.desktopWindow ? String(window.desktopFileName || window.resourceClass) : "";
    callDBus("io.github.eidos.ActiveApp", "/ActiveApp", "io.github.eidos.ActiveApp", "Active", app);
}
workspace.windowActivated.connect(report);
report(workspace.activeWindow);
