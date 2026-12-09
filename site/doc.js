// legal documents: contents rail with progress, copy-link on clauses, reveal on scroll, print
(() => {
  const cls = [...document.querySelectorAll(".pb .cl")];
  const det = document.querySelector(".otp");
  const box = det && det.querySelector("nav");
  if (!box || !cls.length) return;
  const reduce = matchMedia("(prefers-reduced-motion:reduce)").matches;
  let n = 0;
  const nums = new Map();
  cls.forEach(c => {
    const un = c.classList.contains("un");
    if (!un) nums.set(c.id, ++n);
    const a = document.createElement("a");
    a.href = "#" + c.id;
    const b = document.createElement("b");
    b.textContent = un ? "" : nums.get(c.id) + ".";
    a.append(b, c.querySelector("h2").textContent);
    box.appendChild(a);
    const k = document.createElement("button");
    k.type = "button"; k.className = "lk"; k.textContent = "Copy link";
    k.addEventListener("click", () => {
      const url = location.origin + location.pathname + "#" + c.id;
      (navigator.clipboard ? navigator.clipboard.writeText(url) : Promise.reject()).catch(() => {}).finally(() => {
        k.textContent = "Copied"; k.classList.add("ok");
        setTimeout(() => { k.textContent = "Copy link"; k.classList.remove("ok"); }, 1600);
      });
    });
    c.querySelector("h2").appendChild(k);
  });
  const links = [...box.children];
  const cur = det.querySelector("summary em");
  const mark = id => {
    links.forEach(a => a.classList.toggle("on", a.getAttribute("href") === "#" + id));
    cur.textContent = nums.has(id) ? nums.get(id) + " of " + n : "";
    const on = box.querySelector(".on");
    if (on && box.scrollHeight > box.clientHeight) box.scrollTo({ top: on.offsetTop - 60, behavior: reduce ? "auto" : "smooth" });
  };
  const io = new IntersectionObserver(es => es.forEach(e => e.isIntersecting && mark(e.target.id)), { rootMargin: "-20% 0px -70% 0px" });
  cls.forEach(c => io.observe(c));
  mark(cls[0].id);
  const bar = det.querySelector(".prog i"), pb = document.querySelector(".pb");
  const prog = () => {
    const r = pb.getBoundingClientRect(), h = r.height - innerHeight * .5;
    bar.style.width = Math.max(0, Math.min(1, (innerHeight * .3 - r.top) / h)) * 100 + "%";
  };
  addEventListener("scroll", prog, { passive: true }); prog();
  if (!reduce) {
    const ro = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) { e.target.classList.add("in"); ro.unobserve(e.target); } }), { rootMargin: "0px 0px -8% 0px" });
    cls.forEach(c => { if (c.getBoundingClientRect().top > innerHeight) { c.classList.add("rv"); ro.observe(c); } });
  }
  const wide = matchMedia("(min-width:861px)");
  const sync = () => { det.open = wide.matches; };
  sync(); wide.addEventListener("change", sync);
  det.querySelector("summary").addEventListener("click", e => { if (wide.matches) e.preventDefault(); });
  box.addEventListener("click", e => { if (e.target.closest("a") && !wide.matches) det.open = false; });
  const p = document.querySelector(".prn");
  if (p) p.addEventListener("click", () => window.print());
})();
