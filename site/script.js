import * as THREE from "three";

const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
const $ = (s, r = document) => r.querySelector(s);
const $$ = (s, r = document) => [...r.querySelectorAll(s)];
const lerp = (a, b, t) => a + (b - a) * t;
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));

/* split headings into words that slide up */
$$("[data-split]").forEach(el => {
  let i = 0;
  const walk = node => {
    [...node.childNodes].forEach(n => {
      if (n.nodeType === 3) {
        const frag = document.createDocumentFragment();
        n.textContent.split(/(\s+)/).forEach(t => {
          if (!t) return;
          if (/^\s+$/.test(t)) { frag.append(" "); return; }
          const w = document.createElement("span"); w.className = "w";
          const s = document.createElement("span"); s.style.setProperty("--i", i++); s.textContent = t;
          w.append(s); frag.append(w);
        });
        n.replaceWith(frag);
      } else if (n.nodeType === 1 && n.tagName !== "BR") walk(n);
    });
  };
  walk(el);
});
/* gradient text breaks when split spans are clipped, so give each word its own gradient */
$$("h1 .w>span,h2 .w>span").forEach(s => {
  s.style.background = "inherit"; s.style.webkitBackgroundClip = "text"; s.style.backgroundClip = "text"; s.style.color = "transparent";
});

$$(".card,.stats div,.term,.frame,.rail").forEach((el, k) => { el.classList.add("up"); el.style.setProperty("--d", (k % 3) * 90 + "ms"); });

const io = new IntersectionObserver(es => es.forEach(e => {
  if (e.isIntersecting) { e.target.classList.add("in"); if (e.target.matches(".stats div")) count(e.target.querySelector("b")); io.unobserve(e.target); }
}), { threshold: .15, rootMargin: "0px 0px -6% 0px" });
$$("[data-split],.up").forEach(el => io.observe(el));
requestAnimationFrame(() => $$(".hero [data-split]").forEach(el => el.classList.add("in")));

function count(b) {
  const to = +b.dataset.to, dec = +(b.dataset.dec || 0), pre = b.dataset.pre || "", suf = b.dataset.suf || "";
  if (reduce) { b.textContent = pre + to.toFixed(dec) + suf; return; }
  const t0 = performance.now(), dur = 1600;
  (function f(t) {
    const p = clamp((t - t0) / dur), e = 1 - Math.pow(1 - p, 4);
    b.textContent = pre + (to * e).toFixed(dec) + suf;
    if (p < 1) requestAnimationFrame(f);
  })(t0);
}

/* nav hides on scroll down, progress bar, device tilt, canvas fade */
const nav = $("#nav"), prog = $("#progress"), device = $("#device"), gl = $("#gl");
let lastY = 0, sy = 0, target = 0, mx = 0, my = 0, tmx = 0, tmy = 0;
addEventListener("pointermove", e => { tmx = e.clientX / innerWidth * 2 - 1; tmy = e.clientY / innerHeight * 2 - 1; }, { passive: true });
function onScroll() {
  target = scrollY;
  const max = document.documentElement.scrollHeight - innerHeight;
  prog.style.transform = `scaleX(${max > 0 ? scrollY / max : 0})`;
  nav.classList.toggle("hide", scrollY > lastY && scrollY > 240);
  lastY = scrollY;
}
addEventListener("scroll", onScroll, { passive: true }); onScroll();

function deviceTilt() {
  if (reduce) return;
  const r = device.getBoundingClientRect();
  const p = clamp(1 - (r.top - innerHeight * .15) / (innerHeight * .7));
  const e = 1 - Math.pow(1 - p, 3);
  device.style.transform = `rotateX(${lerp(18, 0, e) - my * 2}deg) rotateY(${mx * 2.2}deg) scale(${lerp(.92, 1, e)})`;
}

/* spotlight on cards */
$$(".spot").forEach(c => c.addEventListener("pointermove", e => {
  const r = c.getBoundingClientRect();
  c.style.setProperty("--mx", e.clientX - r.left + "px"); c.style.setProperty("--my", e.clientY - r.top + "px");
}));

/* magnetic buttons */
if (!reduce) $$(".pill").forEach(b => {
  b.addEventListener("pointermove", e => { const r = b.getBoundingClientRect(); b.style.transform = `translate(${(e.clientX - r.left - r.width / 2) * .18}px,${(e.clientY - r.top - r.height / 2) * .28}px)`; });
  b.addEventListener("pointerleave", () => b.style.transform = "");
});

/* look tabs */
const look = $("#look");
$$(".tabs button").forEach(b => b.addEventListener("click", () => {
  if (b.classList.contains("on")) return;
  $$(".tabs button").forEach(x => x.classList.toggle("on", x === b));
  look.classList.add("sw");
  setTimeout(() => { look.src = `img/${b.dataset.img}.png`; look.alt = `The ${b.textContent.toLowerCase()} look`; look.onload = () => look.classList.remove("sw"); }, 230);
}));

/* drag to scroll the gallery */
const rail = $("#rail"); let down = false, sx = 0, sl = 0;
rail.addEventListener("pointerdown", e => { if (e.pointerType !== "mouse") return; down = true; sx = e.clientX; sl = rail.scrollLeft; rail.style.scrollSnapType = "none"; rail.style.cursor = "grabbing"; });
addEventListener("pointerup", () => { if (!down) return; down = false; rail.style.scrollSnapType = ""; rail.style.cursor = ""; });
addEventListener("pointermove", e => { if (down) rail.scrollLeft = sl - (e.clientX - sx); });

$("#copy").addEventListener("click", async e => {
  try { await navigator.clipboard.writeText($("#cmd").textContent); e.target.textContent = "Copied"; } catch { e.target.textContent = "Press Ctrl+C"; }
  setTimeout(() => e.target.textContent = "Copy", 1600);
});

/* ---------- three.js ---------- */
function start() {
  let renderer;
  try { renderer = new THREE.WebGLRenderer({ canvas: gl, antialias: true, alpha: true, powerPreference: "low-power" }); }
  catch { gl.style.display = "none"; return; }
  renderer.setPixelRatio(Math.min(devicePixelRatio, 1.75));
  renderer.setClearColor(0x000000, 1);

  const scene = new THREE.Scene();
  scene.fog = new THREE.FogExp2(0x000000, .045);
  const cam = new THREE.PerspectiveCamera(50, 1, .1, 200);

  /* particle sea */
  const N = 150, S = 90, pos = new Float32Array(N * N * 3), seed = new Float32Array(N * N);
  for (let i = 0; i < N; i++) for (let j = 0; j < N; j++) {
    const k = i * N + j;
    pos[k * 3] = (i / (N - 1) - .5) * S; pos[k * 3 + 1] = 0; pos[k * 3 + 2] = (j / (N - 1) - .5) * S;
    seed[k] = Math.random();
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute("position", new THREE.BufferAttribute(pos, 3));
  g.setAttribute("aSeed", new THREE.BufferAttribute(seed, 1));
  const sea = new THREE.ShaderMaterial({
    transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
    uniforms: { uT: { value: 0 }, uM: { value: new THREE.Vector2() }, uPR: { value: renderer.getPixelRatio() }, uA: { value: 1 } },
    vertexShader: `
      uniform float uT,uPR; uniform vec2 uM; attribute float aSeed; varying float vA;
      void main(){
        vec3 p=position;
        float w=sin(p.x*.22+uT*.6)*.9+cos(p.z*.27-uT*.5)*.8+sin((p.x+p.z)*.12+uT*.3)*1.4;
        float d=distance(p.xz,uM*14.);
        w+=sin(d*.9-uT*3.)*exp(-d*.22)*1.6;
        p.y=w;
        vec4 mv=modelViewMatrix*vec4(p,1.);
        gl_Position=projectionMatrix*mv;
        gl_PointSize=(1.2+aSeed*1.6)*uPR*(34./-mv.z);
        vA=.25+.75*smoothstep(-2.,3.,w)*(.5+aSeed*.5);
      }`,
    fragmentShader: `
      uniform float uA; varying float vA;
      void main(){ float d=length(gl_PointCoord-.5); if(d>.5) discard;
        gl_FragColor=vec4(vec3(1.),(1.-smoothstep(0.,.5,d))*vA*uA); }`
  });
  const points = new THREE.Points(g, sea); points.position.y = -6; scene.add(points);

  /* floating notch */
  const group = new THREE.Group(); scene.add(group);
  const cap = new THREE.Mesh(new THREE.CapsuleGeometry(.9, 3.2, 12, 48),
    new THREE.MeshStandardMaterial({ color: 0x050505, metalness: .9, roughness: .18 }));
  cap.rotation.z = Math.PI / 2; group.add(cap);
  const rim = new THREE.Mesh(new THREE.CapsuleGeometry(.93, 3.2, 12, 48),
    new THREE.MeshBasicMaterial({ color: 0xffffff, wireframe: true, transparent: true, opacity: .12 }));
  rim.rotation.z = Math.PI / 2; group.add(rim);
  const ring = new THREE.Mesh(new THREE.TorusGeometry(4.6, .012, 8, 220), new THREE.MeshBasicMaterial({ color: 0xffffff, transparent: true, opacity: .5 }));
  ring.rotation.x = Math.PI / 2.4; group.add(ring);
  const ring2 = ring.clone(); ring2.scale.setScalar(1.35); ring2.rotation.x = Math.PI / 1.9; ring2.material = ring.material.clone(); ring2.material.opacity = .22; group.add(ring2);
  group.position.set(0, 1.4, 0);

  scene.add(new THREE.AmbientLight(0xffffff, .25));
  const l1 = new THREE.PointLight(0xffffff, 90, 40); l1.position.set(4, 4, 6); scene.add(l1);
  const l2 = new THREE.PointLight(0xffffff, 40, 40); l2.position.set(-6, -1, 4); scene.add(l2);

  function size() {
    const w = innerWidth, h = innerHeight;
    renderer.setSize(w, h, false); cam.aspect = w / h; cam.updateProjectionMatrix();
    group.scale.setScalar(w < 700 ? .62 : 1);
  }
  addEventListener("resize", size); size();

  let visible = true;
  document.addEventListener("visibilitychange", () => visible = !document.hidden);
  const clock = new THREE.Clock();
  function frame() {
    requestAnimationFrame(frame);
    if (!visible) return;
    const t = reduce ? 4 : clock.getElapsedTime();
    sy = lerp(sy, target, .08); mx = lerp(mx, tmx, .05); my = lerp(my, tmy, .05);
    const s = clamp(sy / innerHeight, 0, 4);
    sea.uniforms.uT.value = t; sea.uniforms.uM.value.set(mx, my);
    /* camera glides back and up as you scroll */
    cam.position.set(mx * 1.2, lerp(1.6, 9, clamp(s / 2)) - my * .6, lerp(11, 22, clamp(s / 2)));
    cam.lookAt(0, lerp(1.2, -2, clamp(s / 2)), 0);
    group.rotation.y = t * .25 + mx * .5; group.rotation.x = Math.sin(t * .4) * .08 - my * .2;
    group.position.y = 1.4 + Math.sin(t * .8) * .18 + s * 2.2;
    ring.rotation.z = t * .12; ring2.rotation.z = -t * .09;
    const fade = 1 - clamp(s * 1.1, 0, .85);
    group.visible = s < 1.1; group.scale.setScalar((innerWidth < 700 ? .62 : 1) * (1 - clamp(s * .5, 0, .4)));
    sea.uniforms.uA.value = lerp(1, .55, clamp(s / 1.5));
    gl.style.opacity = String(.35 + fade * .65);
    deviceTilt();
    renderer.render(scene, cam);
  }
  frame();
}
start();
