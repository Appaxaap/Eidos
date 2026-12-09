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

/* ---------- navbar: full bar, shrinks to a floating pill, hides on the way down ---------- */
const nav = $("#nav");
let lastY = 0;
function navScroll() {
  nav.classList.toggle("hide", scrollY > 500 && scrollY > lastY + 2);
  if (scrollY < lastY - 2) nav.classList.remove("hide");
  lastY = scrollY;
}
const clock = $("#clock");
const tick = () => { clock.textContent = new Date().toLocaleTimeString([], { hour: "numeric", minute: "2-digit", hour12: true }); };
tick(); setInterval(tick, 10000);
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
  navScroll();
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

$$(".cp").forEach(btn => btn.addEventListener("click", async () => {
  try { await navigator.clipboard.writeText(btn.dataset.c); btn.textContent = "Copied"; } catch { btn.textContent = "Press Ctrl+C"; }
  setTimeout(() => btn.textContent = "Copy", 1600);
}));

/* shortcut keycaps light up when you press the real key */
const keyName = k => ({ meta: "win", os: "win" }[k.toLowerCase()] || k.toLowerCase());
addEventListener("keydown", e => $$(".keys kbd").forEach(k => { if (k.textContent.toLowerCase() === keyName(e.key)) { k.classList.add("hit"); setTimeout(() => k.classList.remove("hit"), 260); } }));

/* feed each gauge its value as a CSS variable */
$$("[data-p]").forEach(el => { el.style.setProperty("--p", el.dataset.p); el.style.setProperty("--o", (113.1 * (1 - el.dataset.p)).toFixed(2)); });
