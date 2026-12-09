// A KWin script: after a panel of Eidos's lets go of the keyboard, hand it back
// to the window that had it, so typing goes on without a click. It does nothing
// when some other window already has the focus.
const ours = w => String(w.resourceClass).indexOf("quickshell") >= 0;
const now = workspace.activeWindow;
if (!now || ours(now) || (!now.normalWindow && !now.dialog)) {
    const left = workspace.stackingOrder.filter(w => (w.normalWindow || w.dialog) && !w.minimized && !ours(w)
        && (w.onAllDesktops || w.desktops.indexOf(workspace.currentDesktop) >= 0));
    if (left.length) workspace.activeWindow = left[left.length - 1];
}
