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
        const aw = Math.round((r.width - GAP) * (node.ratio || 0.5));
        place(node.a, { x: r.x, y: r.y, width: aw, height: r.height }, out);
        place(node.b, { x: r.x + aw + GAP, y: r.y, width: r.width - aw - GAP, height: r.height }, out);
    } else {
        const ah = Math.round((r.height - GAP) * (node.ratio || 0.5));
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
// Loaded by tiling.qml, which calls start() once, toggle() and floatFront() from
// its shortcuts, and tick() every 16 ms while the clock is on. KWin's workspace is a context object
// here, so it is only touched inside functions.
var kw = null;          // KWin Workspace, handed over by init()
var MAXIMIZE_AREA = 2;
var spaces = {};        // "screen|desktop" -> { on, tree, output, desktop }
var where = new Map();  // window -> its space key
var home = new Map();   // window -> where it was before tiling
var floating = new Set();
var gone = new Set();    // closed windows: KWin can still list them for a moment
var wired = new Set();
var glides = new Map(); // window -> { from, to, t0 }
var settings = { reduced: false };

function keyOf(output, desktop) { return output.name + "|" + desktop.id }
function ours(w) { return String(w.resourceClass).indexOf("quickshell") >= 0 }
function tileable(w) {
    return w.normalWindow && !w.transient && !w.fullScreen && !w.minimized
        && w.moveable && w.resizeable && !ours(w) && !floating.has(w)
        && !w.onAllDesktops && w.desktops.length === 1 && !!w.output;
}
function wanted(w) {
    if (gone.has(w) || !tileable(w)) return null;
    var k = keyOf(w.output, w.desktops[0]);
    if (!spaces[k] || !spaces[k].on) return null;
    // Two windows to a screen: the rest stay floating until there is room.
    return where.get(w) === k || count(k) < MAX_TILES ? k : null;
}
var MAX_TILES = 2;
function count(k) {
    var n = 0;
    where.forEach(function (v) { if (v === k) n++ });
    return n;
}
// Room has opened up: the window that was in front takes it.
function fill() {
    Object.keys(spaces).forEach(function (k) {
        if (!spaces[k].on) return;
        kw.stackingOrder.slice().reverse().forEach(function (w) {
            if (!where.has(w) && wanted(w) === k) reconsider(w);
        });
    });
}
function area(s) { return kw.clientArea(MAXIMIZE_AREA, s.output, s.desktop) }
function box(r) { return { x: r.x, y: r.y, width: r.width, height: r.height } }

// Windows glide into place with the same spring as the Eidos panels
// (260 ms, damping 0.82). "Reduce motion" makes them snap instead.
var DAMPING = 0.82, SETTLE = 0.26, TOTAL = 0.3;
function spring(t) {
    var w0 = 4 / (DAMPING * SETTLE), s = Math.sqrt(1 - DAMPING * DAMPING), wd = w0 * s;
    return 1 - Math.exp(-DAMPING * w0 * t) * (Math.cos(wd * t) + DAMPING / s * Math.sin(wd * t));
}
function put(w, r) {
    var g = w.frameGeometry;
    if (!g) return;   // the window is already gone
    if (g.x === Math.round(r.x) && g.y === Math.round(r.y) && g.width === Math.round(r.width) && g.height === Math.round(r.height)) return;
    w.frameGeometry = { x: Math.round(r.x), y: Math.round(r.y), width: Math.round(r.width), height: Math.round(r.height) };
}
// Only the position glides. A window that is resized on every frame makes its
// app redraw each time and jitters, so the size changes once, at the start.
function glide(w, to) {
    if (!w.frameGeometry) { glides.delete(w); return }
    var from = box(w.frameGeometry);
    if (from.width !== to.width || from.height !== to.height) {
        from.width = to.width; from.height = to.height;
        if (!settings.reduced) put(w, from);
    }
    if (settings.reduced || (from.x === to.x && from.y === to.y && from.width === to.width && from.height === to.height)) {
        glides.delete(w);
        put(w, to);
        return;
    }
    glides.set(w, { from: from, to: to, t0: Date.now() });
    clock(true);
}
function tick() {
    glides.forEach(function (g, w) {
        var t = (Date.now() - g.t0) / 1000;
        if (t >= TOTAL) { glides.delete(w); put(w, g.to); return }
        var e = spring(t), f = g.from, o = g.to;
        put(w, { x: f.x + (o.x - f.x) * e, y: f.y + (o.y - f.y) * e, width: o.width, height: o.height });
    });
    if (glides.size === 0) clock(false);
}
var clock = function () {};
function setClock(fn) { clock = fn }
function setReduced(on) { settings.reduced = !!on }

function retile(k) {
    var s = spaces[k];
    if (!s || !s.on) return;
    layout(s.tree, area(s)).forEach(function (p) {
        if (p.w.fullScreen || p.w.minimized) return;
        glide(p.w, p.r);
    });
    publish();
}
// Eidos draws a pill handle in the gap of every two-window split on this
// desktop. It is told where they are, and answers with resize().
var notify = function () {};
function setNotify(fn) { notify = fn }
function publish() {
    var list = [];
    Object.keys(spaces).forEach(function (k) {
        var s = spaces[k];
        if (!s.on || s.desktop !== kw.currentDesktop || !s.tree || !s.tree.a || s.tree.a.a || s.tree.b.a) return;
        var r = layout(s.tree, area(s));
        if (r.length !== 2) return;
        var wa = r[0].w, wb = r[1].w;
        if (wa.minimized || wb.minimized || wa.fullScreen || wb.fullScreen || gone.has(wa) || gone.has(wb)) return;
        // Where the windows really are, so a pill never outlives its split.
        var fa = wa.frameGeometry, fb = wb.frameGeometry, a = r[0].r, b = r[1].r;
        if (Math.abs(fa.x - a.x) > 4 || Math.abs(fb.x - b.x) > 4 || Math.abs(fa.y - a.y) > 4) return;
        list.push(s.tree.dir === "h"
            ? { screen: String(s.output.name), dir: "h", x: a.x + a.width, y: a.y, w: b.x - a.x - a.width, h: a.height, x0: a.x, span: b.x + b.width - a.x, ratio: s.tree.ratio || 0.5 }
            : { screen: String(s.output.name), dir: "v", x: a.x, y: a.y + a.height, w: a.width, h: b.y - a.y - a.height, ratio: s.tree.ratio || 0.5 });
    });
    beating = list.length > 0;
    notify(JSON.stringify(list));
}
// While a pill is up, say so again every second: Eidos drops it if this stops.
var beating = false;
function beat() { if (beating) publish() }
// "screen|ratio": moves the split of that screen on the current desktop.
function resize(text) {
    var part = String(text).split("|"), ratio = Math.min(0.8, Math.max(0.2, parseFloat(part[1])));
    if (!(ratio > 0)) return;
    Object.keys(spaces).forEach(function (k) {
        var s = spaces[k];
        if (s.on && s.desktop === kw.currentDesktop && String(s.output.name) === part[0] && s.tree && s.tree.a) {
            s.tree.ratio = ratio;
            retile(k);
        }
    });
}
function leave(w, restore) {
    var k = where.get(w);
    if (k === undefined) return;
    where.delete(w);
    var s = spaces[k];
    if (s) { s.tree = remove(s.tree, w); retile(k) }
    var back = home.get(w);
    home.delete(w);
    if (restore && back && !w.fullScreen) glide(w, back);
}
function reconsider(w) {
    if (gone.has(w)) return;
    var want = wanted(w), now = where.has(w) ? where.get(w) : null;
    if (now === want) return;
    if (now !== null) leave(w, false);
    if (want === null) return;
    var s = spaces[want], front = kw.activeWindow;
    s.tree = insert(s.tree, w, front && where.get(front) === want ? front : null, area(s));
    where.set(w, want);
    home.set(w, box(w.frameGeometry));
    retile(want);
}
function wire(w) {
    if (wired.has(w)) return;
    wired.add(w);
    var again = function () { reconsider(w); fill() };
    w.minimizedChanged.connect(again);
    w.fullScreenChanged.connect(again);
    w.desktopsChanged.connect(again);
    w.outputChanged.connect(again);
    w.transientChanged.connect(again);
    // Dragging or resizing a tiled window snaps it back into its place.
    w.interactiveMoveResizeFinished.connect(function () { var k = where.get(w); if (k !== undefined) retile(k) });
}
function init(ws) { kw = ws }
function start() {
    kw.windowAdded.connect(function (w) { wire(w); reconsider(w) });
    kw.windowRemoved.connect(function (w) { gone.add(w); glides.delete(w); leave(w, false); floating.delete(w); wired.delete(w); fill() });
    kw.stackingOrder.forEach(wire);
    kw.currentDesktopChanged.connect(publish);
}
function toggle() {
    var front = kw.activeWindow;
    var output = front && front.output && !ours(front) ? front.output : kw.activeScreen;
    var desktop = kw.currentDesktop, k = keyOf(output, desktop);
    var s = spaces[k] || (spaces[k] = { on: false, tree: null, output: output, desktop: desktop });
    s.on = !s.on;
    if (s.on) {
        s.tree = null;
        kw.stackingOrder.slice().reverse().forEach(function (w) { if (wanted(w) === k) reconsider(w) });
    } else {
        Array.from(where.keys()).forEach(function (w) { if (where.get(w) === k) leave(w, true) });
        s.tree = null;
    }
    publish();
}
function floatFront() {
    var w = kw.activeWindow;
    if (!w || ours(w)) return;
    if (floating.has(w)) { floating.delete(w); reconsider(w) }
    else { floating.add(w); leave(w, true); fill() }
}
