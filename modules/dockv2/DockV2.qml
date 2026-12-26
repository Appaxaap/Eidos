pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Shapes
import "../notch"
import "../dock"
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"
import "../../ui"
import "../../ui/components"

// TODO(v2-gaps, flagged per request):
//  1. DockTile signal handler names (hovered/unhovered/activated/newWindow/
//     menuRequested/dragMoved/dragFinished) were reconstructed from the v1
//     wiring. If the runtime log says "Cannot assign to non-existent
//     property", rename the handlers to match DockTile.qml.
//  2. menuFor app-branch head (icon/resetIcon/rename entries) reconstructed
//     from the launcher-branch pattern; the original head was truncated.
//  3. Folders open the DockFolder grid popup (v1 parity). Opening a folder
//     as a mini LauncherView with search-at-bottom inside this panel needs
//     a folder-filter on LauncherView and is not wired yet.
//  4. The engine switch lives only in prefs ("dockEngine": "v1"|"v2");
//     the Settings card for it is not added yet.

Scope {
    id: root

    required property var prefs
    // The app launcher while it is open, typed so its members can be checked.
    readonly property LauncherView launcherView: viewLoader.item as LauncherView

    // Dock V2 — one surface for every mode. The layer is swapped live
    // between Bottom and Overlay instead of cloning the dock onto a second
    // surface. The app menu opens as a panel morphing out of the same
    // surface: short docks widen the background to the launcher width, long
    // docks neck the launcher into the plate with notch shoulders. The
    // launcher, folders, overrides and pinned items all come from the same
    // prefs lists the top-bar launcher uses, so the two stay in sync.

    readonly property var toplevels: dockModel.toplevels
    Monitors { id: monitors; prefs: root.prefs }
    DockModel { id: dockModel; prefs: root.prefs }
    SystemStats { id: sysStats; prefs: root.prefs }
    Theme { id: theme }

    // ---- state ---------------------------------------------------------
    property bool raised: false
    property bool plateFading: false
    property bool collapsing: false
    property bool grace: false
    property bool plateHovered: false
    // Separators are not app tiles, so they never set hoveredKey. This keeps
    // auto mode from treating the pointer on a separator as off the dock.
    property int sepHoverCount: 0
    readonly property bool sepHovered: root.sepHoverCount > 0

    // ---- window previews ----------------------------------------------
    // Hovering an app with open windows shows a card per window above its
    // icon. The cards live on their own Overlay window (previewWindow), so
    // they never change the dock surface's layer or animations.
    readonly property bool previewsEnabled: prefs.values.dockWindowPreviews !== false
    property var previewItem: null
    property var previewPending: null
    property bool previewOpen: false
    property int previewStamp: 0
    // Window id -> stamp of its last finished picture. Cards only load
    // pictures listed here, so they never ask for a file still being written.
    property var previewReady: ({})
    property real previewAnchorX: 0
    property real previewAnchorY: 0
    readonly property string previewDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/eidos-dock-previews"
    readonly property var previewWindows: root.previewItem
        ? (dockModel.windowsFor(root.previewItem.appId) || []) : []
    readonly property bool previewHovered: previewPanel.hovered
    readonly property bool previewShown: root.previewOpen && root.previewsEnabled
        && root.previewWindows.length > 0
        && (root.visibility !== "auto" || root.raised)
        && !root.menuOpen && !root.folderOpen && !root.launcherOpen
    readonly property real hoverX: rowHover.hovered ? rowHover.point.position.x : -1.0
    readonly property real hoverY: rowHover.hovered ? rowHover.point.position.y : -1.0
    property string hoveredKey: ""
    property string hoveredName: ""
    property real hoveredCenter: 0
    property real hoveredTileX: 0
    property real hoveredTileY: 0
    property var menuItem: null
    property var menuItems: []
    property bool menuOpen: false
    property real menuX: 0
    property real menuY: 0
    property real menuAnchorX: 0
    property real menuAnchorY: 0
    property var folderItem: null
    property bool folderOpen: false
    property real folderX: 0
    property real folderY: 0
    property int dropIndex: -1
    property string followEdge: "bottom"
    property var peekedIds: []
    property bool launcherOpen: false
    // p68: true while the launcher panel morphs out. Holds the panel and
    // its Loader mounted so the width/height Behaviors can paint the
    // exit; cleared by closeFinishTimer.
    property bool launcherClosing: false
    // p69: LazyPage progress (0 away, 1 in place), copied from the top-bar
    // launcher page. Driven by launcherOpen so the fade/scale run on every
    // open path and on the close collapse.
    property real settle: root.launcherOpen ? 1 : 0
    // p70: LazyPage's settle animation, verbatim (LazyPage.qml open/close).
    Behavior on settle {
        SequentialAnimation {
            PauseAnimation { duration: root.launcherOpen && !Motion.reduced ? 70 : 0 }
            NumberAnimation {
                duration: Motion.reduced ? theme.animation.normal
                    : root.launcherOpen ? theme.animation.emphasized + 60 : theme.animation.fast
                easing.type: !root.launcherOpen ? Easing.InCubic
                    : Motion.reduced ? Easing.OutQuad : Easing.OutBack
                easing.overshoot: 0.8
            }
        }
    }
    property var plateRect: Qt.rect(0, 0, 0, 0)
    // Analytic full-footprint rect for the overlap test: computed only
    // from content length, thickness, surface size and edge margin, never
    // from live plate geometry, so covered can never feed back into
    // itself and no capture timing can invert the read.
    readonly property var overlapRect: {
        const len = plate ? plate.fullLength : 0
        const thick = root.plateThickness
        const margin = root.background === "notch" ? 0 : 8
        // Analytic resting rect from the screen, never from the live
        // surface: the layer swap recreates the surface, so surface width
        // and height dip to 0 mid-dodge and would feed the dip straight
        // back into overlapRaw (the strobe this rect exists to prevent).
        const sw = root.targetScreen ? root.targetScreen.width : 0
        const sh = root.targetScreen ? root.targetScreen.height : 0
        if (root.vertical) {
            const y = (sh - len) / 2
            return root.dockEdge === "right"
                ? Qt.rect(sw - thick - margin, y, thick, len)
                : Qt.rect(margin, y, thick, len)
        }
        return Qt.rect((sw - len) / 2,
            sh - thick - margin, len, thick)
    }
    // True when a visible window actually intersects the plate on screen.
    // Hybrid reads this only at the lower transition, debounced below.
    readonly property bool overlapRaw: root.targetScreen !== null
        && root.targetScreen.width > 0 && root.targetScreen.height > 0
        && overlapRect.width > 0 && overlapRect.height > 0
        && dockModel.toplevels !== undefined
        && dockModel.overlapsRect(
            (root.targetScreen.x || 0) + overlapRect.x,
            (root.targetScreen.y || 0) + overlapRect.y,
            overlapRect.width, overlapRect.height)
    // Spatial buffer: the dodge latches only once a window reaches this
    // far into the plate, and holds until the window clears the full
    // rect for the settle time, so grazes never strobe the plate.
    readonly property real overlapInset: Math.min(8, root.plateThickness / 4)
    readonly property bool overlapDeep: root.targetScreen !== null
        && overlapRect.width > 2 * overlapInset
        && overlapRect.height > 2 * overlapInset
        && dockModel.toplevels !== undefined
        && dockModel.overlapsRect(
            (root.targetScreen.x || 0) + overlapRect.x + overlapInset,
            (root.targetScreen.y || 0) + overlapRect.y + overlapInset,
            overlapRect.width - 2 * overlapInset,
            overlapRect.height - 2 * overlapInset)
    // Debounced overlap: instant on entry, 600ms settle on exit so
    // partial overlaps and boundary jitter never thrash the plate.
    // `covered` is plain state, driven only by the two handlers below. It
    // must NOT be a binding to overlapDeep: assigning it from JS destroys
    // the binding, and the exit path then has no way back to false.
    property bool covered: false
    onOverlapRawChanged: {
        if (overlapRaw) {
            // ANY real intersection dodges - a window covering 1% of the
            // plate is not a clear desktop. Latching on overlapRaw (not
            // the inset overlapDeep) is what makes half-open windows dodge.
            coveredSettle.stop()
            // Latching covered ends any lingering raise at once: hybrid
            // dodges on overlap instead of pinning a full plate over the
            // covering window. Explicitly opened panels keep it up.
            if (root.visibility === "hybrid" && !root.menuOpen
                && !root.folderOpen && !root.launcherOpen) {
                root.raised = false
            }
            // Set after raised: covered && raised would flash Overlay.
            root.covered = true
        } else {
            // Full clear restores persistent visibility, but only after the
            // 600ms settle. Exiting instantly let a one-frame geometry gap
            // (window sliding past the plate edge) flip covered mid-morph,
            // which tore the surface down under the launcher animation.
            coveredSettle.restart()
        }
    }
    onOverlapDeepChanged: {
        if (overlapDeep) {
            coveredSettle.stop()
            if (root.visibility === "hybrid" && !root.menuOpen
                && !root.folderOpen && !root.launcherOpen) {
                root.raised = false
            }
            // Set after raised: covered && raised would flash Overlay.
            root.covered = true
        } else if (!overlapRaw) {
            coveredSettle.restart()
        }
    }
    Timer {
        id: coveredSettle
        interval: 200
        onTriggered: {
            if (root.overlapRaw) return
            // Uncovering is not an activation: the dock was there all along,
            // so the live plate replaces the still copy without animating.
            // Hybrid (lift) never dodges, so a window moving away must not
            // cut into one of its raise or tuck morphs.
            if (root.visibility !== "lift") {
                growTimer.stop()
                tuckTimer.stop()
                root.tucking = false
                root.snapStowed(false)
            }
            root.covered = false
        }
    }


    // Live plate geometry in surface coordinates, kept current by the
    // plate's change signals. Reveal strips and LauncherWindow read this
    // so hitboxes always match the rendered dock, never a stale guess.
    function updatePlateRect() {
        if (!plate) return
        plateRect = Qt.rect(plate.x, plate.y, plate.width, plate.height)
    }
    // Starting up: the apps arrive one by one, so the plate would show up
    // skinny and then grow. It stays unseen, at its final size with no size
    // animation, until its length stops changing, then fades in. Only at start.
    property bool booting: true
    property real bootFade: booting ? 0 : 1
    Behavior on bootFade { NumberAnimation { duration: theme.animation.normal; easing.type: Easing.OutCubic } }
    Timer { id: bootSettle; interval: 400; running: root.booting; onTriggered: root.booting = false }
    Timer { interval: 3000; running: root.booting; onTriggered: root.booting = false }   // never longer than this
    Component.onCompleted: {
        updatePlateRect()
        // `covered` is plain state, so seed it from the live overlap on
        // load: a window already covering the dock at startup never fires
        // a change, and the dock would sit up over it.
        root.covered = root.overlapRaw
    }

    // ---- config --------------------------------------------------------
    readonly property string background: prefs.values.dockBackground || "notch"
    readonly property string visibility: {
        const v = prefs.values.dockVisibility || "hybrid"
        // hybrid2 was the two-surface prototype; V2 makes its single-surface
        // layer swap the standard, so it behaves exactly like hybrid here.
        return v === "hybrid2" ? "hybrid" : v
    }
    readonly property bool autoHide: root.visibility === "hybrid" || root.visibility === "auto"
        || root.visibility === "lift"
    readonly property bool enabled: prefs.values.dockEnabled === true
    readonly property int iconSize: prefs.values.dockIconSize || 48
    readonly property int tileSize: root.iconSize + 12
    readonly property int tileHeight: root.tileSize + 8
    // Extra gap (px) the indicator is pushed toward the screen edge.
    readonly property int indicatorLane: Math.max(0, prefs.values.dockIndicatorOffset || 0)
    // Room the plate padding offers the indicator beyond the cell edge.
    readonly property int indicatorRoom: Math.max(0, root.bgPad - 2)
    readonly property int pad: 6
    readonly property int sepSize: Math.max(4, Math.round(root.iconSize * 0.14))
    readonly property int bgPad: root.pad + Math.max(0, Math.round(prefs.values.dockBackgroundPadding || 0))
    readonly property int platePad: root.background === "notch" ? root.bgPad + theme.notch.flare : root.bgPad
    readonly property int plateHeight: root.tileHeight + root.bgPad * 2
    readonly property int plateThickness: root.plateHeight
    readonly property int pillWidth: theme.notch.idleWidth
    readonly property int pillHeight: theme.notch.idleHeight
    // Reveal band thickness scales with the dock itself.
    readonly property int revealHeight: Math.max(2, Math.min(6, Math.round(root.iconSize * 0.08)))

    readonly property string revealZone: {
        const z = prefs.values.dockRevealZone || "bottom"
        if (z === "edges" && root.visibility !== "auto") return "bottom"
        return z
    }
    readonly property string dockEdge: root.revealZone === "edges" ? root.followEdge : root.revealZone
    readonly property bool vertical: root.dockEdge !== "bottom"
    readonly property bool revealBottom: root.revealZone === "bottom" || root.revealZone === "edges"
    readonly property bool revealLeft: root.revealZone === "left" || root.revealZone === "edges"
    readonly property bool revealRight: root.revealZone === "right" || root.revealZone === "edges"
    readonly property bool revealActive: root.enabled && root.targetScreen !== null && root.autoHide && !root.plateFading
    property bool stripBottomHovered: false
    property bool stripLeftHovered: false
    property bool stripRightHovered: false
    readonly property bool stripHovered: root.stripBottomHovered || root.stripLeftHovered || root.stripRightHovered

    readonly property var targetScreen: {
        const want = String(prefs.values.dockMonitor || "")
        if (want.length > 0) {
            const found = Quickshell.screens.find(s => s.name === want)
            if (found) return found
        }
        // Never the nameless stand-in sleep leaves for a moment: with no real
        // screen the dock waits hidden, and comes back on the real one.
        return monitors.primary
    }

    readonly property var rowItems: {
        const out = []
        const showLauncher = prefs.values.dockShowLauncher !== false
        const showPeek = prefs.values.dockShowPeek !== false
        const showOpen = prefs.values.dockShowOpenWindows !== false
        for (const it of dockModel.items) {
            if (it.kind === "launcher" && !showLauncher) continue
            if (it.kind === "peek" && !showPeek) continue
            out.push(it)
        }
        // Separators you add always show, also at the end: hiding one there
        // until a window opened made "Add separator" look broken.
        if (showOpen && dockModel.showAutoSeparator) out.push({ key: "autosep", kind: "sep", name: "" })
        if (showOpen) for (const it of dockModel.openItems) out.push(it)
        return out
    }

    // Continuous magnification wave: each tile reads the cursor position
    // along the dock axis and swells by a smooth bell curve around it, so
    // neighbours grow together as one fluid wave instead of discrete steps.
    readonly property real waveCenter: root.vertical ? root.hoverY : root.hoverX
    readonly property bool waveActive: rowHover.hovered
    readonly property real waveScale: root.prefs.values.dockMagnificationScale || 1.34
    readonly property real waveRadius: 2.2 * (root.iconSize
        + Math.max(0, Math.round(root.prefs.values.dockAppSpacing || 0)))
    function waveAt(cx) {
        if (!root.waveActive || !(root.waveCenter >= 0)) return 1.0
        if (!(cx >= 0)) return 1.0
        const dist = Math.abs(root.waveCenter - cx)
        if (dist >= root.waveRadius) return 1.0
        const t = 1 - dist / root.waveRadius
        const bell = 0.5 - 0.5 * Math.cos(Math.PI * t)
        return 1.0 + (root.waveScale - 1.0) * bell
    }
    readonly property int hoveredIndex: {
        if (root.hoveredKey.length === 0) return -1
        const list = root.rowItems
        for (let i = 0; i < list.length; i++) if (list[i].key === root.hoveredKey) return i
        return -1
    }

    // The straight span of the plate between its notch shoulders: the neck
    // the app menu panel flares down into.
    readonly property real plateSpan: {
        const w = plate.expanded ? plate.width : 0
        return w > 0 ? Math.max(0, w - 2 * (theme.notch.flare + theme.radius.lg)) : 0
    }

    // The surface sits on Overlay while the dock is up (raised, fading out
    // in auto, or collapsing back down) and on Top in always-on-top mode;
    // otherwise it sits on Bottom behind the windows.
    // Hybrid: the dock is a background element and lives on the Bottom layer
    // at all times. It rises to Overlay only for the State-3 pointer reveal,
    // i.e. while a window actually covers it and the user is peeking at it.
    // A clear desktop never swaps the layer, so hovering it cannot flicker.
    // Hybrid (lift): on Bottom at rest, Overlay for as long as it is raised,
    // whatever covers it; `tucking` holds Overlay through its notch close.
    readonly property bool onTopNow: root.visibility === "top"
        || (root.visibility === "hybrid"
            ? (root.covered && root.raised)
            : root.raised)
        || root.plateFading || root.collapsing || root.tucking
        // Hold the Overlay layer for the whole launcher morph. Flipping the
        // layer mid-morph recreates the surface, which invalidates the
        // plate.* bindings the launcher panel animates against.
        || root.launcherOpen || root.launcherClosing
        // Folders and menus too: under the catcher their clicks, and those
        // on the dock, would only close them.
        || root.folderOpen || root.menuOpen

    // ---- actions -------------------------------------------------------
    // Hybrid: the one dock rests full size on Bottom. When a window covers
    // any of it, raise and tuck play the notch grow and tuck morphs.
    property bool stowed: false
    function snapStowed(value) {
        plate.snap = true
        root.stowed = value
        plate.snap = false
    }
    // A peek tucking back keeps Overlay until its slide-out has played;
    // a new overlap still drops the layer at once (it never sets this).
    property bool tucking: false
    Timer {
        id: tuckTimer
        interval: theme.animation.morph
        onTriggered: { root.tucking = false; restoreTimer.restart() }
    }
    // Back to full size once the surface is behind the window again.
    Timer { id: restoreTimer; interval: 50; onTriggered: root.stowed = false }
    // Lets the pill be drawn behind the window before coming forward.
    Timer {
        id: growTimer
        interval: 50
        onTriggered: { root.raised = true; root.stowed = false }
    }
    // ---- Hybrid (lift) --------------------------------------------------
    // KDE's "Windows can cover" panel behaviour, with the notch's motion:
    // the dock rests full size behind every window and comes to the front
    // only while the pointer is on an activation zone or on the dock.
    // Window overlap never moves it, so windows sliding over it cannot
    // make it flicker. Overlap only picks the animation:
    //  - completely hidden: the notch open/close, flipped to the bottom
    //    edge (grow out of the pill with the overshoot, fade on the ramp;
    //    close back into the pill with the cubed fade);
    //  - partly hidden: never collapses, so the visible part never
    //    vanishes; the notch spring plays instead (squash, overshoot,
    //    settle) while the hidden part fades in, same curve both ways;
    //  - clear: only the layer changes, nothing to animate.
    function liftFullyCovered() {
        const s = root.targetScreen
        if (!s || !(overlapRect.width > 0) || !(overlapRect.height > 0)) return false
        const x0 = (s.x || 0) + overlapRect.x
        const y0 = (s.y || 0) + overlapRect.y
        const x1 = x0 + overlapRect.width
        const y1 = y0 + overlapRect.height
        for (const t of dockModel.toplevels || []) {
            if (t.minimized || t.onCurrentDesktop === false) continue
            const tx = Number(t.x || 0), ty = Number(t.y || 0)
            const tw = Number(t.width || 0), th = Number(t.height || 0)
            if (tw > 0 && th > 0 && tx <= x0 && ty <= y0 && tx + tw >= x1 && ty + th >= y1)
                return true
        }
        return false
    }
    function liftRaise() {
        if (root.raised || growTimer.running) return
        if (root.liftFullyCovered()) {
            // Nothing shows yet: drop to the pill behind the window, then
            // grow out of it in front (growTimer), exactly the notch open.
            root.snapStowed(true)
            growTimer.restart()
            return
        }
        const partly = root.overlapRaw
        root.stowed = false
        root.raised = true
        if (partly) plate.spring(true)
    }
    function liftTuck() {
        growTimer.stop()
        if (!root.raised) return
        if (root.liftFullyCovered()) {
            // Notch close in front, then back to full size once behind.
            root.tucking = true
            root.stowed = true
            tuckTimer.restart()
            root.raised = false
            return
        }
        const partly = root.overlapRaw
        root.raised = false
        if (partly) plate.spring(false)
    }

    function tuck() {
        if (root.visibility === "lift") { root.liftTuck(); return }
        growTimer.stop()
        if (root.stowed && !root.raised && !root.tucking) restoreTimer.restart()
        if (root.visibility === "hybrid" && root.covered && root.raised) {
            root.tucking = true
            root.stowed = true
            tuckTimer.restart()
        }
        root.raised = false
    }

    function raise() {
        const inFront = root.onTopNow
        tuckTimer.stop()
        restoreTimer.stop()
        root.tucking = false
        if (root.visibility === "lift") { root.liftRaise(); return }
        if (root.raised || growTimer.running) return
        if (root.visibility === "hybrid" && root.covered && !inFront) {
            root.snapStowed(true)
            growTimer.restart()
            return
        }
        root.stowed = false
        root.raised = true
    }

    function scheduleLower() {
        if (!root.autoHide) return
        // Hybrid only lowers when a window really covers the dock; on a
        // clear desktop the plate persists on the Bottom layer.
        if (root.visibility === "hybrid" && !root.covered) return
        lowerTimer.restart()
    }

    function activate(item) {
        root.closePreview()
        MenuBus.dockPressed()
        if (item.kind === "launcher") { root.toggleLauncher(); return }
        if (item.kind === "peek") { MenuBus.dismissAll(); root.togglePeek(); return }
        if (item.kind === "folder") { root.openFolder(item); return }
        if (item.kind === "cfolder") { root.openCfolder(item); return }
        // An app instead of what is open: the app menu or folder goes away.
        // The app that was in front before it is then shown, not minimised.
        const over = root.launcherOpen || root.folderOpen
        root.closePopups()
        const wins = dockModel.windowsFor(item.appId) || []
        if (wins.length === 0) { Launch.app(item.entry); return }
        if (item.active && !over) {
            dockModel.minimizeWindows(wins.map(w => w.id))
            return
        }
        dockModel.activateWindow(wins[0].id)
    }

    function closePopups() {
        root.closeMenu()
        if (root.folderOpen) root.closeFolder()
        if (root.launcherOpen) root.closeLauncher()
    }

    function newWindow(item) {
        // A middle click means nothing on the app menu, folders and the like.
        if (item.kind !== "app" && item.kind !== "window") return
        MenuBus.dockPressed()
        root.closePopups()
        if (item.entry) Launch.app(item.entry)
    }

    // Peek at Desktop: minimize every window so the desktop shows, then put
    // back exactly the ones that were up.
    function togglePeek() {
        const all = dockModel.toplevels || []
        const live = root.peekedIds.filter(id => all.some(w => w.id === id))
        if (live.length > 0) {
            dockModel.restoreWindows(live)
            root.peekedIds = []
            return
        }
        const ids = all.filter(w => !w.minimized).map(w => w.id)
        if (ids.length === 0) return
        root.peekedIds = ids
        dockModel.minimizeWindows(ids)
    }

    function hover(item, cell) {
        root.hoveredName = item.name || ""
        root.hoveredKey = item.key
        // mapToItem(null) = scene coords; the bubble is a direct child of the
        // window content, so this is exactly its coordinate space. surface is a
        // PanelWindow (a Window, not an Item) and cannot be passed here.
        const c = cell.mapToItem(null, cell.width / 2, cell.height / 2)
        root.hoveredCenter = root.vertical ? c.y : c.x
        root.hoveredTileX = c.x
        root.hoveredTileY = c.y
        root.queuePreview(item)
    }

    function unhover(item) {
        if (root.hoveredKey === item.key) {
            root.hoveredKey = ""
            root.hoveredName = ""
        }
        if (root.previewPending && root.previewPending.key === item.key) previewDelay.stop()
        if (root.previewOpen) previewHide.restart()
    }

    function queuePreview(item) {
        previewHide.stop()
        const wins = (item.kind === "app" || item.kind === "window")
            ? (dockModel.windowsFor(item.appId) || []) : []
        if (!root.previewsEnabled || wins.length === 0) {
            previewDelay.stop()
            if (root.previewOpen) previewHide.restart()
            return
        }
        // Already showing previews: moving to another app switches at once.
        if (root.previewOpen) { root.showPreview(item); return }
        root.previewPending = item
        // Take the pictures now, during the hover delay, so they are ready
        // when the cards appear instead of arriving just after.
        root.captureThumbs(wins, item.key)
        previewDelay.restart()
    }

    function showPreview(item) {
        const same = root.previewOpen && root.previewItem !== null
            && root.previewItem.key === item.key
        root.previewItem = item
        root.previewAnchorX = root.hoveredTileX
        root.previewAnchorY = root.hoveredTileY
        root.previewOpen = true
        if (!same && root.previewCapturedKey !== item.key)
            root.captureThumbs(root.previewWindows, item.key)
        root.previewCapturedKey = ""
    }

    function closePreview() {
        previewDelay.stop()
        previewHide.stop()
        root.previewOpen = false
    }

    // Key of the app whose pictures the hover delay already started taking.
    property string previewCapturedKey: ""
    function captureThumbs(wins, key) {
        root.previewCapturedKey = key || ""
        const ids = (wins || []).map(w => String(w.id))
            .filter(id => /^\{[0-9a-f-]+\}$/.test(id))
        if (ids.length === 0) return
        thumbProc.running = false
        thumbProc.command = ["python3", Quickshell.shellPath("scripts/window-thumb.py"),
            root.previewDir].concat(ids)
        thumbProc.running = true
    }

    Process {
        id: thumbProc
        // One "ok <id>" line per picture written: reload as each arrives.
        stdout: SplitParser {
            onRead: line => {
                const m = /^ok (\{[0-9a-f-]+\})$/.exec(line.trim())
                if (!m) return
                root.previewStamp++
                const next = Object.assign({}, root.previewReady)
                next[m[1]] = root.previewStamp
                root.previewReady = next
            }
        }
    }
    Timer {
        id: previewDelay
        interval: 450
        onTriggered: {
            const p = root.previewPending
            if (p && root.hoveredKey === p.key) root.showPreview(p)
        }
    }
    // Leaving the icon gives the pointer time to cross onto the cards.
    Timer {
        id: previewHide
        interval: 300
        onTriggered: {
            if (root.previewHovered) return
            if (root.previewItem && root.hoveredKey === root.previewItem.key) return
            root.previewOpen = false
        }
    }
    onPreviewHoveredChanged: {
        if (root.previewHovered) previewHide.stop()
        else if (root.previewOpen) previewHide.restart()
    }

    function openMenu(item, cell, px, py) {
        root.menuItem = item
        root.menuItems = root.menuFor(item)
        // Mutual exclusion, dock -> launcher: opening a dock menu dismisses
        // the launcher's own app/bg menus. closeMenu() never emits
        // dismissed, so the panel itself stays open.
        const lv = root.launcherView
        if (lv && lv.contextMenuOpen) lv.closeMenu()
        // Exact right-click point in surface space (null = scene coords, the
        // menu panel's space). Falls back to the tile center when no point is
        // passed (old Dock.qml engine calls openMenu(item, cell) with two args).
        // ONE map only: px/py are tile-local (DockTile fills the cell), so a
        // single cell.mapToItem(null, ...) lands them in scene coords — the
        // same space menuPanel's parent (surface) uses. No second mapping.
        // The fallback is cell-local too: a point already in scene coords would
        // be mapped twice and land the menu far off to the right.
        const ax = (px !== undefined) ? px : cell.width / 2
        const ay = (py !== undefined) ? py : cell.height / 2
        const p = cell.mapToItem(null, ax, ay)
        console.log("[menu-anchor]", "px=" + px, "py=" + py,
            "scene=" + p.x + "," + p.y,
            "plate=" + plate.x + "," + plate.y,
            "surface=" + surface.width + "x" + surface.height,
            "menu=" + menuPanel.width + "x" + menuPanel.height)
        root.menuAnchorX = p.x
        root.menuAnchorY = p.y
        root.menuX = p.x
        root.menuY = p.y
        root.menuOpen = true
        root.hoveredKey = ""
    }

    function closeMenu() {
        root.menuOpen = false
        root.menuItem = null
        root.menuItems = []
    }
    // One right-click menu on screen at a time, across the top bar and the
    // dock: a dock menu closes the others, and theirs close this one. Peek at
    // desktop closes every menu, folder and launcher.
    onMenuOpenChanged: if (menuOpen) MenuBus.claim(root)
    Connections {
        target: MenuBus
        function onClaimed(owner) { if (owner !== root && root.menuOpen) root.closeMenu() }
        function onDismissAll() {
            if (root.menuOpen) root.closeMenu()
            if (root.folderOpen) root.closeFolder()
            if (root.launcherOpen) root.closeLauncher()
        }
    }

    function openPlateMenu(x, y) {
        root.menuItem = null
        root.menuItems = root.plateMenuFor()
        // Mutual exclusion, dock -> launcher: same rule for the plate
        // background menu.
        const lv = root.launcherView
        if (lv && lv.contextMenuOpen) lv.closeMenu()
        // x/y are already scene coords (plateMouse maps with null before calling)
        root.menuAnchorX = x
        root.menuAnchorY = y
        root.menuX = x
        root.menuY = y
        root.menuOpen = true
    }

    function plateMenuFor() {
        const out = []
        if (!dockModel.hasSpecial("launcher"))
            out.push({ id: "addLauncher", label: "Add app menu", code: "apps" })
        if (!dockModel.hasSpecial("peek"))
            out.push({ id: "addPeek", label: "Add Peek at Desktop", code: "visibility" })
        out.push({ separator: true })
        out.push({ id: "addSep", label: "Add separator", code: "add" })
        return out
    }

    function menuFor(item) {
        const out = []
        if (item.kind === "launcher" || item.kind === "peek") {
            out.push({ id: "icon", label: "Change icon…", code: "photo_size_select_large" })
            if (dockModel.overrideFor(item.appId).length > 0)
                out.push({ id: "resetIcon", label: "Reset icon", code: "restart_alt" })
            out.push({ id: "rename", label: "Change name…", code: "edit" })
            if (dockModel.nameOverrideFor(item.appId) !== null)
                out.push({ id: "resetName", label: "Reset name", code: "restart_alt" })
            out.push({ separator: true })
            out.push({
                id: "removeSpecial",
                label: item.kind === "launcher" ? "Remove app menu" : "Remove Peek at Desktop",
                                code: "remove"
            })
            return out
        }
        if (item.kind === "sep") {
            out.push({ id: "removeSep", label: "Remove separator", code: "remove" })
            return out
        }
        if (item.kind === "folder") {
            out.push({ id: "openFolder", label: "Open folder", code: "folder" })
            out.push({ separator: true })
            out.push({ id: "removeFolder", label: "Remove folder", code: "remove" })
            return out
        }
        // A pinned custom folder: icon and name overrides are keyed by its
        // folder id, so an icon or rename picked anywhere updates everywhere.
        if (item.kind === "cfolder") {
            out.push({ id: "icon", label: "Change Icon…", code: "crop" })
            if (dockModel.overrideFor(item.folderId).length > 0)
                out.push({ id: "resetIcon", label: "Reset Icon", code: "restart_alt" })
            out.push({ id: "rename", label: "Rename Folder…", code: "drive_file_rename_outline" })
            out.push({ separator: true })
            out.push({ id: "unpinDock", label: "Unpin from Dock", code: "remove" })
            out.push({ id: "deleteFolder", label: "Delete Folder", code: "remove" })
            return out
        }
        // Applications and open windows.
        out.push({ id: "icon", label: "Change Icon…", code: "crop" })
        if (dockModel.overrideFor(item.appId).length > 0)
            out.push({ id: "resetIcon", label: "Reset Icon", code: "restart_alt" })
        out.push({ id: "rename", label: "Rename…", code: "drive_file_rename_outline" })
        if (dockModel.nameOverrideFor(item.appId) !== null)
            out.push({ id: "resetName", label: "Reset Name", code: "restart_alt" })
        out.push({ separator: true })
        out.push({ id: "edit", label: "Edit Application…", code: "edit" })
        out.push({ separator: true })
        if (item.kind === "app")
            out.push({ id: "remove", label: "Remove from dock", code: "remove" })
        else
            out.push({ id: "pin", label: "Add to dock", code: "keep" })
        const wins = dockModel.windowsFor(item.appId) || []
        if (wins.length > 0) {
            out.push({ separator: true })
            out.push({ id: "close", label: "Close window", code: "close" })
            out.push({ id: "minimise", label: "Minimise", code: "remove" })
        }
        out.push({ separator: true })
        out.push({
            id: "size",
            label: "Icon size",
            value: (prefs.values.dockIconSize || 48) + " px",
            stepper: true,
            code: "format_size"
        })
        return out
    }

    function pickMenu(id) {
        const item = root.menuItem
        root.closeMenu()
        if (id === "addLauncher") { dockModel.addSpecial("launcher"); return }
        if (id === "addPeek") { dockModel.addSpecial("peek"); return }
        if (id === "addSep") { dockModel.addSeparator(); return }
        if (!item) return
        // A pinned custom folder's icon keys are its folderId, not the
        // "cfolder:<id>" dock key.
        if (item.kind === "cfolder") {
            if (id === "icon") { prefs.pickIcon(item.folderId, "dock"); return }
            if (id === "resetIcon") { prefs.setDockIconOverride(item.folderId, ""); return }
        }
        if (id === "icon") { prefs.pickIcon(item.appId, "dock"); return }
        if (id === "resetIcon") { prefs.setDockIconOverride(item.appId, ""); return }
        if (id === "resetName") { prefs.clearDockNameOverride(item.appId); return }
        if (id === "rename") {
            if (item.kind === "cfolder") {
                const saved = prefs.launcherFolderList.find(f => f.id === item.folderId)
                prefs.pickName(item.folderId, saved ? saved.name : (item.name || ""), "folder")
            } else prefs.pickName(item.appId, item.name || "", "dock")
            return
        }
        if (id === "resetIcon" && item.kind === "cfolder") { prefs.setDockIconOverride(item.folderId, ""); return }
        if (id === "unpinDock") { dockModel.removeKey(item.key); return }
        if (id === "deleteFolder") {
            prefs.removeLauncherFolder(item.folderId)
            dockModel.removeKey(item.key)
            return
        }
        if (id === "edit") { Quickshell.execDetached(["kmenuedit"]); return }
        if (id === "pin") { dockModel.addApp(item.appId); return }
        if (id === "openFolder") { root.openFolder(item); return }
        if (id === "close" || id === "minimise") {
            const wins = dockModel.windowsFor(item.appId) || []
            for (const w of wins) {
                if (id === "close") dockModel.closeWindow(w.id)
                else dockModel.minimizeWindow(w.id)
            }
            return
        }
        if (id === "remove" || id === "removeSpecial" || id === "removeSep" || id === "removeFolder") {
            if (item.kind === "app") dockModel.removeApp(item.appId)
            else if (item.kind === "launcher" || item.kind === "peek") dockModel.removeSpecial(item.appId)
            else if (item.kind === "folder") root.removeFolder(item.name)
            else if (item.kind === "sep") root.removeSep(item)
            return
        }
    }

    function stepMenu(id, delta) {
        if (id !== "size") return
        prefs.values.dockIconSize = Math.min(128, Math.max(48, (prefs.values.dockIconSize || 48) + delta * 8))
    }

    // Popup look for the app menu and folders: "notch" morphs out of
    // the plate with flare shoulders, "island" floats a detached panel.
    readonly property string launcherStyle: prefs.values.dockLauncherStyle || "notch"
    readonly property string folderStyle: prefs.values.dockFolderStyle || "notch"
    // Notch / Morph on a notch or island dock: the dock and the open menu or
    // folder are drawn as one outline (morphBody), grown out of the plate.
    readonly property bool morphMode: root.launcherStyle === "notch"
        && (root.background === "notch" || root.background === "island")

    function openFolder(item) {
        // A second click on the folder that is already open closes it.
        const same = root.folderItem !== null && root.folderItem.key === item.key
        if (same && root.folderOpen) {
            root.closeFolder()
            return
        }
        const lv = root.launcherView
        if (same && root.folderStyle === "notch" && root.launcherOpen
            && lv && lv.folderApps !== null) {
            root.closeLauncher()
            return
        }
        root.folderItem = item
        root.closeMenu()
        root.raise()
        // Notch style: the folder morphs open inside the same panel as
        // the app menu, necking into the plate like the launcher.
        if (root.folderStyle === "notch") {
            root.launcherOpen = true
            const lv = root.launcherView
            if (lv) {
                lv.reset()
                lv.folderApps = item.apps ? item.apps.map(a => a.entry) : []
            }
            return
        }
        // Island style: a deliberate detached popup anchored to the
        // hovered icon, clamped to the screen.
        root.closeLauncher()
        // Island: centered on the free axis, beside/above the plate. All from
        // live surface + plate geometry; clamped in the panel bindings.
        const gap = 18
        if (root.vertical) {
            root.folderX = root.dockEdge === "left"
                ? plate.x + plate.width + gap
                : plate.x - 320 - gap
            root.folderY = Math.round((surface.height - 320) / 2)
        } else {
            root.folderX = Math.round((surface.width - 320) / 2)
            root.folderY = plate.y - 320 - gap
        }
        root.folderOpen = true
    }

    // Left-click on a pinned custom folder: straight into that folder's own
    // page of the launcher, not the favourites landing.
    function openCfolder(item) {
        root.closeMenu()
        const wasOpen = root.launcherOpen
        root.launcherOpen = true
        const lv = root.launcherView
        if (!lv) return
        // Pinned folder button: closed -> open straight into that folder;
        // open elsewhere -> switch to it; already showing it with no
        // search text -> close the launcher. `search` is private to
        // LauncherView, so read its public `typing` flag instead.
        if (wasOpen && lv.folderId === item.folderId && !lv.typing) {
            root.closeLauncher()
            return
        }
        lv.reset()
        lv.folderApps = null
        lv.folderId = item.folderId
        const saved = prefs.launcherFolderList.find(f => f.id === item.folderId)
        lv.folderTitle = saved ? saved.name : (item.name || "")
    }

    function closeFolder() {
        root.folderOpen = false
        root.folderItem = null
    }

    function removeFolder(name) {
        const chunks = String(prefs.values.dockFolders || "")
            .split(";")
            .filter(c => c.length > 0 && c.slice(0, c.indexOf("|")) !== name)
        prefs.values.dockFolders = chunks.join(";")
        dockModel.writeList(dockModel.rawList().filter(r => r !== "folder:" + name))
    }

    function removeSep(item) {
        // The automatic one before open windows is a setting, not an entry.
        if (item.key === "autosep") { prefs.values.dockAutoSeparator = false; return }
        if (String(item.key).startsWith("sep_")) dockModel.removeKey(item.key)
        else dockModel.removeSeparatorAt(item.raw)
    }

    // The V2 app menu opens inside this same surface instead of calling the
    // top-bar launcher over IPC; both read the same pinned list from prefs.
    function toggleLauncher() {
        // App-menu button: closed -> open on the main view; open on a
        // folder page -> switch back to the main view; open on the main
        // view -> close.
        if (root.launcherOpen || root.launcherClosing) {
            // p68: re-click during the morph-out reverses the close; the
            // view was never unloaded, so its state is untouched.
            if (!root.launcherOpen) {
                closeFinishTimer.stop()
                root.launcherClosing = false
                root.launcherOpen = true
                return
            }
            const lv = root.launcherView
            if (lv && lv.folderId.length > 0) {
                lv.reset()
                return
            }
            root.closeLauncher()
            return
        }
        root.closeMenu()
        root.closeFolder()
        root.launcherOpen = true
        root.raise()
        Qt.callLater(() => {
            if (root.launcherView) root.launcherView.reset()
        })
    }

    function closeLauncher() {
        // p68: animate the close. launcherOpen drops immediately (driving
        // the width/height Behaviors to 0) while launcherClosing holds the
        // panel and Loader mounted until the morph-out finishes.
        if (!root.launcherOpen) { root.scheduleLower(); return }
        root.launcherClosing = true
        root.launcherOpen = false
        closeFinishTimer.restart()
        root.scheduleLower()
    }

    function dragTarget(index, dx, dy) {
        // The pinned cell nearest to where the dragged one is held. Measured
        // from the cells themselves: separators are much thinner than tiles.
        const from = rowRepeater.itemAt(index)
        if (!from) return index
        const middle = c => root.vertical ? c.y + c.height / 2 : c.x + c.width / 2
        const at = middle(from) + (root.vertical ? dy : dx)
        let best = index
        let bestGap = Infinity
        for (let i = 0; i < root.rowItems.length; i++) {
            const c = rowRepeater.itemAt(i)
            if (!c || root.rowItems[i].raw === undefined) continue
            const gap = Math.abs(middle(c) - at)
            if (gap < bestGap) { bestGap = gap; best = i }
        }
        return best
    }

    function dragOver(index, dx, dy) {
        root.dropIndex = root.dragTarget(index, dx, dy)
    }

    function dragEnd(item, index, dx, dy) {
        const target = root.dragTarget(index, dx, dy)
        root.dropIndex = -1
        const to = root.rowItems[target]
        if (target !== index && to && item.raw !== undefined) dockModel.move(item.raw, to.raw)
    }

    onRaisedChanged: {
        if (root.raised) {
            root.plateFading = false
            fadeTimer.stop()
            root.collapsing = false
            collapseTimer.stop()
            root.grace = true
            graceTimer.restart()
        } else if (root.visibility === "auto") {
            // Auto collapses into its pill and cubed-fades out; hybrid
            // never collapses or fades - dodge is a layer drop only.
            root.collapsing = true
            collapseTimer.restart()
            root.plateFading = true
            fadeTimer.restart()
        }
    }

    Connections {
        target: dockModel
        function onToplevelsChanged() {
            // A new window keeps the dock up; raise is idempotent.
            if (root.raised) root.raise()
        }
    }

    Timer {
        id: lowerTimer
        interval: 450
        onTriggered: {
            if (root.hoveredKey.length || root.sepHovered || root.previewHovered || plateMouse.containsMouse || root.menuOpen
                || root.folderOpen || root.launcherOpen || root.stripHovered) return
            root.tuck()
        }
    }
    Timer {
        id: hoverPoll
        interval: 120
        running: root.autoHide && root.raised
        repeat: true
        onTriggered: {
            const held = plateMouse.containsMouse || root.stripHovered || root.menuOpen
                || root.folderOpen || root.launcherOpen || root.hoveredKey.length > 0 || root.sepHovered || root.previewHovered
            if (held) { h2LowerTimer.stop(); return }
            if (!root.grace && !h2LowerTimer.running) h2LowerTimer.restart()
        }
    }
    // Never lower while the launcher is open or morphing: hoverPoll restarts
    // this the moment the pointer leaves the dock tiles (the launcher panel is
    // not a tile), which dropped raised mid-morph and killed the animation.
    Timer {
        id: h2LowerTimer
        interval: 450
        onTriggered: {
            if (root.launcherOpen || root.launcherClosing) return
            root.tuck()
        }
    }
    Timer { id: graceTimer; interval: 700; onTriggered: root.grace = false }
    Timer { id: collapseTimer; interval: theme.animation.morph + 60; onTriggered: root.collapsing = false }
    Timer {
        id: fadeTimer
        // Auto and hybrid fade with the collapse.
        interval: theme.animation.morph + 60
        onTriggered: root.plateFading = false
    }
    // p68: unmounts the launcher panel once the morph-out finishes.
    Timer {
        id: closeFinishTimer
        interval: theme.animation.morph + 60
        onTriggered: {
            if (root.settle > 0.01) closeFinishTimer.restart()
            else root.launcherClosing = false
        }
    }
    Timer {
        id: stripSafety
        interval: 1200
        onTriggered: {
            if (plateMouse.containsMouse || root.menuOpen || root.folderOpen
                || root.launcherOpen || root.hoveredKey.length || root.sepHovered || root.previewHovered || root.stripHovered) return
            root.tuck()
        }
    }

    // ---- the one surface ------------------------------------------------
    PanelWindow {
        id: surface
        screen: root.targetScreen

        visible: root.enabled && root.targetScreen !== null
        anchors {
            left: true
            right: true
            top: true
            bottom: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.layer: root.onTopNow ? WlrLayer.Overlay : WlrLayer.Bottom
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "eidos-dock-v2"

        mask: Region {
            Region {
                x: Math.round(plate.x)
                y: Math.round(plate.y)
                width: plate.visible ? Math.round(plate.width) : 0
                height: plate.visible ? Math.round(plate.height) : 0
            }
            Region {
                x: Math.round(menuPanel.x)
                y: Math.round(menuPanel.y)
                width: root.menuOpen ? Math.round(menuPanel.width) : 0
                height: root.menuOpen ? Math.round(menuPanel.height) : 0
            }
            Region {
                x: Math.round(folderPanel.x)
                y: Math.round(folderPanel.y)
                width: root.folderOpen ? Math.round(folderPanel.width) : 0
                height: root.folderOpen ? Math.round(folderPanel.height) : 0
            }
        }

        // ---- Notch / Morph: dock and menu as one outline ----------------
        // Drawn on the dock surface beneath the plate's icons. The menu part
        // takes its size from launcherPanel's own width/height animation,
        // remapped so it starts as the plate itself and grows upward out of
        // it: wider than the dock it widens the whole shape down to the
        // screen edge, thinner it steps in with curved shoulders.
        Shape {
            id: morphBody
            readonly property real closedW: Math.min(88, launcherPanel.fullWidth)
            readonly property real closedH: Math.min(32, launcherPanel.fullHeight)
            readonly property real growW: launcherPanel.fullWidth > closedW + 0.5
                ? Math.max(0, (launcherPanel.width - closedW) / (launcherPanel.fullWidth - closedW)) : 0
            readonly property real growH: launcherPanel.fullHeight > closedH + 0.5
                ? Math.max(0, (launcherPanel.height - closedH) / (launcherPanel.fullHeight - closedH)) : 0
            readonly property bool active: root.morphMode && plate.visible
                && (root.launcherOpen || root.launcherClosing || growH > 0.002 || growW > 0.002)
            visible: active
            anchors.fill: parent
            opacity: plate.opacity
            preferredRendererType: Shape.CurveRenderer

            // The outline is worked out as if the dock sat on the bottom
            // edge: "a" runs along the dock, "d" is the distance in from the
            // screen edge (0 at the edge, negative inwards). mx/my turn that
            // into screen points for a bottom, right or left dock.
            readonly property bool side: root.vertical
            readonly property bool mirror: root.dockEdge === "right"   // the right-dock turn is a reflection
            readonly property real surfW: plate.surfW
            readonly property real surfH: plate.surfH
            function mx(a, d) { return root.dockEdge === "right" ? surfW + d : root.dockEdge === "left" ? -d : a }
            function my(a, d) { return morphBody.side ? a : surfH + d }
            readonly property int convex: mirror ? PathArc.Counterclockwise : PathArc.Clockwise
            readonly property int concave: mirror ? PathArc.Clockwise : PathArc.Counterclockwise

            // An island dock floats off the edge with every corner rounded;
            // a notch dock sits on the edge and flares into it.
            readonly property bool island: root.background === "island"
            readonly property real gap: island ? 8 : 0
            readonly property real flare: theme.notch.flare
            readonly property real corner: island ? theme.radius.xl : theme.radius.lg
            readonly property real plateStart: side ? plate.y : plate.x
            readonly property real plateLen: side ? plate.height : plate.width
            readonly property real plateTop: -(side ? plate.width : plate.height) - gap
            readonly property real dockLeft: plateStart + (island ? 0 : flare)   // inside the flares
            readonly property real dockW: Math.max(0, plateLen - (island ? 0 : 2 * flare))
            // The bottom of the outline: the flares into the screen edge, or the
            // island's own rounded bottom corners.
            readonly property real bottomY: -gap
            readonly property real bottomR: island
                ? Math.max(0.01, Math.min(corner, bottomY - joinY - oo, (lowRight - lowLeft) / 2))
                : flare
            readonly property real bottomInX: island ? -bottomR : bottomR
            readonly property int bottomTurn: island ? convex : concave
            readonly property real midX: plateStart + plateLen / 2
            // Menu part: from the plate's own length and no depth, to the
            // menu's full size.
            readonly property real fullAlong: side ? launcherPanel.fullHeight : launcherPanel.fullWidth
            readonly property real fullOut: side ? launcherPanel.fullWidth : launcherPanel.fullHeight
            readonly property real menuW: dockW + (side ? growH : growW) * (fullAlong - dockW)
            readonly property real menuH: (side ? growW : growH) * fullOut
            readonly property real menuLeft: midX - menuW / 2
            readonly property real menuRight: menuLeft + menuW
            readonly property real topY: plateTop - menuH
            // Where the menu is thinner than the dock: shoulder space per side.
            readonly property real step: Math.max(0, (dockW - menuW) / 2)
            readonly property bool stepped: step > 0
            readonly property real inner: Math.max(0.01, Math.min(flare, step / 2))      // concave curve into the dock
            readonly property real outer: Math.max(0.01, Math.min(corner, step - inner)) // the dock's own top corner
            readonly property real lowLeft: Math.min(menuLeft, dockLeft)
            readonly property real lowRight: 2 * midX - lowLeft
            readonly property real topR: Math.max(0.01, Math.min(corner, menuW / 2))
            // Keep every lower point below the menu's top corners while the
            // menu part is still shorter than they are.
            readonly property real joinY: Math.max(plateTop, topY + topR)
            readonly property real neckY: Math.max(topY + topR, plateTop - inner)
            readonly property real io: stepped ? inner : 0
            readonly property real oo: stepped ? outer : 0

            ShapePath {
                strokeWidth: -1
                fillColor: theme.colors.notch
                startX: morphBody.mx(morphBody.menuLeft + morphBody.topR, morphBody.topY)
                startY: morphBody.my(morphBody.menuLeft + morphBody.topR, morphBody.topY)
                // top edge and far corner of the menu part
                PathLine { x: morphBody.mx(morphBody.menuRight - morphBody.topR, morphBody.topY); y: morphBody.my(morphBody.menuRight - morphBody.topR, morphBody.topY) }
                PathArc { x: morphBody.mx(morphBody.menuRight, morphBody.topY + morphBody.topR); y: morphBody.my(morphBody.menuRight, morphBody.topY + morphBody.topR); radiusX: morphBody.topR; radiusY: morphBody.topR; direction: morphBody.convex }
                // side down to the dock, shoulder out if thinner
                PathLine { x: morphBody.mx(morphBody.menuRight, morphBody.neckY); y: morphBody.my(morphBody.menuRight, morphBody.neckY) }
                PathArc { x: morphBody.mx(morphBody.menuRight + morphBody.io, morphBody.joinY); y: morphBody.my(morphBody.menuRight + morphBody.io, morphBody.joinY); radiusX: morphBody.inner; radiusY: morphBody.inner; direction: morphBody.concave }
                PathLine { x: morphBody.mx(morphBody.lowRight - morphBody.oo, morphBody.joinY); y: morphBody.my(morphBody.lowRight - morphBody.oo, morphBody.joinY) }
                PathArc { x: morphBody.mx(morphBody.lowRight, morphBody.joinY + morphBody.oo); y: morphBody.my(morphBody.lowRight, morphBody.joinY + morphBody.oo); radiusX: morphBody.outer; radiusY: morphBody.outer; direction: morphBody.convex }
                // down to the screen edge and flare out
                PathLine { x: morphBody.mx(morphBody.lowRight, morphBody.bottomY - morphBody.bottomR); y: morphBody.my(morphBody.lowRight, morphBody.bottomY - morphBody.bottomR) }
                PathArc { x: morphBody.mx(morphBody.lowRight + morphBody.bottomInX, morphBody.bottomY); y: morphBody.my(morphBody.lowRight + morphBody.bottomInX, morphBody.bottomY); radiusX: morphBody.bottomR; radiusY: morphBody.bottomR; direction: morphBody.bottomTurn }
                // along the screen edge, then the same back up the other side
                PathLine { x: morphBody.mx(morphBody.lowLeft - morphBody.bottomInX, morphBody.bottomY); y: morphBody.my(morphBody.lowLeft - morphBody.bottomInX, morphBody.bottomY) }
                PathArc { x: morphBody.mx(morphBody.lowLeft, morphBody.bottomY - morphBody.bottomR); y: morphBody.my(morphBody.lowLeft, morphBody.bottomY - morphBody.bottomR); radiusX: morphBody.bottomR; radiusY: morphBody.bottomR; direction: morphBody.bottomTurn }
                PathLine { x: morphBody.mx(morphBody.lowLeft, morphBody.joinY + morphBody.oo); y: morphBody.my(morphBody.lowLeft, morphBody.joinY + morphBody.oo) }
                PathArc { x: morphBody.mx(morphBody.lowLeft + morphBody.oo, morphBody.joinY); y: morphBody.my(morphBody.lowLeft + morphBody.oo, morphBody.joinY); radiusX: morphBody.outer; radiusY: morphBody.outer; direction: morphBody.convex }
                PathLine { x: morphBody.mx(morphBody.menuLeft - morphBody.io, morphBody.joinY); y: morphBody.my(morphBody.menuLeft - morphBody.io, morphBody.joinY) }
                PathArc { x: morphBody.mx(morphBody.menuLeft, morphBody.neckY); y: morphBody.my(morphBody.menuLeft, morphBody.neckY); radiusX: morphBody.inner; radiusY: morphBody.inner; direction: morphBody.concave }
                PathLine { x: morphBody.mx(morphBody.menuLeft, morphBody.topY + morphBody.topR); y: morphBody.my(morphBody.menuLeft, morphBody.topY + morphBody.topR) }
                PathArc { x: morphBody.mx(morphBody.menuLeft + morphBody.topR, morphBody.topY); y: morphBody.my(morphBody.menuLeft + morphBody.topR, morphBody.topY); radiusX: morphBody.topR; radiusY: morphBody.topR; direction: morphBody.convex }
            }
        }

        Item {
            id: plate

            // Auto collapses the plate into its pill on lower (notch close
            // style). Hybrid never collapses: the dodge is the layer drop
            // to Bottom, so the plate stays full size and the covering
            // window occludes only the part of it that actually overlaps.
            readonly property bool expanded: root.visibility === "auto"
                ? root.raised
                : !root.stowed
            readonly property real fullLength: Math.max(
                (root.vertical ? row.height : row.width) + root.platePad * 2,
                root.tileSize + root.platePad * 2)
            readonly property real curLength: root.vertical ? height : width
            onFullLengthChanged: if (root.booting) bootSettle.restart()

            // Hybrid never hides the plate; being behind windows is the layer.
            visible: root.visibility === "auto"
                ? (root.raised || root.plateFading)
                : true
            // Screen dims, not parent: parent is the surface, which the
            // dodge's layer swap recreates. Reading it here is what dragged
            // the launcher animation along with every dodge.
            readonly property real surfW: root.targetScreen ? root.targetScreen.width : 0
            readonly property real surfH: root.targetScreen ? root.targetScreen.height : 0
            x: root.vertical
                ? (root.dockEdge === "right"
                    ? surfW - width - (root.background === "notch" ? 0 : 8)
                    : (root.background === "notch" ? 0 : 8))
                : (surfW - width) / 2
            y: root.vertical
                ? (surfH - height) / 2
                : surfH - height - (root.background === "notch" ? 0 : 8)

            width: root.vertical
                ? (expanded ? root.plateThickness : root.pillHeight)
                : (expanded ? fullLength : root.pillWidth)
            height: root.vertical
                ? (expanded ? fullLength : root.pillWidth)
                : (expanded ? root.plateThickness : root.pillHeight)

            // While the plate is smaller than its content, clip so the icons
            // do not spill out of the shrinking background.
            clip: curLength < fullLength - 0.5

            onXChanged: root.updatePlateRect()
            onYChanged: root.updatePlateRect()
            onWidthChanged: root.updatePlateRect()
            onHeightChanged: root.updatePlateRect()

            // Auto and hybrid copy launcherPanel's curves: fade in on a settle
            // ramp, fade out locked to the shrinking size, same speed both ways.
            property bool snap: false
            property real fadeIn: plate.expanded ? 1 : 0
            Behavior on fadeIn {
                enabled: !plate.snap
                NumberAnimation { duration: Motion.reduced ? theme.animation.normal : theme.animation.morph; easing.type: Easing.OutCubic }
            }
            readonly property int sizeDuration: Motion.reduced ? theme.animation.normal
                : theme.animation.morph

            opacity: (Motion.reduced ? fadeIn
                : plate.expanded ? Math.min(1, fadeIn * 1.4)
                : Math.min(1, Math.max(0, Math.pow(curLength / fullLength, 3))))
                * plate.springFade * root.bootFade

            // Hybrid (lift) spring: the notch's overshoot on a full-size
            // plate, pinned to the screen edge. Starts squashed and settles
            // with the same OutBack curve and duration as the size morph.
            property bool springSnap: false
            property real springScale: 1
            property real springFade: 1
            Behavior on springScale {
                enabled: !plate.springSnap
                NumberAnimation { duration: plate.sizeDuration; easing.type: Motion.reduced ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 0.9 }
            }
            Behavior on springFade {
                enabled: !plate.springSnap
                NumberAnimation { duration: plate.sizeDuration; easing.type: Easing.OutCubic }
            }
            transform: Scale {
                origin.x: root.vertical ? (root.dockEdge === "right" ? plate.width : 0) : plate.width / 2
                origin.y: root.vertical ? plate.height / 2 : plate.height
                xScale: plate.springScale
                yScale: plate.springScale
            }
            // rising: the hidden part also fades in on the notch ramp.
            function spring(rising) {
                if (Motion.reduced) return
                plate.springSnap = true
                plate.springScale = 0.94
                plate.springFade = rising ? 0.55 : 1
                plate.springSnap = false
                plate.springScale = 1
                plate.springFade = 1
            }

            Behavior on width {
                enabled: !plate.snap && !root.booting
                NumberAnimation { duration: plate.sizeDuration; easing.type: Motion.reduced ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 0.9 }
            }
            Behavior on height {
                enabled: !plate.snap && !root.booting
                NumberAnimation { duration: plate.sizeDuration; easing.type: Motion.reduced ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 0.9 }
            }

            NotchShape {
                anchors.fill: parent
                visible: root.background === "notch" && !morphBody.active
                vertical: root.vertical
                flip: root.dockEdge === "right"
                fillColor: theme.colors.notch
                flare: theme.notch.flare
                bottomRadius: theme.radius.lg
            }

            Rectangle {
                anchors.fill: parent
                visible: root.background === "island" && !morphBody.active
                radius: theme.radius.xl
                color: theme.colors.notch
            }

            // "none": no background while expanded; the collapsed pill keeps
            // a small floating handle so there is still something to grab.
            Rectangle {
                anchors.fill: parent
                visible: root.background === "none" && !plate.expanded
                radius: theme.radius.pill
                color: theme.colors.notch
            }

            MouseArea {
                id: plateMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.RightButton
                onEntered: {
                    root.plateHovered = true
                    root.raise()
                }
                onExited: {
                    root.plateHovered = false
                    root.scheduleLower()
                }
                onPressed: mouse => {
                    const p = plateMouse.mapToItem(null, mouse.x, mouse.y)
                    root.openPlateMenu(p.x, p.y)
                }
            }

            Grid {
                id: row

                x: (parent.width - width) / 2
                y: (parent.height - height) / 2
                columns: root.vertical ? 1 : Math.max(1, root.rowItems.length)
                spacing: Math.max(0, Math.round(root.prefs.values.dockAppSpacing || 0))

                // Passive hover tracker for the magnification wave: sees the
                // cursor without stealing hover from the tiles themselves.
                HoverHandler {
                    id: rowHover
                }

                Repeater {
                    id: rowRepeater
                    model: root.rowItems

                    delegate: Item {
                        id: cell

                        required property var modelData
                        required property int index

                        readonly property bool isSep: modelData.kind === "sep"
                        readonly property bool sepDraggable: modelData.raw !== undefined

                        property real dragX: 0
                        property real dragY: 0

                        z: dragX !== 0 || dragY !== 0 ? 3 : 0
                        transform: Translate { x: cell.dragX; y: cell.dragY }

                        width: root.vertical ? root.tileHeight : (isSep ? root.sepSize : root.tileSize)
                        height: root.vertical ? (isSep ? root.sepSize : root.tileSize) : root.tileHeight

                        Rectangle {
                            anchors.fill: parent
                            visible: cell.isSep && root.dropIndex === cell.index
                            border.color: theme.colors.accent
                            border.width: 1
                            radius: 4
                            color: "transparent"
                        }

                        Rectangle {
                            visible: cell.isSep
                            // Divider runs across the dock axis: vertical
                            // line on a horizontal dock, horizontal on a
                            // vertical dock.
                            width: root.vertical ? Math.round(root.iconSize * 0.6) : 1
                            height: root.vertical ? 1 : Math.round(root.iconSize * 0.6)
                            anchors.centerIn: parent
                            color: theme.colors.outlineVariant
                        }

                        MouseArea {
                            id: sepTap
                            anchors.fill: parent
                            // Half the gap on each side too: the line itself is
                            // only a few pixels wide, hard to hit.
                            anchors.leftMargin: root.vertical ? 0 : -row.spacing / 2
                            anchors.rightMargin: anchors.leftMargin
                            anchors.topMargin: root.vertical ? -row.spacing / 2 : 0
                            anchors.bottomMargin: anchors.topMargin
                            enabled: cell.isSep
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            hoverEnabled: true
                            cursorShape: cell.sepDraggable ? Qt.PointingHandCursor : Qt.ArrowCursor
                            preventStealing: cell.sepDraggable

                            property bool dragging: false
                            property point start: Qt.point(0, 0)

                            function settle() {
                                dragging = false
                                cell.dragX = 0
                                cell.dragY = 0
                            }

                            // Window coordinates, as in DockTile: the cell moves
                            // while dragged, so mouse.x would chase itself.
                            function pointer(event) { return mapToItem(null, event.x, event.y) }

                            onPressed: mouse => {
                                start = pointer(mouse)
                                dragging = false
                            }
                            onPositionChanged: mouse => {
                                if (!(mouse.buttons & Qt.LeftButton) || !cell.sepDraggable) return
                                const at = pointer(mouse)
                                const dx = at.x - start.x
                                const dy = at.y - start.y
                                if (!dragging && Math.abs(dx) < 8 && Math.abs(dy) < 8) return
                                dragging = true
                                cell.dragX = root.vertical ? 0 : dx
                                cell.dragY = root.vertical ? dy : 0
                                root.dragOver(cell.index, dx, dy)
                            }
                            onReleased: mouse => {
                                const dx = cell.dragX
                                const dy = cell.dragY
                                const dragged = dragging
                                const p = mapToItem(cell, mouse.x, mouse.y)
                                settle()
                                if (dragged) root.dragEnd(cell.modelData, cell.index, dx, dy)
                                else if (mouse.button === Qt.RightButton) root.openMenu(cell.modelData, cell, p.x, p.y)
                            }
                            onCanceled: settle()
                            onContainsMouseChanged: root.sepHoverCount = Math.max(0,
                                root.sepHoverCount + (containsMouse ? 1 : -1))
                            Component.onDestruction: if (containsMouse)
                                root.sepHoverCount = Math.max(0, root.sepHoverCount - 1)
                        }

                        DockTile {
                            anchors.fill: parent
                            visible: !cell.isSep
                            item: cell.modelData
                            iconSize: root.iconSize
                            vertical: root.vertical
                            flip: root.dockEdge === "right"
                            magnify: root.prefs.values.dockMagnify !== false
                            magnification: root.waveAt(root.vertical ? cell.y + cell.height / 2 : cell.x + cell.width / 2)
                            hovered: root.hoveredKey === cell.modelData.key
                            neighbour: root.hoveredIndex >= 0 && Math.abs(cell.index - root.hoveredIndex) === 1
                            running: cell.modelData.running === true
                            active: cell.modelData.active === true
                            dotStyle: root.prefs.values.dockDotStyle || "dot"
                            dotColor: root.prefs.values.dockDotColor || ""
                            indicatorEnabled: root.prefs.values.dockIndicatorEnabled !== false
                            indicatorOffset: root.indicatorLane
                            indicatorRoom: root.indicatorRoom
                            iconSource: cell.modelData.iconSource || ""
                            dragEnabled: cell.modelData.raw !== undefined
                            dropTarget: root.dropIndex === cell.index

                            onEntered: root.hover(cell.modelData, cell)
                            onExited: root.unhover(cell.modelData)
                            onActivated: root.activate(cell.modelData)
                            onNewWindow: root.newWindow(cell.modelData)
                            onMenuRequested: (mpx, mpy) => root.openMenu(cell.modelData, cell, mpx, mpy)
                            onDragMoved: (dx, dy) => root.dragOver(cell.index, dx, dy)
                            onDragFinished: (dx, dy) => root.dragEnd(cell.modelData, cell.index, dx, dy)
                        }
                    }
                }
            }
        }


        DockBubble {
            text: root.hoveredName
            shown: root.hoveredKey.length > 0 && !root.menuOpen && !root.folderOpen && !root.previewShown
                   && root.prefs.values.dockTitleEnabled !== false
            titlesEnabled: root.prefs.values.dockTitleEnabled !== false
            followTheme: root.prefs.values.dockTitleFollowTheme !== false
            bgColor: String(root.prefs.values.dockTitleBgColor || "")
            bgAlpha: 1 - Math.max(0, Math.min(100, root.prefs.values.dockTitleBgTransparency || 0)) / 100
            borderColor: String(root.prefs.values.dockTitleBorderColor || "")
            borderAlpha: 1 - Math.max(0, Math.min(100, root.prefs.values.dockTitleBorderTransparency || 0)) / 100
            textColor: String(root.prefs.values.dockTitleTextColor || "")
            textAlpha: 1 - Math.max(0, Math.min(100, root.prefs.values.dockTitleTextTransparency || 0)) / 100
            vertical: root.vertical
            flip: root.dockEdge === "right"
            // Horizontal: centered over the hovered tile, just above the plate.
            // Vertical: vertically centered beside the tile, on the screen side.
            x: root.vertical
               ? (root.dockEdge === "left"
                  ? plate.x + plate.width + 18
                  : Math.max(root.pad, plate.x - width - 18))
               : Math.max(root.pad, Math.min(root.hoveredTileX - width / 2,
                                            surface.width - width - root.pad))
            y: root.vertical
               ? Math.max(root.pad, Math.min(root.hoveredTileY - height / 2,
                                            surface.height - height - root.pad))
               : plate.y - height - 18
        }

        LauncherMenu {
            id: menuPanel
            // Paint above the launcher panel (declared later in this
            // surface with equal z), so a right-click menu over the open
            // launcher is never clipped by the panel card.
            z: 1
            items: root.menuItems
            shown: root.menuOpen
            maxHeight: root.targetScreen
                ? Math.round(root.targetScreen.height / 3) : 280
            // Open at the exact click point; flip left/up only if the menu
            // would clip a screen edge. Clamped inside surface bounds.
            x: Math.max(8, Math.min(
                root.menuAnchorX + width > surface.width - 8
                    ? root.menuAnchorX - width - 8
                    : root.menuAnchorX,
                surface.width - width - 8))
            y: Math.max(8, Math.min(
                root.menuAnchorY + height > surface.height - 8
                    ? root.menuAnchorY - height - 8
                    : root.menuAnchorY,
                surface.height - height - 8))
            onPicked: id => root.pickMenu(id)
            onStepped: (id, delta) => root.stepMenu(id, delta)
        }

        DockFolder {
            id: folderPanel
            folder: root.folderItem
            shown: root.folderOpen
            iconSize: root.prefs.values.dockFolderIconSize || 48
            columns: root.prefs.values.dockFolderColumns || 4
            rows: root.prefs.values.dockFolderRows || 3
            // Island: centered on the free axis, beside/above the plate,
            // clamped inside surface bounds (no hardcoded screen positions).
            x: Math.max(8, Math.min(root.folderX, surface.width - width - 8))
            y: Math.max(8, Math.min(root.folderY, surface.height - height - 8))
            onPicked: app => {
                root.closeFolder()
                Launch.app(app.entry)
            }
        }

    }

    // ---- window previews window -------------------------------------
    // Its own Overlay surface, like the launcher, so showing previews never
    // swaps the dock surface's layer (hybrid stays exactly as it is).
    PanelWindow {
        id: previewWindow
        screen: root.targetScreen

        // Stays mapped like launcherWindow; while hidden its input mask is
        // empty. Mapping a new surface on every hover was a visible stutter.
        visible: root.enabled && root.targetScreen !== null
        anchors {
            left: true
            right: true
            top: true
            bottom: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "eidos-dock-v2-previews"

        mask: Region {
            x: Math.round(previewPanel.x)
            y: Math.round(previewPanel.y)
            width: root.previewShown ? Math.round(previewPanel.width) : 0
            height: root.previewShown ? Math.round(previewPanel.height) : 0
        }

        DockPreviews {
            id: previewPanel
            readonly property real screenW: root.targetScreen ? root.targetScreen.width : 0
            readonly property real screenH: root.targetScreen ? root.targetScreen.height : 0
            readonly property int gap: 10

            shown: root.previewShown
            windows: root.previewWindows
            appName: root.previewItem ? String(root.previewItem.name || "") : ""
            iconSource: root.previewItem ? String(root.previewItem.iconSource || "") : ""
            thumbDir: root.previewDir
            ready: root.previewReady
            maxColumns: Math.max(1, Math.floor((screenW - 32) / (cardWidth + theme.spacing.sm)))
            transformOrigin: root.vertical
                ? (root.dockEdge === "right" ? Item.Right : Item.Left) : Item.Bottom

            // Above the hovered icon on a bottom dock, beside it on a side
            // dock; always clamped inside the screen.
            x: root.vertical
                ? (root.dockEdge === "right" ? plate.x - width - gap : plate.x + plate.width + gap)
                : Math.max(8, Math.min(root.previewAnchorX - width / 2, screenW - width - 8))
            y: root.vertical
                ? Math.max(8, Math.min(root.previewAnchorY - height / 2, screenH - height - 8))
                : plate.y - height - gap

            onActivated: id => {
                root.closePreview()
                dockModel.activateWindow(id)
            }
            onCloseRequested: id => dockModel.closeWindow(id)
        }
    }

    // ---- dedicated launcher window ---------------------------------
    // Static Overlay layer + its own Region mask, mirroring Notch.qml's
    // static window setup: the dock surface mask no longer recomputes
    // per frame while the launcher opens or closes, and the launcher no
    // longer rides the Overlay <-> Bottom layer flip.
    PanelWindow {
        id: launcherWindow

        screen: root.targetScreen
        visible: root.enabled && root.targetScreen !== null
        anchors {
            left: true
            right: true
            top: true
            bottom: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.launcherOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        WlrLayershell.namespace: "eidos-dock-v2-launcher"

        mask: Region {
            Region {
                x: Math.round(launcherPanel.x)
                y: Math.round(launcherPanel.y)
                width: (root.launcherOpen || root.launcherClosing)
                    ? Math.round(launcherPanel.width) : 0
                height: (root.launcherOpen || root.launcherClosing)
                    ? Math.round(launcherPanel.height) : 0
            }
            Region {
                x: Math.round(root.launcherView ? root.launcherView.appMenuWindowRect.x : 0)
                y: Math.round(root.launcherView ? root.launcherView.appMenuWindowRect.y : 0)
                width: root.launcherView && root.launcherView.menuIndex >= 0
                    ? Math.round(root.launcherView.appMenuWindowRect.width) : 0
                height: root.launcherView && root.launcherView.menuIndex >= 0
                    ? Math.round(root.launcherView.appMenuWindowRect.height) : 0
            }
            Region {
                x: Math.round(root.launcherView ? root.launcherView.bgMenuWindowRect.x : 0)
                y: Math.round(root.launcherView ? root.launcherView.bgMenuWindowRect.y : 0)
                width: root.launcherView && root.launcherView.bgMenuOpen
                    ? Math.round(root.launcherView.bgMenuWindowRect.width) : 0
                height: root.launcherView && root.launcherView.bgMenuOpen
                    ? Math.round(root.launcherView.bgMenuWindowRect.height) : 0
            }
        }

        // ---- V2 app menu panel ------------------------------------------
        // One morphing panel above the plate. Notch style necks into the
        // plate with flare shoulders (short docks: the panel is wider than
        // the plate; long docks: the launcher morphs out of it). Island and
        // none float a rounded (or bare) panel a gap above the plate.
        Item {
            id: launcherPanel

            readonly property real viewWidth: root.launcherView && root.launcherView.panelWidth !== undefined
                ? root.launcherView.panelWidth : 0
            readonly property real viewHeight: root.launcherView ? root.launcherView.implicitHeight : 0
            readonly property real plateFloor: plate.fullLength < viewHeight && !root.morphMode
                ? plate.fullLength : 0
            readonly property real fullWidth: Math.max(
                viewWidth + theme.spacing.lg * 2, plateFloor)
            readonly property real fullHeight: viewHeight + theme.spacing.lg * 2
            // The notch shoulders only make sense above a horizontal plate;
            // on side docks the panel falls back to the island look.
            readonly property bool notchStyle: root.launcherStyle === "notch" && !root.vertical

            // p77: the whole container fades on root's settle curve (p70) —
            // no layer toggle, no separate close dissolve.
            opacity: Motion.reduced ? root.settle : (root.launcherOpen ? Math.min(1, root.settle * 1.4) : Math.min(1, Math.max(0, fullWidth > 0 ? Math.pow(width / fullWidth, 3) : 0)))
            visible: root.launcherOpen || root.launcherClosing
            // Clip the fixed-size content while morphing; at rest the
            // launcher menus must stay free to overhang the panel.
            clip: width < fullWidth - 0.5 || height < fullHeight - 0.5
            // Live geometry from the panel's own width/height; sits beside a
            // side dock (vertically centred) or above a bottom dock.
            x: root.dockEdge === "right"
                ? Math.max(8, plate.x - width - (root.morphMode ? 0 : 18))
                : root.dockEdge === "left"
                    ? Math.min(surface.width - width - 8, plate.x + plate.width + (root.morphMode ? 0 : 18))
                    : Math.round((surface.width - width) / 2)
            y: root.dockEdge === "bottom"
                ? Math.max(8, plate.y - height - (notchStyle ? 0 : 18))
                : Math.max(8, Math.round((surface.height - height) / 2))

            width: root.launcherOpen && fullWidth > 0 ? fullWidth : Math.min(88, fullWidth)
            height: root.launcherOpen && fullHeight > 0 ? fullHeight : Math.min(32, fullHeight)

            Behavior on width {
                NumberAnimation { duration: Motion.reduced ? theme.animation.normal : (root.launcherOpen ? theme.animation.morph : 560); easing.type: Motion.reduced ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 0.9 }
            }
            Behavior on height {
                NumberAnimation { duration: Motion.reduced ? theme.animation.normal : (root.launcherOpen ? theme.animation.morph : 560); easing.type: Motion.reduced ? Easing.OutQuad : Easing.OutBack; easing.overshoot: 0.9 }
            }

            Shape {
                id: panelBody
                visible: launcherPanel.notchStyle && !root.morphMode
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                readonly property real corner: theme.radius.lg
                readonly property real flare: theme.notch.flare
                readonly property real neck: root.plateSpan > 0 ? Math.min(root.plateSpan, width) : width
                readonly property real shoulder: Math.max(0.01, (width - neck) / 2)
                readonly property real side: Math.max(0.01, Math.min(corner, height / 2))
                readonly property real shoulderY: Math.max(side, height - flare)
                ShapePath {
                    strokeWidth: -1
                    fillColor: Qt.rgba(theme.colors.notch.r, theme.colors.notch.g, theme.colors.notch.b, theme.colors.notch.a)
                    startX: panelBody.side
                    startY: 0
                    PathArc { x: 0; y: panelBody.side; radiusX: panelBody.side; radiusY: panelBody.side; direction: PathArc.Counterclockwise }
                    PathLine { x: 0; y: panelBody.shoulderY }
                    PathArc { x: panelBody.shoulder; y: panelBody.height; radiusX: panelBody.shoulder; radiusY: panelBody.flare; direction: PathArc.Counterclockwise }
                    PathLine { x: panelBody.width - panelBody.shoulder; y: panelBody.height }
                    PathArc { x: panelBody.width; y: panelBody.shoulderY; radiusX: panelBody.shoulder; radiusY: panelBody.flare; direction: PathArc.Counterclockwise }
                    PathLine { x: panelBody.width; y: panelBody.side }
                    PathArc { x: panelBody.width - panelBody.side; y: 0; radiusX: panelBody.side; radiusY: panelBody.side; direction: PathArc.Counterclockwise }
                    PathLine { x: panelBody.side; y: 0 }
                }
            }

            Rectangle {
                anchors.fill: parent
                visible: !launcherPanel.notchStyle && root.background !== "none" && !root.morphMode
                radius: theme.radius.xl
                color: Qt.rgba(theme.colors.notch.r, theme.colors.notch.g, theme.colors.notch.b, theme.colors.notch.a)
            }

            Item {
                id: panelContent
                // p78: pinned to the full-open card box and centred — never
                // reflows with the collapsing card (Notch.qml behaviour);
                // launcherPanel clips the overflow while morphing.
                width: launcherPanel.fullWidth
                height: launcherPanel.fullHeight
                anchors.centerIn: parent
                // p69: fade + swell copied verbatim from the top-bar launcher
                // page (LazyPage), flipped to the dock's bottom edge.
                property real settle: root.settle
                opacity: Motion.reduced ? settle : Math.min(1, settle * 1.4)
                transform: [
                    Scale {
                        origin.x: panelContent.width / 2
                        origin.y: panelContent.height   // bottom-anchored: dock edge
                        xScale: Motion.reduced ? 1 : 0.92 + 0.08 * panelContent.settle
                        yScale: xScale
                    },
                    Translate { y: Motion.reduced ? 0 : (panelContent.settle - 1) * 22 }   // flipped: up on close
                ]
                Loader {
                    id: viewLoader
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: theme.spacing.lg
                    width: parent.width - theme.spacing.lg * 2
                    active: root.launcherOpen || root.launcherClosing
                    opacity: 1   // p69: the content Item fades for the group
                    visible: root.launcherOpen || root.launcherClosing
                    sourceComponent: launcherViewComponent
                }
            }
        }
    }

    Component {
        id: launcherViewComponent

        LauncherView {
            prefs: root.prefs
            stats: sysStats
            searchAtBottom: true
            folderSupport: true
            surfaceWidth: surface.width
            surfaceHeight: surface.height
            maxWidth: root.targetScreen
                ? Math.round(root.targetScreen.width * 0.94) : 800
            maxHeight: root.targetScreen
                ? Math.round(root.targetScreen.height - 48 - root.plateThickness - theme.spacing.lg * 2)
                : 600
            onDismissed: root.closeLauncher()
            // Mutual exclusion, launcher -> dock: when the launcher's app
            // or bg menu opens, dismiss the dock menu (and its target).
            // The catcher's outside-click handler runs on real clicks only,
            // so this state change cannot cancel the newly opened menu.
            Connections {
                target: root.launcherView
                function onContextMenuOpenChanged() {
                    const lv = root.launcherView
                    if (lv && lv.contextMenuOpen) root.closeMenu()
                }
            }
            onSettingsRequested: {
                root.closeLauncher()
                Quickshell.execDetached(["qs", "-c", "eidos", "ipc", "call", "notch", "settings"])
            }
        }
    }

    // Tell the top bar where the plate is, so its click-outside cover lets
    // clicks on the dock through (Peek at desktop works on the first click).
    Binding {
        target: MenuBus
        property: "dockRect"
        value: {
            void plate.x; void plate.y; void plate.width; void plate.height
            if (!root.enabled || !plate.visible || root.stowed) return Qt.rect(0, 0, 0, 0)
            const o = plate.mapToItem(null, 0, 0)
            return Qt.rect(o.x, o.y, plate.width, plate.height)
        }
    }
    Binding { target: MenuBus; property: "dockScreen"; value: root.targetScreen }

    // Click-outside catcher. It sits on Top; the dock surface sits on
    // Overlay whenever a popup or the app menu is open, so clicks on the
    // plate and popups reach the dock first and everything else closes them.
    PanelWindow {
        id: catcher
        screen: root.targetScreen

        visible: root.enabled && root.targetScreen !== null
            && (root.menuOpen || root.folderOpen || root.launcherOpen
                || root.launcherClosing)
        anchors {
            left: true
            right: true
            top: true
            bottom: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "eidos-dock-v2-outside"

        MouseArea {
            anchors.fill: parent
            // Any button closes it: a right or middle click outside used to
            // land here and do nothing, leaving the launcher or folder open.
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onPressed: {
                // A launcher context menu stays open on outside clicks: the
                // menu closes, the launcher itself remains until a second
                // outside click.
                const lv = root.launcherView
                const menuWasOpen = lv && lv.contextMenuOpen
                root.closeMenu()
                root.closeFolder()
                if (menuWasOpen && lv)
                    lv.closeMenu()
                if (!menuWasOpen)
                    root.closeLauncher()
            }
        }
    }

    // ---- reveal strips ---------------------------------------------------
    PanelWindow {
        id: stripBottom
        screen: root.targetScreen

        visible: root.revealActive && root.revealBottom
        anchors {
            left: true
            right: true
            top: true
            bottom: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "eidos-dock-reveal"

        // Zone geometry tracks the plate's resting footprint (fullLength is
        // model-derived and bounce-free), never the surface or the screen.
        readonly property real zoneW: Math.max(root.tileSize, Math.round(plate.fullLength))
        readonly property real zoneX: Math.round((root.targetScreen.width - zoneW) / 2)
        readonly property real bandTop: root.targetScreen.height - root.revealHeight

        mask: Region {
            item: null
            x: stripBottom.zoneX
            y: stripBottom.bandTop
            width: stripBottom.zoneW
            height: root.revealHeight
        }

        MouseArea {
            x: stripBottom.zoneX
            y: stripBottom.bandTop
            width: stripBottom.zoneW
            height: root.revealHeight
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onEntered: {
                root.followEdge = "bottom"
                root.stripBottomHovered = true
                root.raise()
                stripSafety.restart()
            }
            onPositionChanged: {
                root.followEdge = "bottom"
                root.stripBottomHovered = true
                root.raise()
                stripSafety.restart()
            }
            onExited: {
                root.stripBottomHovered = false
                root.scheduleLower()
            }
        }
    }

    PanelWindow {
        id: stripLeft
        screen: root.targetScreen

        visible: root.revealActive && root.revealLeft
        anchors {
            left: true
            right: true
            top: true
            bottom: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "eidos-dock-reveal"

        readonly property real zoneH: Math.max(root.tileSize, Math.round(plate.fullLength))
        readonly property real zoneY: Math.round((root.targetScreen.height - zoneH) / 2)

        mask: Region {
            x: 0
            y: stripLeft.zoneY
            width: root.revealHeight
            height: stripLeft.zoneH
        }

        MouseArea {
            x: 0
            y: stripLeft.zoneY
            width: root.revealHeight
            height: stripLeft.zoneH
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onEntered: {
                root.followEdge = "left"
                root.stripLeftHovered = true
                root.raise()
                stripSafety.restart()
            }
            onPositionChanged: root.raise()
            onExited: {
                root.stripLeftHovered = false
                root.scheduleLower()
            }
        }
    }

    PanelWindow {
        id: stripRight
        screen: root.targetScreen

        visible: root.revealActive && root.revealRight
        anchors {
            left: true
            right: true
            top: true
            bottom: true
        }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "eidos-dock-reveal"

        readonly property real zoneH: Math.max(root.tileSize, Math.round(plate.fullLength))
        readonly property real zoneY: Math.round((root.targetScreen.height - zoneH) / 2)

        mask: Region {
            x: root.targetScreen.width - root.revealHeight
            y: stripRight.zoneY
            width: root.revealHeight
            height: stripRight.zoneH
        }

        MouseArea {
            x: root.targetScreen.width - root.revealHeight
            y: stripRight.zoneY
            width: root.revealHeight
            height: stripRight.zoneH
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onEntered: {
                root.followEdge = "right"
                root.stripRightHovered = true
                root.raise()
                stripSafety.restart()
            }
            onPositionChanged: root.raise()
            onExited: {
                root.stripRightHovered = false
                root.scheduleLower()
            }
        }
    }
}
