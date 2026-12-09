const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));

/* reveal on scroll */
const io = new IntersectionObserver(es => es.forEach(e => {
  if (!e.isIntersecting) return;
  e.target.classList.add("in");
  if (e.target.matches(".nums,.gauge")) $$("b", e.target).forEach(count);
  io.unobserve(e.target);
}), { threshold: .15 });
$$(".sec > *, .tile, .keys li, .nums>div, .check").forEach((el, i) => { el.classList.add("rv"); el.style.setProperty("--i", el.matches(".tile,.keys li,.nums>div") ? [...el.parentNode.children].indexOf(el) : 0); io.observe(el); });

function count(b) {
  const to = +b.dataset.to, dec = +(b.dataset.dec || 0), pre = b.dataset.pre || "", suf = b.dataset.suf || "";
  if (reduce) { b.textContent = pre + to.toFixed(dec) + suf; return; }
  const t0 = performance.now(), dur = 1600;
  (function f(t) { const p = clamp((t - t0) / dur), e = 1 - Math.pow(1 - p, 4); b.textContent = pre + (to * e).toFixed(dec) + suf; if (p < 1) requestAnimationFrame(f); })(t0);
}

/* ---------- navbar: fixed at the top ---------- */
const nav = $("#nav");
const links = $$("#links a");
const slide = document.createElement("i"); slide.className = "slide"; $("#links").prepend(slide);
const park = a => { if (!a) { slide.style.opacity = 0; return; } slide.style.width = a.offsetWidth + "px"; slide.style.transform = `translateX(${a.offsetLeft}px)`; slide.style.opacity = 1; };
const rest = () => park($("#links a.on"));
links.forEach(a => a.addEventListener("mouseenter", () => park(a)));
$("#links").addEventListener("mouseleave", rest);
const so = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) links.forEach(a => a.classList.toggle("on", a.getAttribute("href") === "#" + e.target.id)); if (!$("#links:hover")) rest(); }), { rootMargin: "-45% 0px -50% 0px" });
$$("main section[id]").forEach(x => so.observe(x));

/* progress bar and hero screenshot growing as you scroll */
const prog = $("#progress"), stage = $("#stage");
function onScroll() {
  const max = document.documentElement.scrollHeight - innerHeight;
  prog.style.transform = `scaleX(${max > 0 ? scrollY / max : 0})`;
}
addEventListener("scroll", onScroll, { passive: true }); onScroll();

$$(".cp").forEach(btn => btn.addEventListener("click", async () => {
  try { await navigator.clipboard.writeText(btn.dataset.c); btn.textContent = "Copied"; } catch { btn.textContent = "Press Ctrl+C"; }
  setTimeout(() => btn.textContent = "Copy", 1600);
}));

/* shortcut keycaps light up when you press the real key */
const keyName = k => ({ meta: "win", os: "win" }[k.toLowerCase()] || k.toLowerCase());
// keys: on-screen keyboard
{
  const combos = {
    launcher: ["App menu", ["win"], "Win"], controls: ["Quick settings", ["win", "n"], "Win + N"], clipboard: ["Clipboard", ["win", "v"], "Win + V"],
    stopwatch: ["Timer", ["win", "shift", "t"], "Win + Shift + T"], wallpaper: ["Wallpapers", ["win", "shift", "w"], "Win + Shift + W"]
  };
  const order = Object.keys(combos), chips = $$(".kc"), keys = $$(".kbd .k[data-key]"), board = $(".kboard");
  let cur = "launcher", timer, hover = false, t2;
  const show = k => {
    cur = k; const [name, ks, label] = combos[k];
    $("#kname").textContent = name; $("#kcombo").textContent = label; $("#kcmd").textContent = "eidos.sh " + k;
    chips.forEach(c => c.classList.toggle("on", c.dataset.k === k));
    keys.forEach(x => x.classList.remove("hot")); clearTimeout(t2);
    const mods = ks.slice(0, -1), last = ks[ks.length - 1];
    keys.forEach(x => { if (mods.includes(x.dataset.key)) x.classList.add("hot"); });
    t2 = setTimeout(() => keys.forEach(x => { if (x.dataset.key === last) x.classList.add("hot"); }), mods.length ? 260 : 0);
  };
  const run = () => { clearInterval(timer); if (!reduce) timer = setInterval(() => { if (!hover) show(order[(order.indexOf(cur) + 1) % order.length]); }, 3200); };
  chips.forEach(c => c.addEventListener("click", () => { show(c.dataset.k); run(); }));
  board.addEventListener("pointerenter", () => hover = true); board.addEventListener("pointerleave", () => hover = false);
  const map = { n: "controls", v: "clipboard", t: "stopwatch", w: "wallpaper", meta: "launcher" };
  addEventListener("keydown", e => { if (e.ctrlKey || e.altKey) return; const k = map[e.key.toLowerCase()]; if (k) { show(k); run(); } });
  show("launcher"); run();
}

/* feed each gauge its value as a CSS variable */
$$("[data-p]").forEach(el => { el.style.setProperty("--p", el.dataset.p); el.style.setProperty("--o", (113.1 * (1 - el.dataset.p)).toFixed(2)); });

// under the hood: login-to-shell steps light up the repo tree
{
  const hs = $$(".hs"), tn = $$(".tn"), hood = $(".hood");
  let cur = 1, timer, hover = false;
  const show = i => {
    cur = i;
    hs.forEach(b => b.classList.toggle("on", +b.dataset.i === i));
    tn.forEach(n => n.classList.toggle("on", n.dataset.s.split(" ").includes(String(i))));
  };
  const stop = () => clearInterval(timer);
  const run = () => { stop(); if (!reduce) timer = setInterval(() => { if (!hover) show(cur % hs.length + 1); }, 2600); };
  hs.forEach(b => b.addEventListener("click", () => { show(+b.dataset.i); run(); }));
  hood.addEventListener("pointerenter", () => hover = true); hood.addEventListener("pointerleave", () => hover = false);
  show(1);
  if (reduce) show(4);
  else if ("IntersectionObserver" in window) new IntersectionObserver(([e]) => { if (e.isIntersecting) run(); else stop(); }, { threshold: .2 }).observe(hood);
  else run();
}
