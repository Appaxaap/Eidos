// legal documents: numbered contents list that tracks the clause being read, and print
(() => {
  const cls = [...document.querySelectorAll(".pb .cl")];
  const box = document.querySelector(".otp nav");
  if (!box || !cls.length) return;
  let n = 0;
  cls.forEach(c => {
    const a = document.createElement("a");
    a.href = "#" + c.id;
    const num = document.createElement("b");
    num.textContent = c.classList.contains("un") ? "" : ++n + ".";
    a.append(num, c.querySelector("h2").textContent);
    box.appendChild(a);
  });
  const links = [...box.children];
  const mark = id => links.forEach(a => a.classList.toggle("on", a.getAttribute("href") === "#" + id));
  const io = new IntersectionObserver(es => es.forEach(e => e.isIntersecting && mark(e.target.id)), { rootMargin: "-20% 0px -70% 0px" });
  cls.forEach(c => io.observe(c));
  mark(cls[0].id);
  const det = document.querySelector(".otp"), wide = matchMedia("(min-width:861px)");
  const sync = () => { det.open = wide.matches; };
  sync(); wide.addEventListener("change", sync);
  det.querySelector("summary").addEventListener("click", e => { if (wide.matches) e.preventDefault(); });
  box.addEventListener("click", e => { if (e.target.closest("a") && !wide.matches) det.open = false; });
  const p = document.querySelector(".prn");
  if (p) p.addEventListener("click", () => window.print());
})();
