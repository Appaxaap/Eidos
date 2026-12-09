(() => {
  const still = matchMedia("(prefers-reduced-motion: reduce)").matches;

  // Fade things in as they scroll into view, a little apart.
  const io = new IntersectionObserver(entries => entries.forEach(e => {
    if (e.isIntersecting) { e.target.classList.add("in"); io.unobserve(e.target); if (e.target.querySelector("[data-to]")) count(e.target) }
  }), { threshold: .15 });
  document.querySelectorAll(".reveal").forEach((el, i) => {
    el.style.setProperty("--d", (i % 3) * 0.08 + "s");
    io.observe(el);
  });

  // Numbers count up once.
  function count(root) {
    root.querySelectorAll("[data-to]").forEach(el => {
      const to = parseFloat(el.dataset.to), dec = +(el.dataset.dec || 0);
      const pre = el.dataset.prefix || "", suf = el.dataset.suffix || "";
      if (still) return;
      const t0 = performance.now(), dur = 1400;
      const tick = now => {
        const p = Math.min(1, (now - t0) / dur), v = to * (1 - Math.pow(1 - p, 3));
        el.textContent = pre + v.toFixed(dec) + suf;
        if (p < 1) requestAnimationFrame(tick);
      };
      requestAnimationFrame(tick);
    });
  }

  // The hero notch: idle, then Home, Timer and Quick settings, over and over.
  const notch = document.getElementById("notch");
  const scenes = [...notch.querySelectorAll(".scene")];
  const order = ["idle", "home", "timer", "qs"];
  const count_ = document.getElementById("count"), fill = document.getElementById("fill");
  let step = 0, left = 589, timerId = null;
  function show(name) {
    notch.dataset.s = name;
    scenes.forEach(s => s.classList.toggle("on", s.dataset.scene === name));
    clearInterval(timerId);
    if (name === "timer") {
      left = 589;
      const draw = () => {
        const m = String(Math.floor(left / 60)).padStart(2, "0"), s = String(left % 60).padStart(2, "0");
        count_.textContent = m + ":" + s; fill.style.width = (left / 600 * 100) + "%";
      };
      draw();
      timerId = setInterval(() => { left = Math.max(0, left - 1); draw() }, 1000);
    }
  }
  show("idle");
  if (!still) setInterval(() => { step = (step + 1) % order.length; show(order[step]) }, 3600);

  // The big screenshot leans slightly toward the pointer.
  const tilt = document.getElementById("tilt");
  if (!still && matchMedia("(hover: hover)").matches) {
    const box = tilt.parentElement;
    box.addEventListener("pointermove", e => {
      const r = box.getBoundingClientRect();
      const x = (e.clientX - r.left) / r.width - .5, y = (e.clientY - r.top) / r.height - .5;
      tilt.style.transform = `rotateX(${(-y * 5).toFixed(2)}deg) rotateY(${(x * 7).toFixed(2)}deg)`;
    });
    box.addEventListener("pointerleave", () => tilt.style.transform = "");
  }

  // Style switcher.
  const stage = document.getElementById("stage");
  const sizes = { notch: [560, 80], bar: [1920, 160] };
  document.querySelectorAll(".tab").forEach(tab => tab.addEventListener("click", () => {
    document.querySelectorAll(".tab").forEach(t => t.classList.toggle("on", t === tab));
    stage.classList.add("swap");
    setTimeout(() => {
      const k = tab.dataset.img;
      stage.src = "img/" + k + ".png"; stage.alt = "The " + k + " style";
      stage.style.maxWidth = "100%";
      stage.onload = () => stage.classList.remove("swap");
      setTimeout(() => stage.classList.remove("swap"), 400);
    }, 220);
  }));

  // Copy button.
  const copy = document.getElementById("copy");
  copy.addEventListener("click", async () => {
    try { await navigator.clipboard.writeText(document.getElementById("cmd").textContent); copy.textContent = "Copied"; }
    catch { copy.textContent = "Press Ctrl+C"; }
    setTimeout(() => copy.textContent = "Copy", 1600);
  });
})();
