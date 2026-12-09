const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));

/* reveal on scroll */
const io = new IntersectionObserver(es => es.forEach(e => {
  if (!e.isIntersecting) return;
  e.target.classList.add("in");
  if (e.target.matches(".nums")) $$("b", e.target).forEach(count);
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
// keys: live shortcut demo
{
  const kb = $$(".kb"), pn = $$(".kstage .xp"), cmd = $("#kcmd"), deck = $(".kdeck");
  let cur = 0, timer, hover = false;
  const show = k => {
    cur = Math.max(0, kb.findIndex(b => b.dataset.k === k));
    kb.forEach((b, n) => { b.classList.remove("on"); if (n === cur) { void b.offsetWidth; b.classList.add("on"); } });
    pn.forEach(p => p.classList.toggle("on", p.dataset.k === kb[cur].dataset.k));
    cmd.textContent = "eidos.sh " + kb[cur].dataset.k;
  };
  const run = () => { clearInterval(timer); if (!reduce) timer = setInterval(() => { if (!hover) show(kb[(cur + 1) % kb.length].dataset.k); }, 3600); };
  kb.forEach(b => b.addEventListener("click", () => { show(b.dataset.k); run(); }));
  deck.addEventListener("pointerenter", () => hover = true); deck.addEventListener("pointerleave", () => hover = false);
  const map = { n: "controls", v: "clipboard", t: "stopwatch", w: "wallpaper", shift: "launcher", meta: "launcher" };
  addEventListener("keydown", e => { if (e.ctrlKey || e.altKey || e.metaKey && e.key !== "Meta") return; const k = map[e.key.toLowerCase()]; if (k) { show(k); run(); } });
  run();
}

/* feed each gauge its value as a CSS variable */
$$("[data-p]").forEach(el => { el.style.setProperty("--p", el.dataset.p); el.style.setProperty("--o", (113.1 * (1 - el.dataset.p)).toFixed(2)); });
