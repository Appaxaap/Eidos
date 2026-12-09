// install steps on phones: a segmented control shows one command at a time
(() => {
  const tri = document.querySelector(".tri");
  if (!tri) return;
  const steps = [...tri.querySelectorAll(".stp")];
  const tabs = document.createElement("div");
  tabs.className = "stabs"; tabs.setAttribute("role", "tablist");
  const pick = i => {
    steps.forEach((s, k) => s.classList.toggle("show", k === i));
    [...tabs.children].forEach((b, k) => { b.classList.toggle("on", k === i); b.setAttribute("aria-selected", String(k === i)); });
  };
  steps.forEach((s, i) => {
    const b = document.createElement("button");
    b.type = "button"; b.setAttribute("role", "tab"); b.textContent = s.querySelector("h3").textContent;
    b.addEventListener("click", () => pick(i));
    tabs.appendChild(b);
  });
  tri.parentNode.insertBefore(tabs, tri);
  pick(0);
})();
