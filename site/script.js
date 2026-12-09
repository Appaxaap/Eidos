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
$$(".sec > *, .tile, .keys li, .nums>div").forEach((el, i) => { el.classList.add("rv"); el.style.setProperty("--i", el.matches(".tile,.keys li,.nums>div") ? [...el.parentNode.children].indexOf(el) : 0); io.observe(el); });

function count(b) {
  const to = +b.dataset.to, dec = +(b.dataset.dec || 0), pre = b.dataset.pre || "", suf = b.dataset.suf || "";
  if (reduce) { b.textContent = pre + to.toFixed(dec) + suf; return; }
  const t0 = performance.now(), dur = 1600;
  (function f(t) { const p = clamp((t - t0) / dur), e = 1 - Math.pow(1 - p, 4); b.textContent = pre + (to * e).toFixed(dec) + suf; if (p < 1) requestAnimationFrame(f); })(t0);
}

/* ---------- the notch navbar ---------- */
const notch = $("#notch"), clockEl = $("#nclock"), ring = $("#nring");
let hov = false, atTop = true, lastY = 0, up = false;
function setNotch() { notch.dataset.s = (hov || atTop || up) ? "open" : "idle"; }
function notchScroll() { atTop = scrollY < 120; up = scrollY < lastY && scrollY > 120; lastY = scrollY; setNotch(); }
notch.addEventListener("pointerenter", () => { hov = true; setNotch(); });
notch.addEventListener("pointerleave", () => { hov = false; setNotch(); });
notch.addEventListener("focusin", () => { hov = true; setNotch(); });
notch.addEventListener("focusout", () => { hov = false; setNotch(); });
const t12 = d => ((d.getHours() % 12) || 12) + ":" + String(d.getMinutes()).padStart(2, "0") + (d.getHours() < 12 ? " AM" : " PM");
function tick() { clockEl.textContent = t12(new Date()); }
tick(); setInterval(tick, 1000);
/* the little timer ring in the idle notch follows page progress */
function ringUpdate() { const max = document.documentElement.scrollHeight - innerHeight; ring.style.strokeDashoffset = String(44 * (1 - (max > 0 ? scrollY / max : 0))); }
addEventListener("scroll", ringUpdate, { passive: true }); ringUpdate();
/* intro: dot, pill, then open */
notch.dataset.s = "dot"; setTimeout(() => notch.dataset.s = "idle", 350); setTimeout(setNotch, 1500);
/* current section highlight */
const links = $$("#notch nav a");
const so = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) links.forEach(a => a.classList.toggle("on", a.getAttribute("href") === "#" + e.target.id)); }), { rootMargin: "-45% 0px -50% 0px" });
$$("main section[id]").forEach(x => so.observe(x));

/* progress bar and hero screenshot growing as you scroll */
const prog = $("#progress"), stage = $("#stage");
function onScroll() {
  const max = document.documentElement.scrollHeight - innerHeight;
  prog.style.transform = `scaleX(${max > 0 ? scrollY / max : 0})`;
  if (!reduce) stage.style.transform = `scale(${.94 + .06 * clamp(scrollY / 360)})`;
  notchScroll();
}
addEventListener("scroll", onScroll, { passive: true }); onScroll();

/* look tabs */
const look = $("#look"), lookText = $("#lookText");
$$(".tabs button").forEach(b => b.addEventListener("click", () => {
  if (b.classList.contains("on")) return;
  $$(".tabs button").forEach(x => x.classList.toggle("on", x === b));
  lookText.textContent = b.dataset.t;
  look.classList.add("sw");
  setTimeout(() => { look.src = `img/${b.dataset.img}.png`; look.alt = `The ${b.textContent.toLowerCase()} look`; look.onload = () => look.classList.remove("sw"); }, 230);
}));

$("#copy").addEventListener("click", async e => {
  try { await navigator.clipboard.writeText($("#cmd").textContent); e.target.textContent = "Copied"; } catch { e.target.textContent = "Press Ctrl+C"; }
  setTimeout(() => e.target.textContent = "Copy", 1600);
});

/* sliding highlight under the nav links */
const lk = $("#links"), sld = $("#slider");
function slideTo(a) { if (!a) { sld.classList.remove("show"); return; } sld.style.width = a.offsetWidth + "px"; sld.style.transform = `translateX(${a.offsetLeft}px)`; sld.classList.add("show"); }
$$("#links a").forEach(a => { a.addEventListener("pointerenter", () => slideTo(a)); a.addEventListener("focus", () => slideTo(a)); });
lk.addEventListener("pointerleave", () => sld.classList.remove("show"));

/* feed each gauge its value as a CSS variable */
$$("[data-p]").forEach(el => { el.style.setProperty("--p", el.dataset.p); el.style.setProperty("--o", (113.1 * (1 - el.dataset.p)).toFixed(2)); });
