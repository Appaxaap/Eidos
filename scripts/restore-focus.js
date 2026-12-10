// A KWin script: after a panel of Eidos's lets go of the keyboard, hand it back
// to the window that had it, so typing goes on without a click. It does nothing
// when some other window already has the focus.
// Eidos's bars and panels show up as untitled windows and are passed over; its
// real windows, such as Settings, have a title and count like any other app
// (skipping them sent the focus to the app behind and buried them).
const panel = w => String(w.resourceClass).indexOf("quickshell") >= 0 && !w.caption;
const now = workspace.activeWindow;
if (!now || panel(now) || (!now.normalWindow && !now.dialog)) {
    const left = workspace.stackingOrder.filter(w => (w.normalWindow || w.dialog) && !w.minimized && !panel(w)
        && (w.onAllDesktops || w.desktops.indexOf(workspace.currentDesktop) >= 0));
    if (left.length) workspace.activeWindow = left[left.length - 1];
}
