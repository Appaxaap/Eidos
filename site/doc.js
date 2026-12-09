// docs pages: "on this page" rail with scroll tracking, and anchor links on headings
(() => {
  const cls = [...document.querySelectorAll(".art .cl")];
  const box = document.querySelector(".otp nav");
  if (!box || !cls.length) return;
  cls.forEach(c => {
    const h = c.querySelector("h2");
    const a = document.createElement("a");
    a.href = "#" + c.id; a.textContent = h.textContent; box.appendChild(a);
    const l = document.createElement("a");
    l.className = "anc"; l.href = "#" + c.id; l.textContent = "#"; l.setAttribute("aria-label", "Link to " + h.textContent);
    h.appendChild(l);
  });
  const links = [...box.children];
  const mark = id => links.forEach(a => a.classList.toggle("on", a.getAttribute("href") === "#" + id));
  const io = new IntersectionObserver(es => es.forEach(e => e.isIntersecting && mark(e.target.id)), { rootMargin: "-20% 0px -70% 0px" });
  cls.forEach(c => io.observe(c));
  mark(cls[0].id);
  const det = document.querySelector(".otp"), wide = matchMedia("(min-width:1101px)");
  const sync = () => { det.open = wide.matches; };
  sync(); wide.addEventListener("change", sync);
  det.querySelector("summary").addEventListener("click", e => { if (wide.matches) e.preventDefault(); });
  box.addEventListener("click", e => { if (e.target.closest("a") && !wide.matches) det.open = false; });
})();
