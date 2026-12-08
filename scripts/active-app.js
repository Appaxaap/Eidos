// A KWin script: tells Eidos which app and window are in front. "" means none.
let shown = "";
function report(window) {
    // Menus and panels, Eidos's own included, take the focus for a moment:
    // keep showing the app behind them.
    if (window && !window.desktopWindow
        && (String(window.resourceClass).indexOf("quickshell") >= 0 || (!window.normalWindow && !window.dialog))) return;
    const real = window && !window.desktopWindow;
    const app = real ? String(window.desktopFileName || window.resourceClass) : "";
    shown = real ? String(window.internalId) : "";
    callDBus("io.github.eidos.ActiveApp", "/ActiveApp", "io.github.eidos.ActiveApp", "Active",
             app, shown);
}
workspace.windowActivated.connect(report);
// After a close KWin does not always say what is in front now: take the topmost.
workspace.windowRemoved.connect(gone => {
    if (String(gone.internalId) !== shown) return;
    const left = workspace.stackingOrder.filter(w => w !== gone && w.normalWindow && !w.minimized
        && String(w.resourceClass).indexOf("quickshell") < 0
        && (w.onAllDesktops || w.desktops.indexOf(workspace.currentDesktop) >= 0));
    report(left.length ? left[left.length - 1] : null);
});
report(workspace.activeWindow);
