const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];
const lerp = (a, b, t) => a + (b - a) * t;
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));

$$(".up").forEach((el,k)=>el.style.setProperty("--d",(k%3)*80+"ms"));

const io = new IntersectionObserver(es => es.forEach(e => {
  if (e.isIntersecting) { e.target.classList.add("in"); if (e.target.matches(".stats")) $$("b", e.target).forEach(count); io.unobserve(e.target); }
}), { threshold: .15, rootMargin: "0px 0px -6% 0px" });
$$(".up").forEach(el => io.observe(el));

function count(b) {
  const to = +b.dataset.to, dec = +(b.dataset.dec || 0), pre = b.dataset.pre || "", suf = b.dataset.suf || "";
  if (reduce) { b.textContent = pre + to.toFixed(dec) + suf; return; }
  const t0 = performance.now(), dur = 1600;
  (function f(t) {
    const p = clamp((t - t0) / dur), e = 1 - Math.pow(1 - p, 4);
    b.textContent = pre + (to * e).toFixed(dec) + suf;
    if (p < 1) requestAnimationFrame(f);
  })(t0);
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

/* nav hides on scroll down, progress bar, device tilt, canvas fade */
const prog = $("#progress");
function onScroll() {
  const max = document.documentElement.scrollHeight - innerHeight;
  prog.style.transform = `scaleX(${max > 0 ? scrollY / max : 0})`;
  notchScroll();
}
addEventListener("scroll", onScroll, { passive: true }); onScroll();


/* spotlight on cards */
$$(".spot").forEach(c => c.addEventListener("pointermove", e => {
  const r = c.getBoundingClientRect();
  c.style.setProperty("--mx", e.clientX - r.left + "px"); c.style.setProperty("--my", e.clientY - r.top + "px");
}));

/* magnetic buttons */
if (!reduce) $$(".btn").forEach(b => {
  b.addEventListener("pointermove", e => { const r = b.getBoundingClientRect(); b.style.transform = `translate(${(e.clientX - r.left - r.width / 2) * .18}px,${(e.clientY - r.top - r.height / 2) * .28}px)`; });
  b.addEventListener("pointerleave", () => b.style.transform = "");
});

/* look tabs */
const look = $("#look");
$$(".tabs button").forEach(b => b.addEventListener("click", () => {
  if (b.classList.contains("on")) return;
  $$(".tabs button").forEach(x => x.classList.toggle("on", x === b));
  look.classList.add("sw");
  setTimeout(() => { look.src = `img/${b.dataset.img}.png`; look.alt = `The ${b.textContent.toLowerCase()} look`; look.onload = () => look.classList.remove("sw"); }, 230);
}));

/* drag to scroll the gallery */
const rail = $("#rail"); let down = false, sx = 0, sl = 0;
rail.addEventListener("pointerdown", e => { if (e.pointerType !== "mouse") return; down = true; sx = e.clientX; sl = rail.scrollLeft; rail.style.scrollSnapType = "none"; rail.style.cursor = "grabbing"; });
addEventListener("pointerup", () => { if (!down) return; down = false; rail.style.scrollSnapType = ""; rail.style.cursor = ""; });
addEventListener("pointermove", e => { if (down) rail.scrollLeft = sl - (e.clientX - sx); });

$("#copy").addEventListener("click", async e => {
  try { await navigator.clipboard.writeText($("#cmd").textContent); e.target.textContent = "Copied"; } catch { e.target.textContent = "Press Ctrl+C"; }
  setTimeout(() => e.target.textContent = "Copy", 1600);
});



/* hero screenshot tilts a little with the mouse */
const shot = $("#shot");
if (!reduce && shot) addEventListener("pointermove", e => { const x = e.clientX / innerWidth - .5, y = e.clientY / innerHeight - .5; shot.style.transform = `rotate(${-4 + x * 2}deg) translate(${x * -14}px,${y * -10}px)`; }, { passive: true });

/* sliding highlight under the nav links */
const lk = $("#links"), sld = $("#slider");
function slideTo(a) { if (!a) { sld.classList.remove("show"); return; } sld.style.width = a.offsetWidth + "px"; sld.style.transform = `translateX(${a.offsetLeft}px)`; sld.classList.add("show"); }
$$("#links a").forEach(a => { a.addEventListener("pointerenter", () => slideTo(a)); a.addEventListener("focus", () => slideTo(a)); });
lk.addEventListener("pointerleave", () => sld.classList.remove("show"));
