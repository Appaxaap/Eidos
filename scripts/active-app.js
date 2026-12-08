// A KWin script: tells Eidos which app is in front and which windows it has open.
// "" means none.
let front = null;
const appOf = w => String(w.desktopFileName || w.resourceClass);
const ours = w => String(w.resourceClass).indexOf("quickshell") >= 0;
// Menus and panels, Eidos's own included, take the focus for a moment.
const passing = w => !w.desktopWindow && (ours(w) || (!w.normalWindow && !w.dialog));

function send(gone) {
    const app = front ? appOf(front) : "";
    const windows = !front ? [] : workspace.windowList()
        .filter(w => w !== gone && w.normalWindow && !w.skipTaskbar && appOf(w) === app)
        .map(w => ({ id: String(w.internalId), title: String(w.caption) }));
    callDBus("io.github.eidos.ActiveApp", "/ActiveApp", "io.github.eidos.ActiveApp", "Active",
             app, front ? String(front.internalId) : "", JSON.stringify(windows));
}
function report(window) {
    if (window && passing(window)) return;   // keep showing the app behind it
    front = window && !window.desktopWindow ? window : null;
    send();
}
function topmost(gone) {
    const left = workspace.stackingOrder.filter(w => w !== gone && w.normalWindow && !w.minimized && !ours(w)
        && (w.onAllDesktops || w.desktops.indexOf(workspace.currentDesktop) >= 0));
    return left.length ? left[left.length - 1] : null;
}
workspace.windowActivated.connect(report);
workspace.windowAdded.connect(w => { if (front && appOf(w) === appOf(front)) send(); });
// After a close KWin does not always say what is in front now: take the topmost.
workspace.windowRemoved.connect(gone => {
    if (gone === front) { front = null; report(topmost(gone)); if (!front) send(); }
    else if (front && appOf(gone) === appOf(front)) send(gone);
});
const now = workspace.activeWindow;
report(now && passing(now) ? topmost(null) : now);
