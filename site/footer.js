// footer: live 12-hour clock, copy button
(() => {
  const c = document.getElementById("fclock");
  const tick = () => { if (c) c.textContent = new Date().toLocaleTimeString([], { hour: "numeric", minute: "2-digit", hour12: true }); };
  tick(); setInterval(tick, 10000);
  const b = document.querySelector(".fcp");
  if (b) b.addEventListener("click", async () => {
    try { await navigator.clipboard.writeText(b.dataset.c); b.textContent = "Copied"; } catch { b.textContent = "Press Ctrl+C"; }
    setTimeout(() => (b.textContent = "Copy"), 1600);
  });
})();
