// A KWin script: tiles windows the way Hyprland's dwindle layout does.
// Off until you press Meta+Alt+T. Then every new window splits the one in
// front in half, along its longer side, and closing a window gives its space
// back to its neighbour. Meta+Alt+F lets one window float free (and back).
// Tiling is per screen and per virtual desktop. Turning it off puts the
// windows back where they were.

const GAP = 8;

// ---- layout, plain maths with no KWin in it (tested outside KWin) -----------
// A tree: a leaf holds a window, a split holds two children and a direction.
const leaf = w => ({ w: w });
function place(node, r, out) {
    if (!node.a) { out.push({ w: node.w, r: r }); return }
    if (node.dir === "h") {
        const aw = Math.round((r.width - GAP) / 2);
        place(node.a, { x: r.x, y: r.y, width: aw, height: r.height }, out);
        place(node.b, { x: r.x + aw + GAP, y: r.y, width: r.width - aw - GAP, height: r.height }, out);
    } else {
        const ah = Math.round((r.height - GAP) / 2);
        place(node.a, { x: r.x, y: r.y, width: r.width, height: ah }, out);
        place(node.b, { x: r.x, y: r.y + ah + GAP, width: r.width, height: r.height - ah - GAP }, out);
    }
}
function layout(tree, area) {
    const out = [];
    if (tree) place(tree, { x: area.x + GAP, y: area.y + GAP, width: area.width - 2 * GAP, height: area.height - 2 * GAP }, out);
    return out;
}
function find(node, w) {
    if (!node) return null;
    if (!node.a) return node.w === w ? node : null;
    return find(node.a, w) || find(node.b, w);
}
function lastLeaf(node) { return node.a ? lastLeaf(node.b) : node }
function replace(tree, old, now) {
    if (tree === old) return now;
    if (!tree.a) return tree;
    if (tree.a === old) tree.a = now; else if (tree.b === old) tree.b = now;
    else { tree.a = replace(tree.a, old, now); tree.b = replace(tree.b, old, now) }
    return tree;
}
function parentOf(tree, node) {
    if (!tree || !tree.a) return null;
    if (tree.a === node || tree.b === node) return tree;
    return parentOf(tree.a, node) || parentOf(tree.b, node);
}
// Adds w beside the window "beside" (or the last one when it is not in the tree).
function insert(tree, w, beside, area) {
    if (!tree) return leaf(w);
    const target = find(tree, beside) || lastLeaf(tree);
    const spot = layout(tree, area).filter(p => p.w === target.w)[0];
    const wide = spot ? spot.r.width >= spot.r.height : true;
    const split = { dir: wide ? "h" : "v", a: target, b: leaf(w) };
    return replace(tree, target, split);
}
function remove(tree, w) {
    const node = find(tree, w);
    if (!node) return tree;
    if (node === tree) return null;
    const parent = parentOf(tree, node);
    const sibling = parent.a === node ? parent.b : parent.a;
    return replace(tree, parent, sibling);
}

// ---- KWin --------------------------------------------------------------------
if (typeof workspace !== "undefined") {
    const spaces = {};        // "screen|desktop" -> { on, tree, output, desktop }
    const where = new Map();  // window -> its space key
    const home = new Map();   // window -> where it was before tiling
    const floating = new Set();
    const wired = new Set();

    const keyOf = (output, desktop) => output.name + "|" + desktop.id;
    const ours = w => String(w.resourceClass).indexOf("quickshell") >= 0;
    const tileable = w => w.normalWindow && !w.transient && !w.fullScreen && !w.minimized
        && w.moveable && w.resizeable && !ours(w) && !floating.has(w)
        && !w.onAllDesktops && w.desktops.length === 1 && !!w.output;
    const wanted = w => {
        if (!tileable(w)) return null;
        const k = keyOf(w.output, w.desktops[0]);
        return spaces[k] && spaces[k].on ? k : null;
    };
    const area = s => workspace.clientArea(KWin.MaximizeArea, s.output, s.desktop);
    const box = r => ({ x: r.x, y: r.y, width: r.width, height: r.height });

    function retile(k) {
        const s = spaces[k];
        if (!s || !s.on) return;
        for (const p of layout(s.tree, area(s))) {
            if (p.w.fullScreen || p.w.minimized) continue;
            p.w.frameGeometry = { x: p.r.x, y: p.r.y, width: p.r.width, height: p.r.height };
        }
    }
    function leave(w, restore) {
        const k = where.get(w);
        if (k === undefined) return;
        where.delete(w);
        const s = spaces[k];
        if (s) { s.tree = remove(s.tree, w); retile(k) }
        const back = home.get(w);
        home.delete(w);
        if (restore && back && !w.fullScreen) w.frameGeometry = { x: back.x, y: back.y, width: back.width, height: back.height };
    }
    function reconsider(w) {
        const want = wanted(w), now = where.has(w) ? where.get(w) : null;
        if (now === want) return;
        if (now !== null) leave(w, false);
        if (want === null) return;
        const s = spaces[want];
        const front = workspace.activeWindow;
        s.tree = insert(s.tree, w, front && where.get(front) === want ? front : null, area(s));
        where.set(w, want);
        home.set(w, box(w.frameGeometry));
        retile(want);
    }
    function wire(w) {
        if (wired.has(w)) return;
        wired.add(w);
        const again = () => reconsider(w);
        w.minimizedChanged.connect(again);
        w.fullScreenChanged.connect(again);
        w.desktopsChanged.connect(again);
        w.outputChanged.connect(again);
        w.transientChanged.connect(again);
        // Dragging or resizing a tiled window snaps it back into its place.
        w.interactiveMoveResizeFinished.connect(() => { const k = where.get(w); if (k !== undefined) retile(k) });
    }

    workspace.windowAdded.connect(w => { wire(w); reconsider(w) });
    workspace.windowRemoved.connect(w => { leave(w, false); floating.delete(w); wired.delete(w) });

    registerShortcut("EidosTilingToggle", "Eidos: tile windows on this screen and desktop", "Meta+Alt+T", () => {
        const front = workspace.activeWindow;
        const output = front && front.output && !ours(front) ? front.output : workspace.activeScreen, desktop = workspace.currentDesktop;
        const k = keyOf(output, desktop);
        const s = spaces[k] || (spaces[k] = { on: false, tree: null, output: output, desktop: desktop });
        s.on = !s.on;
        if (s.on) {
            s.tree = null;
            const here = workspace.stackingOrder.filter(w => wanted(w) === k);
            for (const w of here) reconsider(w);
        } else {
            for (const w of Array.from(where.keys())) if (where.get(w) === k) leave(w, true);
            s.tree = null;
        }
    });
    registerShortcut("EidosTilingFloat", "Eidos: float or tile the window in front", "Meta+Alt+F", () => {
        const w = workspace.activeWindow;
        if (!w || ours(w)) return;
        if (floating.has(w)) { floating.delete(w); reconsider(w) }
        else { floating.add(w); leave(w, true) }
    });

    for (const w of workspace.stackingOrder) wire(w);
}
