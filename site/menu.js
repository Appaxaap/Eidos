// mobile menu: a button in the notch opens the links as a dropdown
(() => {
  const nav = document.getElementById("nav"), links = document.getElementById("links"), inner = nav && nav.querySelector(".in");
  if (!nav || !links || !inner) return;
  const b = document.createElement("button");
  b.className = "mb"; b.type = "button"; b.setAttribute("aria-label", "Menu"); b.setAttribute("aria-expanded", "false"); b.setAttribute("aria-controls", "links");
  b.innerHTML = "<i></i><i></i>";
  const gh = inner.querySelector(".gh");
  inner.insertBefore(b, gh);
  const set = o => { nav.classList.toggle("open", o); b.setAttribute("aria-expanded", String(o)); };
  b.addEventListener("click", e => { e.stopPropagation(); set(!nav.classList.contains("open")); });
  links.addEventListener("click", e => { if (e.target.closest("a")) set(false); });
  document.addEventListener("click", e => { if (!nav.contains(e.target)) set(false); });
  addEventListener("keydown", e => { if (e.key === "Escape") set(false); });
  matchMedia("(min-width: 861px)").addEventListener("change", e => { if (e.matches) set(false); });
})();
