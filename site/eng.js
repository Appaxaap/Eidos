// Draws each diagram when it scrolls into view.
const figs = document.querySelectorAll(".fig");
const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
if (still || !("IntersectionObserver" in window)) figs.forEach(f => f.classList.add("in"));
else {
  const io = new IntersectionObserver(es => es.forEach(e => { if (e.isIntersecting) { e.target.classList.add("in"); io.unobserve(e.target); } }), { threshold: .25 });
  figs.forEach(f => io.observe(f));
}
