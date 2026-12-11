// Cena 3D estilo "blocos" para o vídeo "O número em cima da cabeça".
// window.renderAt(t) desenha o quadro do tempo t (segundos). Tudo é determinístico.
import * as THREE from 'three';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';

const W = 1080, H = 1920;
const TL = await (await fetch('./timeline.json')).json();
for (const [w, f] of [[800, 'poppins-latin-800-normal.woff2'], [900, 'poppins-latin-900-normal.woff2']]) {
  const ff = new FontFace('Pop', `url(./node_modules/@fontsource/poppins/files/${f})`, { weight: String(w) });
  await ff.load(); document.fonts.add(ff);
}

// ------------------------------------------------------------------ utils
const clamp = (x, a = 0, b = 1) => Math.max(a, Math.min(b, x));
const lerp = (a, b, x) => a + (b - a) * x;
const ease = x => { x = clamp(x); return x * x * (3 - 2 * x); };
const easeOut = x => 1 - Math.pow(1 - clamp(x), 3);
const back = x => { x = clamp(x); const c = 1.9; return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2); };
function rng(seed) { return () => { seed |= 0; seed = seed + 0x6D2B79F5 | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
const V = (x, y, z) => new THREE.Vector3(x, y, z);

function canvasTex(w, h, draw, repeat) {
  const c = document.createElement('canvas'); c.width = w; c.height = h;
  draw(c.getContext('2d'), w, h);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8;
  if (repeat) { t.wrapS = t.wrapT = THREE.RepeatWrapping; t.repeat.set(repeat[0], repeat[1]); }
  return t;
}
const matCache = new Map();
function mat(color, o = {}) {
  const k = color + JSON.stringify(o);
  if (!o.map && matCache.has(k)) return matCache.get(k);
  const m = new THREE.MeshStandardMaterial({ color, roughness: 0.8, metalness: 0, ...o });
  if (!o.map) matCache.set(k, m);
  return m;
}
const geoCache = new Map();
function rbox(w, h, d, r = 0.07) {
  const k = [w, h, d, r].join(',');
  if (!geoCache.has(k)) geoCache.set(k, new RoundedBoxGeometry(w, h, d, 3, Math.min(r, w / 2 - 0.001, h / 2 - 0.001, d / 2 - 0.001)));
  return geoCache.get(k);
}
function mesh(geo, m, x = 0, y = 0, z = 0, cast = true) {
  const o = new THREE.Mesh(geo, m); o.position.set(x, y, z); o.castShadow = cast; o.receiveShadow = true; return o;
}
function box(parent, w, h, d, color, x, y, z, r = 0.05, cast = true) {
  const o = mesh(rbox(w, h, d, r), typeof color === 'object' ? color : mat(color), x, y, z, cast); parent.add(o); return o;
}

// ------------------------------------------------------------------ renderer
const renderer = new THREE.WebGLRenderer({ canvas: document.getElementById('gl'), antialias: true, preserveDrawingBuffer: true });
renderer.setPixelRatio(1); renderer.setSize(W, H, false);
renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = 1.05;
renderer.outputColorSpace = THREE.SRGBColorSpace;
const cam = new THREE.PerspectiveCamera(50, W / H, 0.1, 1200);
const ov = document.getElementById('ov').getContext('2d');

// ------------------------------------------------------------------ faces
const faceCache = new Map();
function faceTex(e) {
  const key = JSON.stringify(e);
  if (faceCache.has(key)) return faceCache.get(key);
  const t = canvasTex(512, 432, (g) => {
    const ink = '#1d1414';
    g.lineCap = 'round'; g.lineJoin = 'round';
    const EX = [176, 336], EY = 190;
    if (e.blush) { g.fillStyle = 'rgba(246,140,150,0.55)'; for (const x of [130, 382]) { g.beginPath(); g.ellipse(x, 270, 40, 22, 0, 0, 7); g.fill(); } }
    // eyes
    for (const x of EX) {
      g.fillStyle = ink; g.strokeStyle = ink; g.lineWidth = 15;
      if (e.eyes === 'dot') {
        g.beginPath(); g.ellipse(x, EY, 25, 35, 0, 0, 7); g.fill();
        g.fillStyle = '#fff'; g.beginPath(); g.arc(x - 8, EY - 13, 9, 0, 7); g.fill();
      } else if (e.eyes === 'happy') {
        g.beginPath(); g.arc(x, EY + 22, 30, Math.PI * 1.12, Math.PI * 1.88); g.stroke();
      } else if (e.eyes === 'closed') {
        g.beginPath(); g.arc(x, EY - 8, 30, Math.PI * 0.15, Math.PI * 0.85); g.stroke();
      } else if (e.eyes === 'wide') {
        g.fillStyle = '#fff'; g.lineWidth = 8; g.beginPath(); g.arc(x, EY, 44, 0, 7); g.fill(); g.stroke();
        g.fillStyle = ink; g.beginPath(); g.arc(x, EY + 4, 13, 0, 7); g.fill();
      } else if (e.eyes === 'squeeze') {
        const s = x < 256 ? 1 : -1;
        g.beginPath(); g.moveTo(x - 26 * s, EY - 24); g.lineTo(x + 22 * s, EY); g.lineTo(x - 26 * s, EY + 24); g.stroke();
      }
    }
    if (e.glasses) {
      g.strokeStyle = '#2a2a2a'; g.lineWidth = 10;
      for (const x of EX) { g.beginPath(); g.arc(x, EY, 56, 0, 7); g.stroke(); }
      g.beginPath(); g.moveTo(232, EY - 6); g.lineTo(280, EY - 6); g.stroke();
    }
    // brows
    if (e.brows) {
      g.strokeStyle = e.browCol || ink; g.lineWidth = 15;
      const b = { sad: [[118, 128], [214, 104]], angry: [[118, 100], [216, 132]], up: [[118, 108], [214, 98]] }[e.brows];
      for (const s of [1, -1]) {
        g.beginPath(); g.moveTo(256 - (256 - b[0][0]) * s, b[0][1]); g.lineTo(256 - (256 - b[1][0]) * s, b[1][1]); g.stroke();
      }
    }
    if (e.mustache) {
      g.fillStyle = e.mustache;
      g.beginPath(); g.ellipse(220, 285, 46, 20, 0.2, 0, 7); g.ellipse(292, 285, 46, 20, -0.2, 0, 7); g.fill();
    }
    // mouth
    g.strokeStyle = ink; g.fillStyle = '#4a1f22'; g.lineWidth = 13;
    const m = e.mouth;
    if (m === 'smile') { g.beginPath(); g.arc(256, 262, 52, Math.PI * 0.18, Math.PI * 0.82); g.stroke(); }
    else if (m === 'open') {
      g.beginPath(); g.moveTo(198, 290); g.quadraticCurveTo(256, 300, 314, 290); g.quadraticCurveTo(300, 372, 256, 372); g.quadraticCurveTo(212, 372, 198, 290); g.fill();
      g.fillStyle = '#e8737f'; g.beginPath(); g.ellipse(256, 352, 30, 14, 0, 0, 7); g.fill();
    } else if (m === 'o') { g.beginPath(); g.ellipse(256, 318, 26, 34, 0, 0, 7); g.fill(); }
    else if (m === 'frown') { g.beginPath(); g.arc(256, 362, 48, Math.PI * 1.2, Math.PI * 1.8); g.stroke(); }
    else if (m === 'flat') { g.beginPath(); g.moveTo(222, 320); g.lineTo(290, 316); g.stroke(); }
    else if (m === 'wavy') { g.lineWidth = 10; g.beginPath(); g.moveTo(206, 322); for (let i = 1; i <= 6; i++) g.lineTo(206 + i * 17, 322 + (i % 2 ? -10 : 0)); g.stroke(); }
    else if (m === 'cry') {
      g.beginPath(); g.moveTo(200, 352); g.quadraticCurveTo(256, 268, 312, 352); g.quadraticCurveTo(256, 336, 200, 352); g.fill();
    }
    if (e.tears) {
      g.fillStyle = 'rgba(110,190,255,0.9)';
      for (const x of EX) { g.beginPath(); g.roundRect(x - 14, EY + 26, 28, 190, 14); g.fill(); }
    }
    if (e.drop) {
      g.fillStyle = '#7cc7ff';
      g.beginPath(); g.moveTo(396, 92); g.quadraticCurveTo(372, 140, 396, 150); g.quadraticCurveTo(420, 140, 396, 92); g.fill();
    }
  });
  faceCache.set(key, t);
  return t;
}

// ------------------------------------------------------------------ characters
function decal(draw, w = 512, h = 512) { return canvasTex(w, h, draw); }
const decals = {
  hoodie: decal((g) => {
    g.fillStyle = 'rgba(0,0,0,0.13)'; g.beginPath(); g.roundRect(110, 300, 292, 150, 30); g.fill();
    g.strokeStyle = '#f4f0ea'; g.lineWidth = 16; g.lineCap = 'round';
    g.beginPath(); g.moveTo(206, 30); g.lineTo(196, 170); g.moveTo(306, 30); g.lineTo(316, 170); g.stroke();
    g.fillStyle = '#f4f0ea'; for (const x of [196, 316]) { g.beginPath(); g.arc(x, 178, 14, 0, 7); g.fill(); }
  }),
  apron: decal((g) => {
    g.fillStyle = '#fbfbf7'; g.beginPath(); g.roundRect(118, 120, 276, 392, 26); g.fill();
    g.fillStyle = '#f07c92'; const cx = 256, cy = 260, r = 46;
    g.beginPath(); g.arc(cx - r / 2, cy, r / 2, Math.PI, 0); g.arc(cx + r / 2, cy, r / 2, Math.PI, 0); g.lineTo(cx, cy + r); g.closePath(); g.fill();
    g.strokeStyle = '#fbfbf7'; g.lineWidth = 22; g.beginPath(); g.moveTo(150, 0); g.lineTo(150, 130); g.moveTo(362, 0); g.lineTo(362, 130); g.stroke();
  }),
  cardigan: decal((g) => {
    g.fillStyle = '#f1e6d2'; g.beginPath(); g.moveTo(196, 0); g.lineTo(316, 0); g.lineTo(256, 200); g.fill();
    g.strokeStyle = 'rgba(0,0,0,0.25)'; g.lineWidth = 8; g.beginPath(); g.moveTo(256, 200); g.lineTo(256, 512); g.stroke();
    g.fillStyle = '#3b2a1e'; for (const y of [260, 340, 420]) { g.beginPath(); g.arc(276, y, 13, 0, 7); g.fill(); }
  }),
  flowers: decal((g) => {
    const r = rng(7);
    for (let i = 0; i < 22; i++) {
      const x = r() * 512, y = r() * 512; g.fillStyle = ['#fff3fb', '#ffd2ea', '#fff7b0'][i % 3];
      for (let k = 0; k < 5; k++) { g.beginPath(); g.arc(x + Math.cos(k * 1.256) * 12, y + Math.sin(k * 1.256) * 12, 9, 0, 7); g.fill(); }
      g.fillStyle = '#f6b93b'; g.beginPath(); g.arc(x, y, 7, 0, 7); g.fill();
    }
  }),
  stripe: decal((g) => { g.fillStyle = 'rgba(255,255,255,0.85)'; g.fillRect(0, 210, 512, 70); }),
  tee: decal((g) => { g.fillStyle = 'rgba(255,255,255,0.9)'; g.beginPath(); g.arc(256, 250, 80, 0, 7); g.fill(); g.fillStyle = 'rgba(0,0,0,0.15)'; g.beginPath(); g.arc(256, 250, 50, 0, 7); g.fill(); }),
};

class Char {
  constructor(o) {
    this.o = o;
    const root = this.root = new THREE.Group();
    const body = this.body = new THREE.Group(); root.add(body);
    const shoe = o.shoes || '#2b2b2b';
    const mkLeg = (x) => {
      const p = new THREE.Group(); p.position.set(x, 2.0, 0); body.add(p);
      if (o.skirt) { box(p, 0.9, 2, 0.9, o.skin, 0, -1, 0, 0.1); }
      else box(p, 0.98, 2, 0.98, o.pants, 0, -1, 0, 0.1);
      box(p, 1.0, 0.32, 1.08, shoe, 0, -1.86, 0.04, 0.1);
      return p;
    };
    this.legL = mkLeg(-0.5); this.legR = mkLeg(0.5);
    if (o.skirt) box(body, 2.2, 1.2, 1.2, o.skirt, 0, 1.75, 0, 0.12);
    this.torso = box(body, 2, 2, 1, o.shirt, 0, 3, 0, 0.12);
    if (o.decal) {
      const pl = new THREE.Mesh(new THREE.PlaneGeometry(1.86, 1.86), new THREE.MeshStandardMaterial({ map: decals[o.decal], transparent: true, roughness: 0.8 }));
      pl.position.set(0, 3, 0.505); body.add(pl);
    }
    const mkArm = (s) => {
      const p = new THREE.Group(); p.position.set(1.5 * s, 3.92, 0); body.add(p);
      box(p, 0.96, 1.55, 0.96, o.sleeve || o.shirt, 0, -0.72, 0, 0.12);
      box(p, 0.9, 0.5, 0.9, o.skin, 0, -1.72, 0, 0.12);
      return p;
    };
    this.armL = mkArm(-1); this.armR = mkArm(1);
    const head = this.head = new THREE.Group(); head.position.set(0, 4.0, 0); body.add(head);
    box(head, 1.52, 1.32, 1.3, o.skin, 0, 0.7, 0, 0.24);
    this.face = new THREE.Mesh(new THREE.PlaneGeometry(1.36, 1.15), new THREE.MeshStandardMaterial({ transparent: true, roughness: 0.9 }));
    this.face.position.set(0, 0.68, 0.652); head.add(this.face);
    this.expr = null; this.setFace(o.face || { eyes: 'dot', mouth: 'smile' });
    if (o.hair) o.hair(head, o);
    if (o.extra) o.extra(this);
    root.traverse(m => { if (m.isMesh) { m.castShadow = true; m.receiveShadow = true; } });
    this.face.castShadow = false;
    this.label = null;
    this.reset();
  }
  setFace(e) {
    const full = { ...(this.o.faceBase || {}), ...e };
    const k = JSON.stringify(full);
    if (k === this.expr) return; this.expr = k;
    this.face.material.map = faceTex(full); this.face.material.needsUpdate = true;
  }
  reset() {
    for (const p of [this.legL, this.legR, this.armL, this.armR, this.head, this.body]) p.rotation.set(0, 0, 0);
    this.body.position.set(0, 0, 0);
    this.armL.rotation.z = -0.06; this.armR.rotation.z = 0.06;
  }
  walk(t, speed = 1, amp = 0.65) {
    const s = Math.sin(t * 7.5 * speed) * amp;
    this.legL.rotation.x = s; this.legR.rotation.x = -s; this.armL.rotation.x = -s * 0.9; this.armR.rotation.x = s * 0.9;
    this.body.position.y = Math.abs(Math.cos(t * 7.5 * speed)) * 0.12 * amp;
  }
  idle(t, k = 1) {
    this.body.position.y = Math.sin(t * 2.2) * 0.03 * k;
    this.head.rotation.z = Math.sin(t * 1.3) * 0.03 * k;
    this.armL.rotation.z = -0.06 - Math.sin(t * 2.2) * 0.03; this.armR.rotation.z = 0.06 + Math.sin(t * 2.2) * 0.03;
  }
  headTop() { const v = V(0, 2.05, 0); this.head.localToWorld(v); return v; }
}

// hair styles
const hair = {
  boy(h, o) {
    const c = o.hairCol;
    box(h, 1.66, 0.5, 1.46, c, 0, 1.42, -0.02, 0.14);
    box(h, 1.62, 0.9, 0.4, c, 0, 1.0, -0.6, 0.12);
    for (const [x, r] of [[-0.55, 0.35], [-0.1, 0.12], [0.38, -0.3]]) {
      const b = box(h, 0.56, 0.42, 0.4, c, x, 1.22, 0.56, 0.12); b.rotation.z = r;
    }
    box(h, 0.24, 0.7, 1.2, c, -0.8, 0.98, -0.1, 0.1); box(h, 0.24, 0.7, 1.2, c, 0.8, 0.98, -0.1, 0.1);
    const s1 = box(h, 0.5, 0.5, 0.5, c, 0.3, 1.72, -0.3, 0.1); s1.rotation.set(0.4, 0.3, 0.5);
  },
  mom(h, o) {
    const c = o.hairCol;
    box(h, 1.68, 0.46, 1.46, c, 0, 1.42, -0.03, 0.18);
    box(h, 0.36, 1.9, 1.3, c, -0.86, 0.6, -0.12, 0.14); box(h, 0.36, 1.9, 1.3, c, 0.86, 0.6, -0.12, 0.14);
    box(h, 1.7, 1.9, 0.4, c, 0, 0.62, -0.66, 0.14);
    const f = box(h, 1.0, 0.36, 0.36, c, -0.3, 1.24, 0.6, 0.14); f.rotation.z = 0.28;
    box(h, 0.8, 0.8, 0.8, c, 0, 1.6, -0.62, 0.3);
  },
  oldman(h, o) {
    const c = o.hairCol;
    box(h, 0.3, 0.6, 1.0, c, -0.82, 0.86, -0.15, 0.12); box(h, 0.3, 0.6, 1.0, c, 0.82, 0.86, -0.15, 0.12);
    box(h, 1.6, 0.5, 0.3, c, 0, 0.9, -0.64, 0.12);
    // flat cap
    box(h, 1.7, 0.36, 1.5, '#5b6b7a', 0, 1.48, -0.02, 0.15); box(h, 1.4, 0.12, 0.6, '#4a5866', 0, 1.36, 0.8, 0.05);
  },
  bun(h, o) {
    const c = o.hairCol;
    box(h, 1.66, 0.5, 1.46, c, 0, 1.42, -0.03, 0.2);
    box(h, 1.66, 0.9, 0.36, c, 0, 1.0, -0.62, 0.14);
    box(h, 0.75, 0.6, 0.7, c, 0, 1.85, -0.2, 0.28);
  },
  cap(h, o) { box(h, 1.66, 0.42, 1.48, o.hairCol, 0, 1.46, 0, 0.14); box(h, 1.4, 0.12, 0.7, o.hairCol, 0, 1.3, 0.9, 0.05); },
  short(h, o) { box(h, 1.64, 0.4, 1.44, o.hairCol, 0, 1.44, -0.02, 0.14); box(h, 1.62, 0.7, 0.36, o.hairCol, 0, 1.0, -0.6, 0.1); },
  long(h, o) { hair.mom(h, o); },
};

const hero = new Char({ skin: '#f3c9a1', shirt: '#e0393e', pants: '#2f4a7a', shoes: '#f1f1f1', hairCol: '#2a1d17', hair: hair.boy, decal: 'hoodie',
  extra: c => box(c.body, 1.7, 0.42, 0.62, '#c92f35', 0, 3.98, -0.4, 0.18) });
const mom = new Char({ skin: '#e9b48d', shirt: '#f2c14e', pants: '#7a5232', skirt: '#4f7fc4', shoes: '#8a4b3a', hairCol: '#6b3a22', hair: hair.mom, decal: 'apron', faceBase: { blush: true } });
const oldman = new Char({ skin: '#f0caa6', shirt: '#9a6a44', pants: '#5a5a62', hairCol: '#d8d8dc', hair: hair.oldman, decal: 'cardigan', faceBase: { mustache: '#dcdcdc', glasses: true } });
const oldwoman = new Char({ skin: '#eec5a2', shirt: '#b48fd6', pants: '#b48fd6', skirt: '#a37fc8', shoes: '#6b4b3a', hairCol: '#e4e4ea', hair: hair.bun, decal: 'flowers', faceBase: { glasses: true, blush: true } });
const oldhusband = new Char({ skin: '#d9a47b', shirt: '#3f7f6a', pants: '#4b4b55', hairCol: '#cfcfd4', hair: hair.short, decal: 'cardigan', faceBase: { mustache: '#cfcfd4' } });

const crowd = [];
{
  const r = rng(42);
  const shirts = ['#2f80ed', '#27ae60', '#f2994a', '#9b51e0', '#eb5757', '#f2c94c', '#56ccf2', '#ff7eb6', '#333a45', '#6fcf97'];
  const hairs = ['#2a1d17', '#6b3a22', '#e0b050', '#111', '#a0522d', '#d8d8dc', '#3b2a1e'];
  const skins = ['#f3c9a1', '#e9b48d', '#c98d64', '#8d5a3b', '#f6d7b8'];
  const styles = ['short', 'cap', 'long', 'bun', 'boy'];
  for (let i = 0; i < 16; i++) {
    const st = styles[Math.floor(r() * styles.length)];
    crowd.push(new Char({ skin: skins[Math.floor(r() * skins.length)], shirt: shirts[i % shirts.length], pants: ['#2f4a7a', '#3a3a44', '#6b5b4a'][i % 3],
      hairCol: st === 'cap' ? shirts[(i + 3) % shirts.length] : hairs[Math.floor(r() * hairs.length)], hair: hair[st],
      decal: ['stripe', 'tee', null, null][i % 4], face: { eyes: 'dot', mouth: r() > 0.5 ? 'smile' : 'flat' } }));
  }
}

// ------------------------------------------------------------------ sky
function skyTex(kind) {
  return canvasTex(2048, 1024, (g, w, h) => {
    const gr = g.createLinearGradient(0, 0, 0, h * 0.5);
    if (kind === 'day') { gr.addColorStop(0, '#1f6fe0'); gr.addColorStop(0.7, '#5fa8f5'); gr.addColorStop(1, '#cfe9ff'); }
    else { gr.addColorStop(0, '#2b2a6b'); gr.addColorStop(0.45, '#b4487a'); gr.addColorStop(0.8, '#ff8a3d'); gr.addColorStop(1, '#ffd27a'); }
    g.fillStyle = gr; g.fillRect(0, 0, w, h * 0.5);
    g.fillStyle = kind === 'day' ? '#cfe9ff' : '#ffd27a'; g.fillRect(0, h * 0.5, w, h * 0.5);
    const r = rng(kind === 'day' ? 3 : 9);
    for (let i = 0; i < 70; i++) {
      const cx = r() * w, cy = h * (0.12 + r() * 0.34), s = 30 + r() * 60;
      for (let k = 0; k < 9; k++) {
        const x = cx + (r() - 0.5) * s * 3.2, y = cy + (r() - 0.5) * s * 0.7, rr = s * (0.5 + r() * 0.6);
        const cg = g.createRadialGradient(x, y - rr * 0.3, rr * 0.1, x, y, rr);
        if (kind === 'day') { cg.addColorStop(0, 'rgba(255,255,255,0.97)'); cg.addColorStop(0.75, 'rgba(240,246,255,0.9)'); cg.addColorStop(1, 'rgba(255,255,255,0)'); }
        else { cg.addColorStop(0, 'rgba(255,214,170,0.95)'); cg.addColorStop(0.75, 'rgba(240,140,140,0.75)'); cg.addColorStop(1, 'rgba(255,160,120,0)'); }
        g.fillStyle = cg; g.beginPath(); g.ellipse(x, y, rr * 1.4, rr, 0, 0, 7); g.fill();
      }
    }
    if (kind === 'sunset') {
      const sg = g.createRadialGradient(w * 0.25, h * 0.47, 10, w * 0.25, h * 0.47, 220);
      sg.addColorStop(0, 'rgba(255,250,220,1)'); sg.addColorStop(0.2, 'rgba(255,220,140,0.9)'); sg.addColorStop(1, 'rgba(255,160,80,0)');
      g.fillStyle = sg; g.fillRect(0, 0, w, h);
    }
  });
}
const skyDay = skyTex('day'), skySunset = skyTex('sunset');
function makeSky() {
  const m = new THREE.Mesh(new THREE.SphereGeometry(600, 48, 24), new THREE.MeshBasicMaterial({ map: skyDay, side: THREE.BackSide, fog: false, toneMapped: false }));
  return m;
}

// ------------------------------------------------------------------ town
const town = new THREE.Scene();
const townSky = makeSky(); town.add(townSky);
const tHemi = new THREE.HemisphereLight('#cfe8ff', '#8fbf6a', 1.25); town.add(tHemi);
const tSun = new THREE.DirectionalLight('#fff6e0', 2.6);
tSun.position.set(-30, 50, 25); tSun.castShadow = true;
tSun.shadow.mapSize.set(2048, 2048); Object.assign(tSun.shadow.camera, { left: -45, right: 45, top: 45, bottom: -45, near: 1, far: 160 });
tSun.shadow.bias = -0.0004; tSun.shadow.normalBias = 0.03; town.add(tSun); town.add(tSun.target);
{
  const grass = canvasTex(512, 512, (g, w, h) => {
    g.fillStyle = '#69b34c'; g.fillRect(0, 0, w, h); const r = rng(5);
    for (let i = 0; i < 4000; i++) { g.fillStyle = r() > 0.5 ? 'rgba(40,110,30,0.25)' : 'rgba(170,230,120,0.25)'; g.fillRect(r() * w, r() * h, 3, 7); }
  }, [40, 40]);
  const gnd = mesh(new THREE.PlaneGeometry(600, 600), mat('#ffffff', { map: grass }), 0, 0, 0, false); gnd.rotation.x = -Math.PI / 2; town.add(gnd);
  const tiles = canvasTex(512, 512, (g, w, h) => {
    g.fillStyle = '#d9cfbf'; g.fillRect(0, 0, w, h); const r = rng(11);
    for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) {
      const v = 200 + r() * 30; g.fillStyle = `rgb(${v + 20},${v + 10},${v - 6})`; g.fillRect(x * 64 + 3 + (y % 2) * 32, y * 64 + 3, 58, 58);
    }
  }, [14, 14]);
  const plaza = mesh(new THREE.CircleGeometry(34, 64), mat('#ffffff', { map: tiles }), 0, 0.02, 0, false); plaza.rotation.x = -Math.PI / 2; town.add(plaza);
  // fountain
  const fnt = new THREE.Group(); fnt.position.set(0, 0, -14); town.add(fnt);
  fnt.add(mesh(new THREE.CylinderGeometry(5, 5.3, 1.2, 32), mat('#e9e2d6'), 0, 0.6, 0));
  fnt.add(mesh(new THREE.CylinderGeometry(4.4, 4.4, 0.2, 32), mat('#4fb8f0', { roughness: 0.15, metalness: 0.1, emissive: '#1b6ea8', emissiveIntensity: 0.25 }), 0, 1.1, 0, false));
  fnt.add(mesh(new THREE.CylinderGeometry(0.6, 0.8, 3.4, 16), mat('#e9e2d6'), 0, 2.2, 0));
  fnt.add(mesh(new THREE.CylinderGeometry(2, 1.6, 0.5, 24), mat('#e9e2d6'), 0, 3.9, 0));
  // houses
  const r = rng(21);
  const walls = ['#f6efe2', '#fbe3c6', '#e9f3f8', '#fff4d6', '#f7dfe7', '#e3f1e0'];
  const roofs = ['#e8622c', '#d9502a', '#f07b3a', '#c94a3a'];
  function house(x, z, rotY, w, h, d) {
    const g = new THREE.Group(); g.position.set(x, 0, z); g.rotation.y = rotY; town.add(g);
    box(g, w, h, d, walls[Math.floor(r() * walls.length)], 0, h / 2, 0, 0.1);
    const sh = new THREE.Shape(); sh.moveTo(-w / 2 - 0.6, 0); sh.lineTo(w / 2 + 0.6, 0); sh.lineTo(0, h * 0.55); sh.lineTo(-w / 2 - 0.6, 0);
    const rg = new THREE.ExtrudeGeometry(sh, { depth: d + 1.2, bevelEnabled: false }); rg.translate(0, 0, -(d + 1.2) / 2);
    g.add(mesh(rg, mat(roofs[Math.floor(r() * roofs.length)]), 0, h, 0));
    box(g, 1.8, 3.2, 0.3, '#7a4a2c', 0, 1.6, d / 2 + 0.05, 0.05);
    for (const wx of [-w / 3, w / 3]) {
      box(g, 2.0, 2.0, 0.25, '#ffffff', wx, h * 0.62, d / 2 + 0.06, 0.04);
      box(g, 1.6, 1.6, 0.3, '#3f6fa8', wx, h * 0.62, d / 2 + 0.07, 0.03);
      box(g, 0.6, 1.9, 0.32, '#2f8f6a', wx - 1.3, h * 0.62, d / 2 + 0.06, 0.03);
      box(g, 0.6, 1.9, 0.32, '#2f8f6a', wx + 1.3, h * 0.62, d / 2 + 0.06, 0.03);
    }
  }
  for (let i = 0; i < 16; i++) {
    const a = -Math.PI * 0.95 + i * (Math.PI * 0.9 / 15) - Math.PI * 0.025, R = 44 + r() * 6;
    house(Math.cos(a) * R, Math.sin(a) * R, -a - Math.PI / 2, 9 + r() * 3, 6 + r() * 3, 7);
  }
  for (let i = 0; i < 10; i++) {
    const a = Math.PI * 0.08 + i * (Math.PI * 0.84 / 9), R = 46 + r() * 5;
    house(Math.cos(a) * R, Math.sin(a) * R, -a - Math.PI / 2, 9 + r() * 3, 6 + r() * 3, 7);
  }
  // trees + lamps + benches
  function tree(x, z, s = 1) {
    const g = new THREE.Group(); g.position.set(x, 0, z); g.scale.setScalar(s); town.add(g);
    box(g, 0.9, 4, 0.9, '#7a4f2e', 0, 2, 0, 0.1);
    box(g, 4.2, 3, 4.2, '#3f9a3a', 0, 5, 0, 0.4); box(g, 3, 2.2, 3, '#4fb046', 0.3, 7, 0.2, 0.4);
  }
  for (let i = 0; i < 12; i++) { const a = i / 12 * Math.PI * 2 + 0.2; tree(Math.cos(a) * 37, Math.sin(a) * 37, 0.9 + r() * 0.4); }
  for (let i = 0; i < 8; i++) {
    const a = i / 8 * Math.PI * 2 + 0.5, x = Math.cos(a) * 30, z = Math.sin(a) * 30;
    box(town, 0.3, 6, 0.3, '#2d3340', x, 3, z, 0.05);
    const l = box(town, 0.8, 0.8, 0.8, mat('#fff2c4', { emissive: '#ffd27a', emissiveIntensity: 0.6 }), x, 6.2, z, 0.1); l.castShadow = false;
  }
}
// bench (for old man and the couple)
const bench = new THREE.Group(); town.add(bench);
box(bench, 6.5, 0.35, 1.8, '#9b6a3e', 0, 2.0, 0, 0.06); box(bench, 6.5, 1.4, 0.3, '#9b6a3e', 0, 3.0, -0.85, 0.06);
for (const x of [-2.8, 2.8]) box(bench, 0.3, 2.0, 1.6, '#2d3340', x, 1.0, 0, 0.04);
bench.position.set(18, 0, 6); bench.rotation.y = -0.9;

// ------------------------------------------------------------------ kitchen
const kit = new THREE.Scene();
kit.background = new THREE.Color('#f3e2c8');
const kHemi = new THREE.HemisphereLight('#fff1dc', '#c79a74', 1.3); kit.add(kHemi);
const kSun = new THREE.DirectionalLight('#fff0d0', 2.2); kSun.position.set(8, 18, 14); kSun.castShadow = true;
kSun.shadow.mapSize.set(2048, 2048); Object.assign(kSun.shadow.camera, { left: -16, right: 16, top: 16, bottom: -16, near: 1, far: 60 });
kSun.shadow.bias = -0.0004; kSun.shadow.normalBias = 0.03; kit.add(kSun);
const kLamp = new THREE.PointLight('#ffd59a', 40, 30, 1.6); kLamp.position.set(0, 11, 1); kit.add(kLamp);
{
  const floorT = canvasTex(256, 256, (g) => { for (let y = 0; y < 2; y++) for (let x = 0; x < 2; x++) { g.fillStyle = (x + y) % 2 ? '#e9f1ee' : '#7fbfb4'; g.fillRect(x * 128, y * 128, 128, 128); } }, [10, 10]);
  const fl = mesh(new THREE.PlaneGeometry(26, 26), mat('#fff', { map: floorT, roughness: 0.5 }), 0, 0, 0, false); fl.rotation.x = -Math.PI / 2; kit.add(fl);
  const wallT = canvasTex(256, 256, (g) => { g.fillStyle = '#fbe7b9'; g.fillRect(0, 0, 256, 256); g.fillStyle = '#f6dc9f'; for (let x = 0; x < 256; x += 64) g.fillRect(x, 0, 26, 256); }, [6, 3]);
  const wm = mat('#fff', { map: wallT });
  box(kit, 26, 16, 0.6, wm, 0, 8, -9, 0.02, false);
  const lw = box(kit, 0.6, 16, 26, wm, -11, 8, 0, 0.02, false);
  const rw = box(kit, 0.6, 16, 26, wm, 11, 8, 0, 0.02, false);
  // window
  box(kit, 7.4, 5.4, 0.3, '#ffffff', 3, 9.5, -8.6, 0.06, false);
  const winM = new THREE.MeshBasicMaterial({ map: skyDay, toneMapped: false }); skyDay.offset.set(0.1, 0.45);
  const win = new THREE.Mesh(new THREE.PlaneGeometry(6.6, 4.6), winM); win.position.set(3, 9.5, -8.4); kit.add(win);
  box(kit, 0.25, 4.8, 0.36, '#ffffff', 3, 9.5, -8.3, 0.04, false); box(kit, 6.8, 0.25, 0.36, '#ffffff', 3, 9.5, -8.3, 0.04, false);
  // counter + stove + fridge
  box(kit, 16, 3.6, 3, '#ffffff', -1, 1.8, -7.2, 0.08); box(kit, 16.4, 0.4, 3.3, '#b07b4f', -1, 3.8, -7.1, 0.05);
  for (let i = 0; i < 5; i++) box(kit, 2.8, 2.8, 0.2, '#7fbfb4', -7.2 + i * 3.1, 1.8, -5.6, 0.12);
  box(kit, 3.6, 0.3, 2.6, '#3a3d44', -4, 4.1, -7.2, 0.06);
  for (const [x, z] of [[-4.8, -7.7], [-3.2, -7.7], [-4.8, -6.6], [-3.2, -6.6]]) kit.add(mesh(new THREE.CylinderGeometry(0.45, 0.45, 0.06, 20), mat('#1c1d22'), x, 4.28, z));
  kit.add(mesh(new THREE.CylinderGeometry(0.85, 0.75, 1.2, 24), mat('#e44b4b', { roughness: 0.4 }), -3.2, 4.9, -6.6));
  box(kit, 3.4, 9, 3.2, '#f4f6f8', -9, 4.5, -7.2, 0.25); box(kit, 0.2, 2.2, 0.2, '#b8bec6', -7.6, 6, -5.5, 0.05);
  // upper cabinets
  for (let i = 0; i < 3; i++) box(kit, 3.6, 3, 1.6, '#7fbfb4', -4.5 + i * 3.8 - 2.5, 12.5, -8.0, 0.1, false);
  // table + vase
  box(kit, 7, 0.4, 4.2, '#c98f5a', 4.5, 3.2, 3.5, 0.08);
  for (const [x, z] of [[1.5, 1.8], [7.5, 1.8], [1.5, 5.2], [7.5, 5.2]]) box(kit, 0.35, 3, 0.35, '#a8723f', x, 1.5, z, 0.05);
  kit.add(mesh(new THREE.CylinderGeometry(0.35, 0.45, 1, 16), mat('#5aa0e0'), 4.5, 3.9, 3.5));
  for (const [dx, c] of [[-0.3, '#ff6f91'], [0.2, '#ffd166'], [0, '#ff9f43']]) box(kit, 0.5, 0.5, 0.5, c, 4.5 + dx, 4.7 + Math.abs(dx), 3.5, 0.2);
  // door (left wall)
  box(kit, 0.4, 7.2, 4, '#7a4a2c', -10.6, 3.6, 4, 0.05);
  // lamp
  box(kit, 0.1, 3, 0.1, '#333', 0, 14, 1, 0.01, false);
  const lampM = mat('#ffe3a8', { emissive: '#ffcf80', emissiveIntensity: 1.2 }); const lmp = box(kit, 1.6, 0.8, 1.6, lampM, 0, 12.2, 1, 0.3); lmp.castShadow = false;
}

// ------------------------------------------------------------------ particles (time flowing)
function glowSprite() {
  return canvasTex(64, 64, (g) => { const gr = g.createRadialGradient(32, 32, 0, 32, 32, 32); gr.addColorStop(0, 'rgba(255,255,255,1)'); gr.addColorStop(0.3, 'rgba(255,240,180,0.9)'); gr.addColorStop(1, 'rgba(255,200,80,0)'); g.fillStyle = gr; g.fillRect(0, 0, 64, 64); });
}
const NP = 220;
const pGeo = new THREE.BufferGeometry(); pGeo.setAttribute('position', new THREE.BufferAttribute(new Float32Array(NP * 3), 3));
const pMat = new THREE.PointsMaterial({ size: 0.32, map: glowSprite(), transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, color: '#ffd46b', toneMapped: false });
const parts = new THREE.Points(pGeo, pMat); parts.frustumCulled = false;
function flowParticles(scene, a, b, t, amount, color = '#ffd46b') {
  if (parts.parent !== scene) scene.add(parts);
  parts.visible = amount > 0.01; pMat.color.set(color); pMat.opacity = clamp(amount);
  const arr = pGeo.attributes.position.array, r = rng(99);
  const mid = a.clone().add(b).multiplyScalar(0.5); mid.y += 1.0;
  for (let i = 0; i < NP; i++) {
    const ph = r(), sp = 0.6 + r() * 0.5, ox = (r() - 0.5) * 0.5, oy = (r() - 0.5) * 0.5, oz = (r() - 0.5) * 0.5;
    const u = (ph + t * sp * 0.7) % 1;
    const p1 = a.clone().lerp(mid, u), p2 = mid.clone().lerp(b, u), p = p1.lerp(p2, u);
    const wob = Math.sin(u * Math.PI);
    arr[i * 3] = p.x + ox * wob + Math.sin(t * 3 + i) * 0.15 * wob; arr[i * 3 + 1] = p.y + oy * wob; arr[i * 3 + 2] = p.z + oz * wob;
  }
  pGeo.attributes.position.needsUpdate = true;
}
function hideParticles() { parts.visible = false; }

// ------------------------------------------------------------------ helpers: placing chars
const allChars = [hero, mom, oldman, oldwoman, oldhusband, ...crowd];
function place(scene, c, x, z, rotY = 0, y = 0) {
  if (c.root.parent !== scene) scene.add(c.root);
  c.root.visible = true; c.root.position.set(x, y, z); c.root.rotation.set(0, rotY, 0); c.reset(); c.label = null;
}
function hideAll() { for (const c of allChars) c.root.visible = false; hideParticles(); }
function sit(c) {
  c.legL.rotation.x = c.legR.rotation.x = -Math.PI / 2; c.body.position.y = -0.0;
  c.armL.rotation.x = c.armR.rotation.x = -0.5;
}
const facing = (from, to) => Math.atan2(to.x - from.x, to.z - from.z);

// ------------------------------------------------------------------ labels
function yearsLabel(y) {
  if (y >= 1) return `${Math.floor(y)} ANOS`;
  const d = y * 365; if (d >= 2) return `${Math.floor(d)} DIAS`; return '1 DIA';
}
function fmtClock(sec) {
  sec = Math.max(0, Math.floor(sec)); const h = Math.floor(sec / 3600), m = Math.floor(sec / 60) % 60, s = sec % 60;
  return `${h}h ${String(m).padStart(2, '0')}m ${String(s).padStart(2, '0')}s`;
}

// ------------------------------------------------------------------ shots
const EV = TL.ev, S = TL.starts;
function shotAt(t) { let s = TL.cuts[0]; for (const c of TL.cuts) if (t >= c.t) s = c; return s; }
function nextCut(name) { const i = TL.cuts.findIndex(c => c.name === name); return i + 1 < TL.cuts.length ? TL.cuts[i + 1].t : TL.total; }

const R0 = rng(1234);
const crowdPaths = crowd.map((c, i) => {
  const a = R0() * Math.PI * 2, R = 6 + R0() * 16;
  return { x: Math.cos(a) * R, z: Math.sin(a) * R - 4, dir: R0() * Math.PI * 2, sp: 2 + R0() * 1.6, yrs: [72, 8, 41, 0.25, 19, 55, 33, 87, 4, 26, 63, 12, 0.5, 47, 91, 29][i] };
});

const PR = 0.55, MC = V(-2.6, 0, -2.4);
function pair(sc, gap) {
  const dir = V(Math.sin(PR), 0, Math.cos(PR));
  const mp = MC.clone().addScaledVector(dir, -gap / 2), hp = MC.clone().addScaledVector(dir, gap / 2);
  place(sc, mom, mp.x, mp.z, PR); place(sc, hero, hp.x, hp.z, PR + Math.PI);
  return { mp, hp };
}
const shots = {
  crowd(lt, T) {
    const sc = town; sky(sc, 'day');
    crowd.forEach((c, i) => {
      const p = crowdPaths[i]; const d = p.sp * (T + 3);
      const x = p.x + Math.sin(p.dir) * d * 0.4, z = p.z + Math.cos(p.dir) * d * 0.4;
      place(sc, c, x, z, p.dir); c.walk(T + i, 0.8 + p.sp * 0.1);
      c.label = { text: yearsLabel(p.yrs), color: p.yrs < 1 ? '#ff4d4d' : '#ffffff', size: 54, alpha: ease((lt - 0.15 - i * 0.05) / 0.25) };
    });
    place(sc, hero, 0, 4, 0); hero.idle(T); hero.setFace({ eyes: 'dot', mouth: 'smile' });
    hero.head.rotation.x = -0.12;
    hero.label = { text: '70 ANOS', color: '#3fe0ff', size: 64, alpha: ease((lt - 0.4) / 0.25) };
    const k = ease(lt / 3.4);
    cam.position.set(lerp(-4, 2, k), lerp(30, 9, k), lerp(34, 22, k)); cam.lookAt(0, lerp(2, 4.5, k), lerp(-4, 2, k)); cam.fov = 50;
    return sc;
  },
  oldman(lt, T) {
    const sc = town; sky(sc, 'day');
    const b = bench.position;
    place(sc, oldman, b.x, b.z, bench.rotation.y); sit(oldman); oldman.root.position.y = 0.05;
    oldman.root.translateZ(0.3); oldman.idle(T, 0.5);
    oldman.setFace({ eyes: 'happy', mouth: 'smile' });
    oldman.label = { text: fmtClock(2 * 3600 + 14 * 60 + 9 - lt * 6), color: '#ffd23f', size: 70, alpha: ease(lt / 0.2), tick: true };
    crowd.slice(0, 4).forEach((c, i) => { place(sc, c, b.x - 22 + i * 6, b.z - 22 - i * 2, 0.9); c.walk(T + i); c.label = { text: yearsLabel(crowdPaths[i].yrs), color: '#fff', size: 44, alpha: 0.9 }; });
    const f = V(Math.sin(bench.rotation.y), 0, Math.cos(bench.rotation.y));
    const tgt = V(b.x, 5.0, b.z);
    const dist = lerp(11, 8, ease(lt / 2.3));
    cam.position.set(b.x + f.x * dist + 1.2, 5.6, b.z + f.z * dist + 0.5); cam.lookAt(tgt.x, 5.4, tgt.z); cam.fov = 50;
    return sc;
  },
  me70(lt, T) {
    const sc = town; sky(sc, 'day');
    place(sc, hero, 0, 4, 0.15);
    const up = back(lt / 0.35);
    hero.armL.rotation.z = -lerp(0.06, 2.6, up); hero.armR.rotation.z = lerp(0.06, 2.6, up);
    hero.body.position.y = Math.abs(Math.sin(lt * 7)) * 0.35 * up;
    hero.setFace({ eyes: 'happy', mouth: 'open' });
    const pop = back((T - EV.setenta + 0.05) / 0.3);
    hero.label = { text: '70 ANOS', color: '#3fe0ff', size: 96 * Math.max(0.01, pop), alpha: clamp(pop * 3) };
    crowd.slice(4, 9).forEach((c, i) => { place(sc, c, -10 + i * 5, -8 - (i % 2) * 4, 0.3 * (i - 2)); c.idle(T + i); c.label = { text: yearsLabel(crowdPaths[i + 4].yrs), color: '#fff', size: 40, alpha: 0.85 }; });
    cam.position.set(0.5, 4.8, lerp(15, 13, lt / 2)); cam.lookAt(0, 4.8, 4); cam.fov = 50;
    return sc;
  },
  door(lt, T) {
    const sc = kit; hideAll();
    place(sc, mom, -3.6, -4.4, Math.PI); mom.idle(T); mom.armL.rotation.x = -0.9; mom.armR.rotation.x = -1.1 + Math.sin(T * 6) * 0.2;
    mom.label = { text: '3 DIAS', color: '#ff3838', size: 60, alpha: ease((T - EV.vermelho + 0.6) / 0.4) };
    const wk = clamp(lt / 1.6);
    place(sc, hero, lerp(-9, -5.5, wk), lerp(5, 4, wk), -1.9 + wk * 1.0 + Math.PI * 0.0);
    hero.root.rotation.y = facing(hero.root.position, mom.root.position);
    if (wk < 1) hero.walk(T); else hero.idle(T);
    hero.setFace({ eyes: 'dot', mouth: 'smile' });
    cam.position.set(lerp(-6, -5, wk), 7.5, 14); cam.lookAt(-4, 4.6, -3); cam.fov = 52;
    return sc;
  },
  mom3(lt, T) {
    const sc = kit; hideAll();
    place(sc, mom, -3.6, -4.4, Math.PI); mom.idle(T);
    const turn = ease(lt / 0.4); mom.root.rotation.y = lerp(Math.PI, 0.25, turn);
    mom.setFace({ eyes: 'dot', mouth: 'smile' });
    const pulse = 1 + 0.08 * Math.sin(T * 9);
    const left = 3 * 86400 - (T - EV.vermelho) * 3;
    mom.label = { text: '3 DIAS', color: '#ff2d2d', size: 120 * pulse * back((T - EV.tres + 0.1) / 0.3) + 0.01, alpha: 1, sub: fmtClock(left).replace(/^(\d+)h/, (m, h) => h + 'h'), subColor: '#ffb3b3', glow: '#ff0000' };
    cam.position.set(-2.6, 6.1, lerp(5.5, 3.6, ease(lt / 2.5))); cam.lookAt(-3.6, 5.6, -4.4); cam.fov = 48;
    return sc;
  },
  momsmile(lt, T) {
    const sc = kit; hideAll();
    place(sc, mom, -3.6, -4.4, 0.25); mom.idle(T);
    mom.setFace({ eyes: 'happy', mouth: 'open' });
    mom.armR.rotation.x = -1.2 - Math.sin(T * 8) * 0.25; mom.armR.rotation.z = 0.5;
    mom.label = { text: '3 DIAS', color: '#ff2d2d', size: 76, alpha: 1, sub: fmtClock(3 * 86400 - (T - EV.vermelho) * 3), subColor: '#ffb3b3' };
    cam.position.set(lerp(1.2, 0.4, lt / 2.8), 5.4, 4.2); cam.lookAt(-3.4, 5.0, -4.4); cam.fov = 46;
    return sc;
  },
  couple(lt, T) {
    const sc = town; sky(sc, 'sunset');
    const b = bench.position, ry = bench.rotation.y;
    const right = V(Math.cos(ry), 0, -Math.sin(ry));
    place(sc, oldhusband, b.x - right.x * 1.2, b.z - right.z * 1.2, ry); sit(oldhusband); oldhusband.root.translateZ(0.3);
    place(sc, oldwoman, b.x + right.x * 1.2, b.z + right.z * 1.2, ry); sit(oldwoman); oldwoman.root.translateZ(0.3);
    oldhusband.root.rotation.y = ry + 0.5; oldwoman.root.rotation.y = ry - 0.5;
    oldhusband.armL.rotation.x = oldhusband.armR.rotation.x = -1.4; oldhusband.armR.rotation.z = -0.5; oldhusband.armL.rotation.z = 0.5;
    oldwoman.armL.rotation.x = oldwoman.armR.rotation.x = -1.4; oldwoman.armR.rotation.z = -0.5; oldwoman.armL.rotation.z = 0.5;
    oldhusband.setFace({ eyes: 'closed', mouth: 'smile' }); oldwoman.setFace({ eyes: 'closed', mouth: 'smile', tears: lt > 1.6 });
    const k = clamp((T - EV.passar) / 2.2);
    oldhusband.label = { text: `${Math.round(lerp(40, 22, k))} ANOS`, color: k > 0 ? '#ffb347' : '#fff', size: 58, alpha: ease(lt / 0.3) };
    oldwoman.label = { text: k < 0.08 ? '1 DIA' : `${Math.max(1, Math.round(lerp(0, 18, k)))} ANOS`, color: k < 0.08 ? '#ff4d4d' : '#7dffa1', size: 58, alpha: ease(lt / 0.3) };
    flowParticles(sc, oldhusband.headTop().add(V(0, 0.3, 0)), oldwoman.headTop().add(V(0, 0.3, 0)), T, k > 0 ? 1 : 0);
    const a = ry + lerp(-0.35, 0.25, lt / 3.5);
    cam.position.set(b.x + Math.sin(a) * 15, 6.5, b.z + Math.cos(a) * 15); cam.lookAt(b.x, 4.6, b.z); cam.fov = 48;
    return sc;
  },
  determined(lt, T) {
    const sc = town; sky(sc, 'sunset');
    place(sc, hero, 0, 6, 0.0); hero.idle(T);
    hero.setFace({ eyes: 'dot', mouth: 'flat', brows: 'angry' });
    hero.label = { text: '70 ANOS', color: '#3fe0ff', size: 64, alpha: 1 };
    const fist = ease((lt - 0.2) / 0.25); hero.armR.rotation.x = -lerp(0, 2.2, fist); hero.armR.rotation.z = lerp(0.06, -0.3, fist);
    cam.position.set(0.6, 4.6, lerp(16.5, 14.5, ease(lt / 1.6))); cam.lookAt(0, 4.9, 6); cam.fov = 44;
    return sc;
  },
  hug(lt, T) {
    const sc = kit; hideAll();
    const { mp, hp } = pair(sc, 1.95);
    for (const c of [mom, hero]) { c.armL.rotation.x = c.armR.rotation.x = -1.45; c.armL.rotation.z = 0.55; c.armR.rotation.z = -0.55; c.body.position.y = Math.sin(T * 2) * 0.02; }
    mom.head.rotation.y = 0.5; hero.head.rotation.y = -0.4; mom.head.rotation.z = 0.08;
    hero.setFace({ eyes: 'closed', mouth: 'flat' });
    mom.setFace({ eyes: 'wide', mouth: 'o' });
    const k = clamp((T - EV.cair + 0.6) / (nextCut('hug') - EV.cair + 0.6));
    const mine = lerp(70, 24, Math.pow(k, 1.3));
    hero.label = { text: yearsLabel(mine), color: k > 0.02 ? '#ff4d4d' : '#3fe0ff', size: 66, alpha: 1, shake: k > 0.02 ? 4 : 0 };
    const hers = (70 - mine);
    mom.label = { text: hers < 0.05 ? '3 DIAS' : yearsLabel(hers), color: hers < 0.05 ? '#ff2d2d' : '#7dffa1', size: 66, alpha: 1 };
    flowParticles(sc, hero.headTop().add(V(0, 0.4, 0)), mom.headTop().add(V(0, 0.4, 0)), T, clamp((T - EV.abracei) / 0.5));
    const a = PR + lerp(1.0, 1.3, lt / 3.6), mid = mp.clone().lerp(hp, 0.5);
    cam.position.set(mid.x + Math.sin(a) * 10, 6.6, mid.z + Math.cos(a) * 10); cam.lookAt(mid.x, 5.1, mid.z); cam.fov = 46;
    return sc;
  },
  cry(lt, T) {
    const sc = kit; hideAll();
    const { mp, hp } = pair(sc, 1.95);
    for (const c of [mom, hero]) { c.armL.rotation.x = c.armR.rotation.x = -1.45; c.armL.rotation.z = 0.55; c.armR.rotation.z = -0.55; }
    mom.head.rotation.y = 0.55; mom.head.rotation.x = -0.15; hero.head.rotation.y = -0.5; hero.label = null;
    const yell = T > EV.para - 0.1;
    mom.setFace({ eyes: yell ? 'squeeze' : 'closed', mouth: 'cry', tears: true, brows: 'sad' });
    hero.setFace({ eyes: 'closed', mouth: 'flat' });
    const k = clamp((T - EV.cair + 0.6) / (nextCut('hug') - EV.cair + 0.6));
    const mine0 = 24, mine = lerp(mine0, 12, clamp(lt / 3));
    mom.label = { text: yearsLabel(70 - mine), color: '#7dffa1', size: 70, alpha: 1 };
    hero.label = { text: yearsLabel(mine), color: '#ff4d4d', size: 60, alpha: 1, shake: 4 };
    flowParticles(sc, hero.headTop().add(V(0, 0.4, 0)), mom.headTop().add(V(0, 0.4, 0)), T, 0.8);
    const sh = yell ? Math.exp(-(T - EV.para) * 3) * 0.25 : 0;
    const a = PR + 1.05, d = lerp(7.6, 6.0, ease(lt / 4));
    cam.position.set(mp.x + Math.sin(a) * d + Math.sin(T * 40) * sh, 6.1 + Math.cos(T * 37) * sh, mp.z + Math.cos(a) * d); cam.lookAt(mp.x, 5.5, mp.z); cam.fov = 44;
    return sc;
  },
  release(lt, T) {
    const sc = kit; hideAll();
    const sp = ease(lt / 0.6);
    const mp = V(lerp(-3.4, -4.9, sp), 0, -2.8), hp = V(lerp(-1.6, 0.0, sp), 0, -2.3);
    place(sc, mom, mp.x, mp.z, facing(mp, hp) - lerp(0, 0.75, sp)); place(sc, hero, hp.x, hp.z, facing(hp, mp) + lerp(0, 0.75, sp));
    for (const c of [mom, hero]) { c.armL.rotation.x = c.armR.rotation.x = lerp(-1.45, -0.5, sp); c.armL.rotation.z = 0.2; c.armR.rotation.z = -0.2; }
    mom.setFace({ eyes: 'dot', mouth: 'o', tears: true, brows: 'sad' }); hero.setFace({ eyes: 'dot', mouth: 'smile' });
    mom.label = { text: '58 ANOS', color: '#7dffa1', size: 72, alpha: 1, glow: '#00ff88' };
    const g = T > EV.virou - 0.5;
    const chars = '0123456789?#%';
    hero.label = { text: g ? chars[Math.floor(T * 30) % chars.length] + chars[Math.floor(T * 23) % chars.length] + ' ANOS' : '12 ANOS', color: g ? '#c77dff' : '#ff4d4d', size: 64, alpha: 1, shake: g ? 7 : 2 };
    cam.position.set(-2.4, 6.4, lerp(11.5, 12.5, lt / 3.5)); cam.lookAt(-2.4, 4.6, -2.5); cam.fov = 50;
    return sc;
  },
  question(lt, T) {
    const sc = kit; hideAll();
    place(sc, hero, -2.2, 0.6, Math.PI * 0.1); hero.setFace({ eyes: 'wide', mouth: 'o', drop: true });
    hero.head.rotation.x = -0.25; hero.idle(T);
    place(sc, mom, -3.4, -3.4, 0.3); mom.setFace({ eyes: 'dot', mouth: 'o', tears: true, brows: 'sad' }); mom.label = { text: '58 ANOS', color: '#7dffa1', size: 50, alpha: 0.9 };
    const pop = back((T - EV.interrogacao + 0.25) / 0.35);
    hero.label = { text: '?', color: '#c77dff', size: 230 * Math.max(0.01, pop) * (1 + 0.05 * Math.sin(T * 8)), alpha: clamp(pop * 3), glow: '#a020f0' };
    cam.position.set(-1.6, lerp(3.2, 2.6, lt / 2.5), lerp(9.5, 7.8, ease(lt / 2.5))); cam.lookAt(-2.2, 6.4, 0.6); cam.fov = 52;
    return sc;
  },
  endings(lt, T) {
    const sc = town; sky(sc, 'sunset');
    place(sc, hero, 0, 8, 0.1); hero.idle(T); hero.setFace({ eyes: 'dot', mouth: 'wavy', brows: 'sad', drop: true });
    hero.label = { text: '?', color: '#c77dff', size: 170 * (1 + 0.05 * Math.sin(T * 6)), alpha: 1, glow: '#a020f0' };
    cam.position.set(lerp(1.5, 0.8, lt / 8), 5.6, lerp(21, 19.5, lt / 8)); cam.lookAt(0, 2.4, 8); cam.fov = 50;
    tHemi.intensity = 1.6;
    return sc;
  },
};

function sky(sc, kind) {
  if (sc !== town) return;
  const sunset = kind === 'sunset';
  townSky.material.map = sunset ? skySunset : skyDay;
  tSun.color.set(sunset ? '#ffb070' : '#fff6e0'); tSun.intensity = sunset ? 2.2 : 2.6;
  tSun.position.set(sunset ? -60 : -30, sunset ? 22 : 50, sunset ? -10 : 25);
  tHemi.color.set(sunset ? '#ffb7a0' : '#cfe8ff'); tHemi.groundColor.set(sunset ? '#6b4a6a' : '#8fbf6a'); tHemi.intensity = sunset ? 1.0 : 1.25;
}

// ------------------------------------------------------------------ overlay (labels, captions, cards)
function outlinedText(text, x, y, size, fill, opts = {}) {
  ov.save();
  ov.font = `${opts.weight || 900} ${size}px Pop`; ov.textAlign = 'center'; ov.textBaseline = 'middle';
  ov.lineJoin = 'round'; ov.miterLimit = 2;
  if (opts.glow) { ov.shadowColor = opts.glow; ov.shadowBlur = size * 0.45; ov.fillStyle = fill; ov.fillText(text, x, y); ov.shadowBlur = 0; }
  ov.strokeStyle = opts.stroke || '#000'; ov.lineWidth = Math.max(6, size * (opts.sw || 0.2));
  ov.strokeText(text, x, y);
  ov.fillStyle = fill; ov.fillText(text, x, y);
  ov.restore();
}

function drawLabels(T) {
  const items = [];
  for (const c of allChars) {
    if (!c.root.visible || !c.label || c.label.alpha <= 0.01) continue;
    const p = c.headTop().add(V(0, 0.55, 0)); p.project(cam);
    if (p.z > 1 || p.z < -1) continue;
    const dist = cam.position.distanceTo(c.root.position);
    items.push({ c, x: (p.x + 1) / 2 * W, y: (1 - p.y) / 2 * H, dist });
  }
  items.sort((a, b) => b.dist - a.dist);
  for (const it of items) {
    it.sz = it.c.label.size * clamp(14 / it.dist, 0.35, 1.15);
    ov.font = `900 ${it.sz}px Pop`; it.w = ov.measureText(it.c.label.text).width + it.sz * 0.3;
  }
  for (let iter = 0; iter < 6; iter++) for (const a of items) for (const b of items) {
    if (a === b || a.x > b.x) continue;
    const need = (a.w + b.w) / 2 - (b.x - a.x);
    if (need > 0 && Math.abs(a.y - b.y) < (a.sz + b.sz) * 0.5) { a.x -= need / 2; b.x += need / 2; }
  }
  for (const { c, x, y, sz } of items) {
    const L = c.label; if (sz < 6) continue;
    const sx = L.shake ? Math.sin(T * 61) * L.shake : 0, sy = L.shake ? Math.cos(T * 53) * L.shake : 0;
    ov.globalAlpha = clamp(L.alpha);
    outlinedText(L.text, x + sx, y - sz * 0.45 + sy, sz, L.color, { glow: L.glow, sw: 0.22 });
    if (L.sub) outlinedText(L.sub, x, y - sz * 0.45 + sz * 0.8, sz * 0.36, L.subColor || '#fff', { weight: 800, sw: 0.22 });
    ov.globalAlpha = 1;
  }
}

function drawCaption(T) {
  const c = TL.caps.find(c => T >= c.t0 && T < c.t1);
  if (!c) return;
  const k = back((T - c.t0) / 0.12);
  const size = 132 * lerp(0.7, 1, k);
  const cy = shotAt(T).name === 'endings' ? 1520 : 1470;
  outlinedText(c.w, W / 2, cy, size, c.key ? '#ffd21f' : '#ffffff', { sw: 0.2 });
}

function card(x, y, w, h, color, title, text, a, sc) {
  if (a <= 0) return;
  ov.save(); ov.globalAlpha = clamp(a); ov.translate(x, y); ov.scale(sc, sc);
  ov.shadowColor = 'rgba(0,0,0,0.45)'; ov.shadowBlur = 30; ov.shadowOffsetY = 10;
  ov.fillStyle = color; ov.beginPath(); ov.roundRect(-w / 2, -h / 2, w, h, 36); ov.fill();
  ov.shadowColor = 'transparent';
  ov.lineWidth = 10; ov.strokeStyle = '#fff'; ov.stroke();
  ov.restore();
  ov.save(); ov.globalAlpha = clamp(a); ov.translate(x, y); ov.scale(sc, sc);
  ov.font = '900 70px Pop'; ov.textAlign = 'center'; ov.textBaseline = 'middle'; ov.fillStyle = '#fff';
  ov.lineWidth = 12; ov.strokeStyle = 'rgba(0,0,0,0.55)'; ov.lineJoin = 'round';
  ov.strokeText(title, 0, -h / 2 + 66); ov.fillText(title, 0, -h / 2 + 66);
  ov.font = '800 46px Pop';
  text.forEach((ln, i) => { ov.strokeText(ln, 0, -h / 2 + 145 + i * 58); ov.fillText(ln, 0, -h / 2 + 150 + i * 58); });
  ov.restore();
}

function drawEndCards(T) {
  if (T < EV.final1 - 0.2) return;
  const a1 = back((T - EV.final1 + 0.15) / 0.3), a2 = back((T - EV.final2 + 0.15) / 0.3);
  card(W / 2, 1010, 900, 230, '#22b05a', 'FINAL 1', ['Uma segunda chance'], clamp(a1 * 2), lerp(0.6, 1, a1));
  card(W / 2, 1270, 900, 230, '#e23b4a', 'FINAL 2', ['Só 1 dia pra me despedir'], clamp(a2 * 2), lerp(0.6, 1, a2));
  const a3 = back((T - EV.comenta + 0.1) / 0.3);
  if (T > EV.comenta - 0.1) {
    ov.save(); ov.globalAlpha = clamp(a3 * 2);
    const pulse = 1 + 0.04 * Math.sin(T * 10);
    outlinedText('COMENTA 1 OU 2 👇', W / 2, 1690, 86 * lerp(0.6, 1, a3) * pulse, '#ffd21f', { sw: 0.2 });
    outlinedText('PARTE 2 EM BREVE', W / 2, 1790, 50, '#ffffff', { weight: 800, sw: 0.22 });
    ov.restore();
  }
}

function drawHook(T) {
  // small persistent tag on top to reinforce the absurd rule during the hook
  if (T > TL.starts[1] + 1.2) return;
  const a = ease(T / 0.2) * (1 - ease((T - TL.starts[1] - 0.9) / 0.3));
  ov.save(); ov.globalAlpha = a;
  ov.fillStyle = 'rgba(0,0,0,0.55)'; ov.beginPath(); ov.roundRect(170, 150, 740, 110, 30); ov.fill();
  ov.restore(); ov.globalAlpha = a;
  outlinedText('⏳ O NÚMERO = SEU TEMPO DE VIDA', W / 2, 206, 46, '#ffffff', { weight: 800, sw: 0.12 });
  ov.globalAlpha = 1;
}

function postFX(T, name) {
  // flash on hard cuts + vignette for dramatic shots
  let flash = 0;
  for (const c of TL.cuts) { const d = T - c.t; if (d >= 0 && d < 0.18 && c.t > 0) flash = Math.max(flash, (1 - d / 0.18) * 0.35); }
  if (['question', 'cry', 'hug'].includes(name)) {
    const g = ov.createRadialGradient(W / 2, H / 2, H * 0.25, W / 2, H / 2, H * 0.7);
    g.addColorStop(0, 'rgba(0,0,0,0)'); g.addColorStop(1, name === 'question' ? 'rgba(20,0,40,0.75)' : 'rgba(0,0,0,0.45)');
    ov.fillStyle = g; ov.fillRect(0, 0, W, H);
  }
  if (flash > 0) { ov.fillStyle = `rgba(255,255,255,${flash})`; ov.fillRect(0, 0, W, H); }
}

// key-word punch zoom
const KEYT = TL.caps.filter(c => c.key).map(c => c.t0);
function punch(T) { let z = 0; for (const k of KEYT) { const d = T - k; if (d >= 0 && d < 0.6) z += 0.07 * Math.exp(-d / 0.13); } return z; }

window.renderAt = (T) => {
  const s = shotAt(T);
  for (const c of allChars) c.root.visible = false;
  hideParticles();
  if (s.name === 'question') { kLamp.intensity = 40 * (0.35 + 0.65 * (Math.sin(T * 23) > -0.3 ? 1 : 0.2)); kHemi.intensity = 0.55; }
  else { kLamp.intensity = 40; kHemi.intensity = 1.3; }
  const sc = shots[s.name](T - s.t, T);
  cam.fov = cam.fov * (1 - punch(T)); cam.updateProjectionMatrix();
  renderer.render(sc, cam);
  ov.clearRect(0, 0, W, H);
  postFX(T, s.name);
  drawLabels(T);
  drawHook(T);
  drawEndCards(T);
  drawCaption(T);
  return s.name;
};
window.TOTAL = TL.total;
window.ready = true;
