// A KWin script: tells Eidos every window that is open, so the dock can show
// which apps are running. KWin does not speak wlr-foreign-toplevel-management,
// so Quickshell's own ToplevelManager is always empty here.
// The shell own surfaces (dock, notch, launcher) are quickshell windows with
// skipTaskbar set, so they are already filtered out below. Only the bare
// "quickshell" class is ours: the Eidos Settings window is "org.quickshell"
// and is a real window that belongs on the dock.
const ours = w => String(w.resourceClass) === "quickshell";
const appOf = w => String(w.desktopFileName || w.resourceClass || "");

function send() {
    const list = workspace.windowList()
        .filter(w => w.normalWindow && !w.skipTaskbar && !ours(w))
        .map(w => ({
            id: String(w.internalId),
            appId: appOf(w),
            title: String(w.caption),
            pid: w.pid,
            active: w === workspace.activeWindow,
            minimized: !!w.minimized,
            // Desktop membership, so the dock can ignore windows that live
            // on other virtual desktops and only test the visible ones.
            onCurrentDesktop: w.onAllDesktops
                || (w.desktops || []).some(d => d.x11DesktopNumber
                    === workspace.currentDesktop.x11DesktopNumber),
            // Geometry, so the dock can tell whether a window actually covers
            // it. The bounce only makes sense when the dock was hidden.
            x: Math.round(w.frameGeometry.x),
            y: Math.round(w.frameGeometry.y),
            width: Math.round(w.frameGeometry.width),
            height: Math.round(w.frameGeometry.height)
        }));
    callDBus("io.github.eidos.WindowList", "/WindowList", "io.github.eidos.WindowList",
             "Windows", JSON.stringify(list));
}

// Moving, resizing or maximising a window changes whether it covers the dock,
// so the geometry has to be re-sent. This KWin has no workspace-level
// move/resize signal, only the per-window frameGeometryChanged.
function watch(w) {
    if (!w || w.__eidosWatched) return;
    w.__eidosWatched = true;
    w.frameGeometryChanged.connect(send);
    w.minimizedChanged.connect(send);
    w.fullScreenChanged.connect(send);
    if (w.desktopsChanged) w.desktopsChanged.connect(send);
}

workspace.windowAdded.connect(w => { watch(w); send(); });
workspace.windowRemoved.connect(send);
workspace.windowActivated.connect(send);
workspace.currentDesktopChanged.connect(send);
workspace.windowList().forEach(watch);
send();
