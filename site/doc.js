// legal pages: contents panel built from the clause headings, highlights the one being read
(() => {
  const cls = [...document.querySelectorAll(".legal .cl")];
  const toc = document.querySelector(".toc");
  if (!toc || !cls.length) return;
  cls.forEach(c => {
    const a = document.createElement("a");
    a.href = "#" + c.id; a.textContent = c.querySelector("h2").textContent;
    toc.appendChild(a);
  });
  const links = [...toc.children];
  const mark = id => links.forEach(a => {
    const on = a.getAttribute("href") === "#" + id;
    a.classList.toggle("on", on);
    if (on && toc.scrollWidth > toc.clientWidth && getComputedStyle(toc).overflowX === "auto")
      toc.scrollTo({ left: a.offsetLeft - 16, behavior: "smooth" });
  });
  const io = new IntersectionObserver(es => {
    es.forEach(e => e.isIntersecting && mark(e.target.id));
  }, { rootMargin: "-30% 0px -60% 0px" });
  cls.forEach(c => io.observe(c));
  mark(cls[0].id);
})();
