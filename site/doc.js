// legal documents: table of contents with leaders, running clause indicator, progress, print
(() => {
  const cls = [...document.querySelectorAll(".pb .cl")];
  const list = document.querySelector(".toc ol");
  const now = document.querySelector(".dbar .now");
  const bar = document.querySelector(".dbar .prog b");
  if (!list || !cls.length) return;
  let n = 0;
  const nums = new Map();
  const links = new Map();
  cls.forEach(c => {
    const un = c.classList.contains("un");
    if (!un) nums.set(c.id, ++n);
    const li = document.createElement("li"), a = document.createElement("a");
    a.href = "#" + c.id;
    const b = document.createElement("b"); b.textContent = un ? "" : nums.get(c.id) + ".";
    const t = document.createElement("span"); t.textContent = c.querySelector("h2").textContent;
    const d = document.createElement("i");
    a.append(b, t, d);
    li.appendChild(a); list.appendChild(li); links.set(c.id, a);
  });
  const io = new IntersectionObserver(es => es.forEach(e => {
    if (!e.isIntersecting) return;
    const id = e.target.id;
    now.textContent = (nums.has(id) ? "Clause " + nums.get(id) + " of " + n + " · " : "") + e.target.querySelector("h2").textContent;
  }), { rootMargin: "-25% 0px -65% 0px" });
  cls.forEach(c => io.observe(c));
  const sheet = document.querySelector(".sheet");
  const prog = () => {
    const r = sheet.getBoundingClientRect(), h = r.height - innerHeight * .6;
    bar.style.width = Math.max(0, Math.min(1, (innerHeight * .3 - r.top) / h)) * 100 + "%";
    if (r.top > -200) now.textContent = "";
  };
  addEventListener("scroll", prog, { passive: true }); prog();
  const p = document.querySelector(".prn");
  if (p) p.addEventListener("click", () => window.print());
})();
