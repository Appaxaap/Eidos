const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];
const lerp = (a, b, t) => a + (b - a) * t;
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));

/* split headings into words that slide up */
$$("[data-split]").forEach(el => {
  let i = 0;
  const walk = node => {
    [...node.childNodes].forEach(n => {
      if (n.nodeType === 3) {
        const frag = document.createDocumentFragment();
        n.textContent.split(/(\s+)/).forEach(t => {
          if (!t) return;
          if (/^\s+$/.test(t)) { frag.append(" "); return; }
          const w = document.createElement("span"); w.className = "w";
          const s = document.createElement("span"); s.style.setProperty("--i", i++); s.textContent = t;
          w.append(s); frag.append(w);
        });
        n.replaceWith(frag);
      } else if (n.nodeType === 1 && n.tagName !== "BR") walk(n);
    });
  };
  walk(el);
});
/* gradient text breaks when split spans are clipped, so give each word its own gradient */
$$("h1 .w>span,h2 .w>span").forEach(s => {
  s.style.background = "inherit"; s.style.webkitBackgroundClip = "text"; s.style.backgroundClip = "text"; s.style.color = "transparent";
});

$$(".card,.stats div,.term,.frame,.rail").forEach((el, k) => { el.classList.add("up"); el.style.setProperty("--d", (k % 3) * 90 + "ms"); });

const io = new IntersectionObserver(es => es.forEach(e => {
  if (e.isIntersecting) { e.target.classList.add("in"); if (e.target.matches(".stats div")) count(e.target.querySelector("b")); io.unobserve(e.target); }
}), { threshold: .15, rootMargin: "0px 0px -6% 0px" });
$$("[data-split],.up").forEach(el => io.observe(el));
requestAnimationFrame(() => $$(".hero [data-split]").forEach(el => el.classList.add("in")));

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
const prog = $("#progress"), device = $("#device");
let mx = 0, my = 0;
addEventListener("pointermove", e => { mx = e.clientX / innerWidth * 2 - 1; my = e.clientY / innerHeight * 2 - 1; deviceTilt(); }, { passive: true });
function onScroll() {
  const max = document.documentElement.scrollHeight - innerHeight;
  prog.style.transform = `scaleX(${max > 0 ? scrollY / max : 0})`;
  deviceTilt(); notchScroll();
}
addEventListener("scroll", onScroll, { passive: true }); onScroll();

function deviceTilt() {}

/* spotlight on cards */
$$(".spot").forEach(c => c.addEventListener("pointermove", e => {
  const r = c.getBoundingClientRect();
  c.style.setProperty("--mx", e.clientX - r.left + "px"); c.style.setProperty("--my", e.clientY - r.top + "px");
}));

/* magnetic buttons */
if (!reduce) $$(".pill").forEach(b => {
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



/* ---------- hero demo ---------- */
const dn = $("#dnotch"), btns = $$("#scenes button"), order = ["idle", "home", "timer", "qs"];
let cur = 0, auto = null, left = 589;
function scene(i) {
  cur = (i + order.length) % order.length;
  dn.dataset.s = order[cur];
  btns.forEach((b, k) => { b.classList.toggle("on", k === cur); const f = b.querySelector("i"); f.style.animation = "none"; void f.offsetWidth; f.style.animation = ""; });
}
function play() { clearInterval(auto); if (!reduce) auto = setInterval(() => scene(cur + 1), 3600); }
btns.forEach((b, k) => b.addEventListener("click", () => { scene(k); play(); }));
$("#demo").addEventListener("click", () => { scene(cur + 1); play(); });
const dc = $("#dclock"), dt = $("#dtime"), db = $("#dbar");
setInterval(() => {
  const d = new Date(); dc.textContent = t12(d); $("#dbig").textContent = t12(d);
  left = left > 0 ? left - 1 : 589;
  dt.textContent = String(Math.floor(left / 60)).padStart(2, "0") + ":" + String(left % 60).padStart(2, "0");
  db.style.width = (left / 600 * 100) + "%";
}, 1000);
play();

/* sliding highlight under the nav links */
const lk = $("#links"), sld = $("#slider");
function slideTo(a) { if (!a) { sld.classList.remove("show"); return; } sld.style.width = a.offsetWidth + "px"; sld.style.transform = `translateX(${a.offsetLeft}px)`; sld.classList.add("show"); }
$$("#links a").forEach(a => { a.addEventListener("pointerenter", () => slideTo(a)); a.addEventListener("focus", () => slideTo(a)); });
lk.addEventListener("pointerleave", () => sld.classList.remove("show"));
