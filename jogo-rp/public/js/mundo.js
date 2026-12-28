// Cidade: geometria estática fundida em poucas malhas (poucas draw calls = roda no celular).
class Malha {
  constructor() { this.p = []; this.n = []; this.c = []; this.u = []; }
  add(geo, cor, x = 0, y = 0, z = 0, o = {}) {
    const g = geo.index ? geo.toNonIndexed() : geo.clone();
    const m = new THREE.Matrix4().compose(new THREE.Vector3(x, y, z),
      new THREE.Quaternion().setFromEuler(new THREE.Euler(o.rx || 0, o.ry || 0, o.rz || 0)),
      new THREE.Vector3(o.sx || 1, o.sy || 1, o.sz || 1));
    g.applyMatrix4(m);
    const c = new THREE.Color(cor), P = g.attributes.position.array, Nn = g.attributes.normal.array;
    for (let i = 0; i < P.length; i += 3) {
      this.p.push(P[i], P[i + 1], P[i + 2]); this.n.push(Nn[i], Nn[i + 1], Nn[i + 2]); this.c.push(c.r, c.g, c.b);
      if (Math.abs(Nn[i + 1]) > .5) this.u.push(.004, .004);
      else this.u.push((Math.abs(Nn[i]) > .5 ? P[i + 2] : P[i]) / 16, P[i + 1] / 14);
    }
    g.dispose(); return this;
  }
  box(cor, x, y, z, w, h, d, o) { return this.add(Malha.cubo, cor, x, y, z, { ...o, sx: w, sy: h, sz: d }); }
  geo(esc) { // esc: refaz o UV em metros do mundo, para texturas de superfície
    if (esc) for (let i = 0; i < this.p.length / 3; i++) { const [x, y, z] = this.p.slice(i * 3, i * 3 + 3), top = Math.abs(this.n[i * 3 + 1]) > .5; this.u[i * 2] = (top || Math.abs(this.n[i * 3]) <= .5 ? x : z) / esc; this.u[i * 2 + 1] = (top ? z : y) / esc; }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(this.p, 3));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(this.n, 3));
    g.setAttribute('color', new THREE.Float32BufferAttribute(this.c, 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(this.u, 2));
    return g;
  }
}
Malha.cubo = new THREE.BoxGeometry(1, 1, 1);
const cil = (a, b, h, s = 8) => new THREE.CylinderGeometry(a, b, h, s);
const matVC = new THREE.MeshLambertMaterial({ vertexColors: true });

const Mundo = {
  blocos: Array.from({ length: N * N }, () => []), // colisores por quadra
  vagas: [],                                       // carros estacionados
  colisor(i, j, x, z, w, d, h) { this.blocos[j * N + i].push([x - w / 2, z - d / 2, x + w / 2, z + d / 2, h]); },

  chao(x, z) {
    if (x > PRAIA) return x < PRAIA + 24 ? .12 : .12 - (x - PRAIA - 24) * .055;
    if (x < -H - 9 || z < -H - 9 || z > H + 9) return .15;
    const fx = ((x + H) % CELL + CELL) % CELL, fz = ((z + H) % CELL + CELL) % CELL, r = ROAD / 2;
    return fx > r && fx < CELL - r && fz > r && fz < CELL - r ? .15 : 0;
  },

  // empurra um círculo pra fora dos prédios; devolve a normal se bateu
  colide(o, r) {
    let bateu = null;
    const i = Math.floor((o.x + H) / CELL), j = Math.floor((o.z + H) / CELL);
    if (i >= 0 && j >= 0 && i < N && j < N) for (const b of this.blocos[j * N + i]) {
      const px = clamp(o.x, b[0], b[2]), pz = clamp(o.z, b[1], b[3]);
      let dx = o.x - px, dz = o.z - pz, d = Math.hypot(dx, dz);
      if (d >= r) continue;
      if (d < 1e-6) { // centro dentro da caixa: sai pela face mais próxima
        const f = [[o.x - b[0], -1, 0], [b[2] - o.x, 1, 0], [o.z - b[1], 0, -1], [b[3] - o.z, 0, 1]].sort((a, c) => a[0] - c[0])[0];
        o.x += f[1] * (f[0] + r); o.z += f[2] * (f[0] + r); bateu = { x: f[1], z: f[2] };
      } else { dx /= d; dz /= d; o.x = px + dx * r; o.z = pz + dz * r; bateu = { x: dx, z: dz }; }
    }
    const cx = clamp(o.x, LIM.x0 + r, LIM.x1 - r), cz = clamp(o.z, LIM.z0 + r, LIM.z1 - r);
    if (cx !== o.x || cz !== o.z) { bateu = { x: Math.sign(cx - o.x), z: Math.sign(cz - o.z) }; o.x = cx; o.z = cz; }
    return bateu;
  },
  dentro(x, y, z) {
    const i = Math.floor((x + H) / CELL), j = Math.floor((z + H) / CELL);
    if (i < 0 || j < 0 || i >= N || j >= N) return false;
    return this.blocos[j * N + i].some(b => x > b[0] - .3 && x < b[2] + .3 && z > b[1] - .3 && z < b[3] + .3 && y < b[4]);
  },
  visivel(a, b) { // linha livre entre dois pontos?
    const d = dist(a, b), n = Math.ceil(d / 2);
    for (let k = 1; k < n; k++) if (this.dentro(lerp(a.x, b.x, k / n), 1.4, lerp(a.z, b.z, k / n))) return false;
    return true;
  },
  calcada() { // ponto aleatório de calçada
    const i = Math.random() * N | 0, j = Math.random() * N | 0, s = Math.random() * 4 | 0;
    const x = (i + .5) * CELL - H, z = (j + .5) * CELL - H, t = rnd(-22, 22);
    return s === 0 ? { x: x + t, z: z + 29 } : s === 1 ? { x: x + t, z: z - 29 } : s === 2 ? { x: x + 29, z: z + t } : { x: x - 29, z: z + t };
  },

  texJanelas(luz) {
    const c = document.createElement('canvas'); c.width = c.height = 256; const g = c.getContext('2d'), r = semente(9); g.scale(2, 2);
    g.fillStyle = luz ? '#000' : '#fff'; g.fillRect(0, 0, 128, 128);
    for (let y = 0; y < 4; y++) for (let x = 0; x < 4; x++) {
      const v = r();
      g.fillStyle = luz ? (v < .5 ? ['#ffd9a0', '#ffc27a', '#bfe9ff'][v * 6 | 0] : '#000') : (v < .5 ? '#5f8794' : '#4a6d7a');
      g.fillRect(x * 32 + 7, y * 32 + 7, 18, 17);
      if (!luz) { g.fillStyle = 'rgba(255,255,255,.28)'; g.fillRect(x * 32 + 7, y * 32 + 7, 18, 5); g.fillStyle = '#d9d5cc'; g.fillRect(x * 32 + 5, y * 32 + 25, 22, 2); }
    }
    if (!luz) { // reboco com grão
      const im = g.getImageData(0, 0, 256, 256), q = Ruido.base.image.data; for (let i = 0; i < 65536; i++) { const k = .86 + (q[i * 4 + 1] * .6 + q[i * 4 + 2] * .4) / 255 * .16; for (let j = 0; j < 3; j++) im.data[i * 4 + j] *= k; } g.putImageData(im, 0, 0);
    }
    const t = new THREE.CanvasTexture(c); t.wrapS = t.wrapT = THREE.RepeatWrapping; t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; return t;
  },
  // relevo e rugosidade da fachada: vidro recuado e liso, reboco áspero, peitoril saliente
  mapasFachada() {
    const T = 256, h = new Float32Array(T * T), ru = new Float32Array(T * T), q = Ruido.base.image.data;
    for (let i = 0; i < T * T; i++) { const x = (i % T) % 64, y = (T - 1 - (i / T | 0)) % 64, vid = x >= 14 && x < 50 && y >= 14 && y < 48, moldura = x >= 11 && x < 53 && y >= 11 && y < 54; h[i] = vid ? (Math.abs(x - 32) < 1.5 ? .5 : 0) : moldura ? 1.5 : 1 + q[i * 4 + 2] / 255 * .22; ru[i] = vid ? 26 : 190 + q[i * 4 + 1] / 255 * 60; }
    return { normalMap: Ruido.normal(h, T, 1.5), roughnessMap: Ruido.tex(T, (x, y, i) => [ru[i], ru[i], ru[i]]) };
  },
  // interior das vitrines: 4 variações (manequins, prateleiras, café, cortina)
  texVitrine() {
    const c = document.createElement('canvas'); c.width = 512; c.height = 96; const g = c.getContext('2d'), r = semente(12);
    for (let k = 0; k < 4; k++) {
      g.save(); g.translate(k * 128, 0); const gr = g.createLinearGradient(0, 0, 0, 96); gr.addColorStop(0, '#ffffff'); gr.addColorStop(.35, '#c9c4bd'); gr.addColorStop(1, '#77706a'); g.fillStyle = gr; g.fillRect(0, 0, 128, 96); g.fillStyle = '#2d2a2c';
      if (k === 0) for (const x of [26, 62, 98]) { g.beginPath(); g.arc(x, 30, 6, 0, 7); g.fill(); g.fillStyle = ['#8a4a52', '#3f5f73', '#5d4a75'][x % 3]; g.fillRect(x - 10, 38, 20, 28); g.fillStyle = '#2d2a2c'; g.fillRect(x - 7, 66, 5, 30); g.fillRect(x + 2, 66, 5, 30); }
      if (k === 1) for (const y of [34, 62, 90]) { g.fillRect(4, y, 120, 3); for (let x = 7; x < 118;) { const w = 4 + r() * 8, h = 8 + r() * 14; g.fillStyle = ['#7d3f3a', '#3c6f6a', '#8a7440', '#474d63'][r() * 4 | 0]; g.fillRect(x, y - h, w, h); x += w + 2; } g.fillStyle = '#2d2a2c'; }
      if (k === 2) for (const x of [32, 94]) { g.fillRect(x - 1, 0, 2, 16); g.beginPath(); g.arc(x, 20, 9, Math.PI, 0); g.fill(); g.fillRect(x - 18, 64, 36, 4); g.fillRect(x - 2, 66, 4, 30); g.beginPath(); g.arc(x - 24, 50, 7, 0, 7); g.fill(); g.fillRect(x - 32, 58, 15, 38); }
      if (k === 3) { g.fillStyle = 'rgba(70,55,60,.55)'; for (let x = 0; x < 128; x += 9) g.fillRect(x, 0, 5, 96); }
      g.fillStyle = '#1b1e20'; g.fillRect(0, 0, 128, 4); g.fillRect(0, 92, 128, 4); g.fillRect(0, 0, 4, 96); g.fillRect(124, 0, 4, 96); g.fillRect(63, 0, 2, 96); g.restore();
    }
    const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; return t;
  },
  placa(txt, cor, x, y, z, w, h, ry = 0, fundo = '#0b2b31') {
    const c = document.createElement('canvas'); c.width = 512; c.height = Math.round(512 * h / w); const g = c.getContext('2d');
    g.fillStyle = fundo; g.fillRect(0, 0, 512, c.height); g.strokeStyle = cor; g.lineWidth = 8; g.strokeRect(10, 10, 492, c.height - 20);
    let s = c.height * .6; g.font = `800 ${s}px "Barlow Semi Condensed",Arial Narrow,sans-serif`;
    s *= Math.min(1, 450 / g.measureText(txt).width); g.font = `800 ${s}px "Barlow Semi Condensed",Arial Narrow,sans-serif`;
    g.fillStyle = cor; g.textAlign = 'center'; g.textBaseline = 'middle'; g.shadowColor = cor; g.shadowBlur = 14; g.fillText(txt, 256, c.height / 2 + 4);
    const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace;
    const m = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshBasicMaterial({ map: t, side: THREE.DoubleSide }));
    m.position.set(x, y, z); m.rotation.y = ry; this.cena.add(refletir(m)); (this.placas ||= []).push(m.material);
  },

  criar(cena, alta) {
    this.cena = cena; Ruido.criar(); GEo.tRuido.value = Ruido.base;
    const P = new Malha(), A = new Malha(), S = new Malha(), E = new Malha(), V = new Malha(), uvV = [], plano = new THREE.PlaneGeometry(1, 1), rv = semente(31), B = new Malha(), L = new Malha(), r = semente(77), R = (a, b) => a + r() * (b - a), esc = a => a[r() * a.length | 0];
    const palmeiras = [], arvores = [], postes = [], guarda = [];
    const PASTEL = ['#f7c9b6', '#f6e3b4', '#bfe3d8', '#f4b8c1', '#cfe3ee', '#fff3e2', '#f2a98f', '#a8d5c9'];
    const TORRE = ['#d8dcdc', '#a9b8bd', '#e6d9c4', '#8fa5ad', '#c7b6a2', '#eceae4'];

    // terreno e ruas
    A.box('#3b4145', 0, -1, 0, H * 2 + 18, 2, H * 2 + 18);
    for (const [x, z, w, d] of [[-H - 13, 0, 8, H * 2 + 34], [0, -H - 13, H * 2 + 18, 8], [0, H + 13, H * 2 + 18, 8]]) {
      P.box('#c9bfae', x, -1, z, w, 2.3, d);
    }
    P.box('#efe9dc', -H - 16.8, .5, 0, .5, .9, H * 2 + 34); P.box('#efe9dc', 0, .5, -H - 16.8, H * 2 + 34, .9, .5); P.box('#efe9dc', 0, .5, H + 16.8, H * 2 + 34, .9, .5);
    for (let k = 0; k <= N; k++) {
      const q = k * CELL - H;
      for (let m = 0; m < N; m++) {
        const c = (m + .5) * CELL - H;
        for (let t = -26; t <= 26; t += 6.5) { P.box('#f2c94c', q, .012, c + t, .22, .02, 3); P.box('#f2c94c', c + t, .012, q, 3, .02, .22); }
        for (const s of [-1, 1]) for (let f = -7.5; f <= 7.5; f += 2.5) { // faixas de pedestre
          P.box('#e9ecec', q + f, .012, c + s * 28.5, 1.2, .02, 3); P.box('#e9ecec', c + s * 28.5, .012, q + f, 3, .02, 1.2);
        }
      }
    }
    // praia
    const areia = new THREE.PlaneGeometry(90, H * 2 + 60, 30, 1).toNonIndexed(); areia.rotateX(-Math.PI / 2); areia.translate(PRAIA + 45, 0, 0);
    { const a = areia.attributes.position; for (let i = 0; i < a.count; i++) a.setY(i, this.chao(Math.max(a.getX(i), PRAIA + .1), 0)); areia.computeVertexNormals(); }
    S.add(areia, '#f3dcae');
    P.box('#e8b9a0', PRAIA + 2.5, .06, 0, 5, .2, H * 2 + 18);
    for (let z = -H; z < H; z += 4) P.box('#fbf4e6', PRAIA + 2.5, .165, z, 4.6, .01, 1.1);
    for (let k = 0; k < 46; k++) guarda.push([PRAIA + R(10, 24), .12, R(-H, H), R(0, 6), 1]);
    for (let z = -H + 8; z < H; z += 13) palmeiras.push([PRAIA + 6.5, .1, z + R(-2, 2), R(0, 6), R(.85, 1.25)]);
    for (const z of [-90, 60, 190]) { // posto salva-vidas
      const x = PRAIA + 22; P.box('#ff5a4e', x, 3, z, 3.4, 2.2, 3.4); P.box('#fff3e2', x, 4.3, z, 4.4, .3, 4.4); P.box('#fff3e2', x, 1.9, z, 4.4, .2, 4.4);
      for (const a of [-1, 1]) for (const b of [-1, 1]) P.box('#e2cfa8', x + a * 1.4, .9, z + b * 1.4, .25, 2, .25);
    }
    // píer + roda-gigante
    P.box('#b98d5f', PRAIA + 52, .5, -200, 74, .4, 14); for (let x = 20; x < 90; x += 8) for (const s of [-6, 6]) P.box('#7f5d3d', PRAIA + x, -2, -200 + s, .6, 5, .6);
    const roda = new Malha();
    roda.add(new THREE.TorusGeometry(15, .35, 6, 36), '#ff5a4e').add(new THREE.TorusGeometry(12.5, .18, 6, 36), '#ffe08a');
    for (let k = 0; k < 12; k++) { const a = k / 12 * Math.PI * 2; roda.box('#fff3e2', Math.cos(a) * 7.5, Math.sin(a) * 7.5, 0, 15, .16, .16, { rz: a }); roda.add(new THREE.SphereGeometry(1.25, 8, 6), ['#5ff0d0', '#ffd166', '#f58fb0'][k % 3], Math.cos(a) * 15, Math.sin(a) * 15, 0); }
    this.roda = new THREE.Mesh(roda.geo(), new THREE.MeshBasicMaterial({ vertexColors: true })); this.roda.position.set(PRAIA + 72, 18.5, -200); cena.add(refletir(this.roda));
    for (const s of [-1, 1]) for (const t of [-1, 1]) P.box('#e9ecec', PRAIA + 72 + s * 4.4, 9.5, -200 + t * 1.8, .7, 20, .7, { rz: s * .45 });

    // quadras
    for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
      const x = (i + .5) * CELL - H, z = (j + .5) * CELL - H, esp = LOCAIS.find(l => l.i === i && l.j === j);
      const parque = (i === 4 && j === 1) || (i === 2 && j === 5), casa = !esp && !parque && i > 0 && i < 6 && (j <= 1 || j >= 5) && !(i === 3 && j !== 0 && j !== 6);
      P.box('#cfc8bb', x, -.85, z, 62, 2, 62);                       // calçada
      P.box(parque || casa ? '#7fae5b' : '#b9b3a7', x, .155, z, 54, .03, 54);
      for (const s of [-1, 1]) for (const t of [-20, 0, 20]) { (i > 4 ? palmeiras : arvores).push([x + s * 28.6, .15, z + t + 6, R(0, 6), R(.8, 1.1)]); }
      for (const [a, b, ry] of [[-30.2, -10, 0], [30.2, 10, Math.PI], [10, -30.2, -Math.PI / 2], [-10, 30.2, Math.PI / 2]]) postes.push([x + a, .15, z + b, ry, 1]);
      // vagas na rua
      if (r() < .85) this.vagas.push({ x: x + R(-18, 18), z: z - 33, h: Math.PI / 2 * -1, m: esc(['brisa', 'sertao', 'brisa', 'furia', 'moto']), c: r() * CORES_CARRO.length | 0 });
      if (r() < .6) this.vagas.push({ x: x + 33, z: z + R(-18, 18), h: Math.PI, m: esc(['brisa', 'moto', 'sertao']), c: r() * CORES_CARRO.length | 0 });

      const predio = (px, pz, w, d, h, cor, neon) => {
        B.box(cor, px, h / 2 + .1, pz, w, h, d); this.colisor(i, j, px, pz, w, d, h);
        P.box('#ffffff', px, h + .3, pz, w + .5, .5, d + .5);
        P.box('#8b9398', px + w * .18, h + 1.3, pz, w * .3, 2, d * .3);
        P.box(neon ? '#0f4a52' : '#54606a', px, 1.7, pz, w + .3, 2.7, d + .3);
        P.box(neon ? '#fff3e2' : '#ddd6c8', px, 3.2, pz, w + 1.6, .25, d + 1.6);
        // vitrines acesas no térreo
        const vit = neon ? ['#ffd9a0', neon, '#ffe9c8', '#8fe8ff'] : ['#ffd9a0', '#ffe9c8', '#bfe9ff', '#ffc27a'];
        for (const [lar, prof, ry] of [[w, d, 0], [w, d, Math.PI], [d, w, Math.PI / 2], [d, w, -Math.PI / 2]]) for (let k = 0, m = Math.floor(lar / 4.2); k < m; k++) { if (rv() < .38) continue; const t = (k + .5 - m / 2) * 4.2, o = prof / 2 + .19; const vr = rv() * 4 | 0; for (const [a, b] of [[0, 1], [0, 0], [1, 1], [0, 0], [1, 0], [1, 1]]) uvV.push((vr + a) / 4, b); V.add(plano, vit[rv() * 4 | 0], px + Math.sin(ry) * o + Math.cos(ry) * t, 1.55, pz + Math.cos(ry) * o - Math.sin(ry) * t, { sx: 3.3, sy: 1.9, ry }); }
        if (h > 24) { P.box('#5a646b', px, h + 3.6, pz, .25, 7, .25); E.box('#ff3b30', px, h + 7.3, pz, .6, .6, .6); }
        if (neon) for (const y of [3.45, h * .5, h + .65]) for (const s of [-1, 1]) { L.box(neon, px, y, pz + s * (d / 2 + .28), w + .6, .22, .1); L.box(neon, px + s * (w / 2 + .28), y, pz, .1, .22, d + .6); }
      };
      if (esp) {
        predio(x, z - 5, 40, 22, esp.h, esp.parede, esp.cor);
        P.box('#a9d4dc', x, 1.7, z + 6.1, 9, 2.9, .5); P.box('#ffffff', x, 3.3, z + 8, 11, .3, 4.4);
        this.placa(esp.nome, esp.cor, x, Math.max(esp.h - 1.9, 5.4), z + 6.4, 17, 3);
        L.add(new THREE.RingGeometry(1.35, 1.7, 28), esp.cor, esp.x, .2, esp.z, { rx: -Math.PI / 2 });
        for (const s of [-1, 1]) palmeiras.push([x + s * 23, .15, z + 17, R(0, 6), 1]);
        if (esp.id === 'prefeitura') {
          for (let k = -14; k <= 14; k += 4) if (Math.abs(k) > 5) P.add(cil(.5, .6, 8), '#fff9ec', x + k, 4, z + 8);
          P.add(cil(4, 4.4, .8, 20), '#e6dcc6', x - 15, .5, z + 20).add(cil(3.5, 3.5, .2, 20), '#4cc3cf', x - 15, .85, z + 20).add(cil(.3, .8, 2.4), '#fff9ec', x - 15, 1.8, z + 20); this.colisor(i, j, x - 15, z + 20, 7, 7, 1.5);
        }
        const serv = { delegacia: 'viatura', hospital: 'ambulancia', lanchonete: 'moto', concessionaria: 'furia', oficina: 'sertao' }[esp.id];
        if (serv) for (const s of [-1, 1]) this.vagas.push({ x: x + s * 14, z: z + 17, h: 0, m: serv, c: r() * CORES_CARRO.length | 0 });
        if (esp.id === 'delegacia') this.cela = { x: x, z: z - 21.5 };
        if (esp.id === 'delegacia') { for (let k = -8; k <= 8; k += .8) { P.box('#5a646b', x + k, 1.6, z - 26.3, .1, 3, .1); } P.box('#5a646b', x, 3.1, z - 26.3, 16.5, .15, .15); }
      } else if (parque) {
        P.add(cil(12, 12, .1, 28), '#4cc3cf', x, .16, z).add(new THREE.TorusGeometry(12.2, .5, 5, 28), '#e6dcc6', x, .2, z, { rx: Math.PI / 2 });
        for (let k = 0; k < 16; k++) { const a = R(0, 6.28), q = R(16, 25); (k % 3 ? arvores : palmeiras).push([x + Math.cos(a) * q, .15, z + Math.sin(a) * q, a, R(1, 1.5)]); }
      } else if (casa) {
        for (const a of [-1, 1]) for (const b of [-1, 1]) {
          const px = x + a * 14, pz = z + b * 14, w = R(11, 14), d = R(9, 12), h = r() < .35 ? 6.6 : 3.7, cor = esc(PASTEL);
          B.box(cor, px, h / 2 + .1, pz, w, h, d); this.colisor(i, j, px, pz, w, d, h + 1);
          P.add(cil(.01, .72, 1, 4), esc(['#b5563c', '#8c4a37', '#c98a5a']), px, h + 1.2, pz, { sx: w * 1.1, sy: 2.3, sz: d * 1.1, ry: 0 });
          P.box('#6b3f2a', px, 1.2, pz + b * (d / 2 + .05), 1.2, 2.3, .15); P.box('#ffffff', px, 2.7, pz + b * (d / 2 + .9), 3.4, .2, 2);
          if (r() < .5) { P.box('#f7f3e8', px + a * 1, .2, z + b * 4, 7, .12, 4.4); P.box('#35c4d3', px + a * 1, .27, z + b * 4, 6, .02, 3.4); }
          arvores.push([px + a * 9, .15, pz - b * 7, R(0, 6), R(.8, 1.2)]);
        }
      } else if (i === 6) { // hotéis da orla
        const nome = ['Hotel Maré', 'Flamingo', 'Solar', 'Atlântica', 'Coral', 'Ipê Palace', 'Farol'][j], neon = ['#ff5a7a', '#5ff0d0', '#ffd166'][j % 3], cor = PASTEL[j % PASTEL.length];
        const h = R(16, 30); predio(x + 8, z - 11, 24, 24, h, cor, neon); predio(x + 8, z + 15, 22, 18, h * .6, PASTEL[(j + 3) % 8], '#5ff0d0');
        predio(x - 16, z, 14, 44, R(9, 14), PASTEL[(j + 5) % 8]);
        B.box(cor, x + 8, h + 2.5, z - 11, 10, 5, 10); P.box('#ffffff', x + 20.6, h * .55, z - 11, 1.2, h * .9, 2.4); L.box(neon, x + 21.3, h * .55, z - 11, .1, h * .9, .5);
        this.placa(nome, neon, x + 20.4, 4.9, z - 11, 13, 2.4, Math.PI / 2);
        palmeiras.push([x + 24, .15, z + 25, 1, 1.1], [x + 24, .15, z + 2, 2, 1.2]);
      } else if (i === 0) { // porto
        for (const b of [-1, 1]) { predio(x - 4, z + b * 14, 40, 20, R(8, 11), esc(['#a7b3b0', '#b98b6d', '#8c9ba3'])); }
        for (let k = 0; k < 5; k++) { const cz = z - 20 + k * 10, cc = esc(['#d7372f', '#1c7f8c', '#f0a92b', '#3f7d4e']); P.box(cc, x + 22, 1.5, cz, 2.6, 2.6, 7); if (k % 2) P.box(esc(['#d7372f', '#1c7f8c']), x + 22, 4.1, cz, 2.6, 2.6, 7); this.colisor(i, j, x + 22, cz, 2.6, 7, 4); }
      } else { // centro: torres
        const nn = [[-14, -14], [14, -14], [-14, 14], [14, 14]];
        if (r() < .4) { const h = R(48, 78); predio(x, z, 34, 34, 9, esc(TORRE), '#5ff0d0'); B.box(esc(TORRE), x, h / 2 + 9, z, 24, h, 24); P.box('#fff', x, h + 9.3, z, 25, .6, 25); P.box('#ff5a4e', x, h + 15, z, .4, 11, .4); L.box('#5ff0d0', x, h + 9, z + 12.4, 24.6, .4, .1); L.box('#5ff0d0', x, h + 9, z - 12.4, 24.6, .4, .1); this.blocos[j * N + i].at(-1)[4] = h; }
        else for (const [a, b] of nn) predio(x + a, z + b, R(19, 25), R(19, 25), R(14, 46), esc(TORRE), r() < .3 ? esc(['#ff5a7a', '#5ff0d0', '#ffd166']) : 0);
      }
    }

    const pb = { vertexColors: true, map: this.texJanelas(false), emissiveMap: this.texJanelas(true), emissive: '#ffffff', emissiveIntensity: 0 };
    // cordão de luz no calçadão e lâmpadas dos postes
    for (let z = -H; z < H; z += 2.6) E.box(['#ffd9a0', '#ff8fb0', '#5ff0d0'][Math.round((z + H) / 2.6) % 3], PRAIA + 5.1, .42, z, .16, .16, .16); for (let z = -H; z < H; z += 13) P.box('#46525a', PRAIA + 5.1, .2, z, .08, .5, .08);
    for (const a of postes) E.box('#ffe2a8', a[0] - Math.cos(a[3]) * 1.8, a[1] + 5.84, a[2] + Math.sin(a[3]) * 1.8, .62, .07, .62);
    this.matE = new THREE.MeshBasicMaterial({ vertexColors: true }); this.matV = new THREE.MeshBasicMaterial({ vertexColors: true, map: this.texVitrine() }); V.u = uvV; cena.add(refletir(new THREE.Mesh(V.geo(), this.matV))); cena.add(refletir(new THREE.Mesh(E.geo(), this.matE)));
    this.matB = GFX.pbr ? new THREE.MeshStandardMaterial({ ...pb, ...this.mapasFachada(), normalScale: new THREE.Vector2(1, 1), envMapIntensity: .75 }) : new THREE.MeshLambertMaterial(pb);
    const ma = new THREE.Mesh(A.geo(3), matSuperficie(Ruido.nAsfalto, .3, .92, true)), ms = new THREE.Mesh(S.geo(6), matSuperficie(Ruido.nAreia, .8, 1)); ma.receiveShadow = ms.receiveShadow = true; cena.add(ma, ms);
    const mp = new THREE.Mesh(P.geo(4), matSuperficie(Ruido.nPiso, .45, .95)), mb = new THREE.Mesh(B.geo(), this.matB);
    this.matL = new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.DoubleSide });
    mp.receiveShadow = mb.castShadow = mb.receiveShadow = true;
    cena.add(refletir(mp), refletir(mb), refletir(new THREE.Mesh(L.geo(), this.matL)));

    // vegetação e mobiliário instanciados
    const inst = (malha, arr, mat = matVC) => {
      const m = new THREE.InstancedMesh(malha.geo(), mat, arr.length), d = new THREE.Object3D();
      arr.forEach((a, k) => { d.position.set(a[0], a[1], a[2]); d.rotation.set(0, a[3], 0); d.scale.setScalar(a[4]); d.updateMatrix(); m.setMatrixAt(k, d.matrix); });
      m.castShadow = alta; m.frustumCulled = false; cena.add(refletir(m)); return m;
    };
    const pal = new Malha();
    for (let k = 0; k < 5; k++) pal.add(cil(.15 - k * .008, .19 - k * .008, 1.55, 6), k % 2 ? '#94714b' : '#a5825a', Math.sin(k * .5) * .25, k * 1.45 + .7, 0, { rz: -.09 });
    for (let k = 0; k < 9; k++) {
      const a = k / 9 * 6.283, f = new THREE.PlaneGeometry(.85, 3.4, 2, 4).toNonIndexed(), q = f.attributes.position;
      for (let v = 0; v < q.count; v++) { const t = (q.getY(v) + 1.7) / 3.4, lx = q.getX(v) * Math.sin((t * .85 + .12) * Math.PI); q.setXYZ(v, lx, .5 * Math.sin(t * 2.2) - t * t * 1.9 - Math.abs(lx) * .5, t * 3.3); }
      f.computeVertexNormals(); pal.add(f, k % 2 ? '#3f8f4a' : '#58a653', .22, 7.3, 0, { ry: a });
    }
    const matFolha = new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide });
    inst(pal, palmeiras, matFolha);
    const arv = new Malha().add(cil(.14, .22, 2.4, 6), '#7a5538', 0, 1.2, 0);
    for (const [x, y, z, s, c] of [[0, 3.6, 0, 1.5, '#4f9a4c'], [.8, 3, .4, 1.05, '#62ad55'], [-.8, 3.1, -.3, 1.1, '#458a47']]) arv.add(new THREE.IcosahedronGeometry(s, 1), c, x, y, z, { sy: .85 });
    inst(arv, arvores);
    inst(new Malha().add(cil(.07, .11, 6, 6), '#46525a', 0, 3, 0).box('#46525a', -1, 6, 0, 2.2, .12, .14).box('#fff1cf', -1.8, 5.92, 0, .7, .1, .26), postes);
    const gs = new Malha().add(cil(.04, .04, 2.4, 5), '#ffffff', 0, 1.2, 0); for (let k = 0; k < 8; k++) gs.add(new THREE.CylinderGeometry(.02, 1.5, .6, 2, 1, true, k * Math.PI / 4, Math.PI / 4), k % 2 ? '#ffffff' : '#ff5a4e', 0, 2.4, 0);
    gs.box('#1c9fae', 1.3, .06, .6, .9, .06, 1.9); inst(gs, guarda, matFolha);

    // poças de luz dos postes à noite
    const c = document.createElement('canvas'); c.width = c.height = 64; const g = c.getContext('2d'), gr = g.createRadialGradient(32, 32, 0, 32, 32, 32);
    gr.addColorStop(0, 'rgba(255,214,150,.75)'); gr.addColorStop(1, 'rgba(255,190,110,0)'); g.fillStyle = gr; g.fillRect(0, 0, 64, 64);
    this.texBrilho = new THREE.CanvasTexture(c);
    this.matPoca = new THREE.MeshBasicMaterial({ map: this.texBrilho, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, opacity: 0 });
    this.matFarol = new THREE.MeshBasicMaterial({ map: this.texBrilho, color: '#fff3d6', transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, opacity: .75 });
    const poca = new THREE.InstancedMesh(new THREE.PlaneGeometry(13, 13).rotateX(-Math.PI / 2), this.matPoca, postes.length), d = new THREE.Object3D();
    postes.forEach((a, k) => { d.position.set(a[0] - Math.cos(a[3]) * 2.5, .22, a[2] + Math.sin(a[3]) * 2.5); d.updateMatrix(); poca.setMatrixAt(k, d.matrix); });
    poca.frustumCulled = false; cena.add(poca); this.poca = poca;
    // luz volumétrica: cones de ar iluminado sob os postes e à frente dos faróis
    this.matCone = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending, uniforms: { a: { value: 0 } },
      vertexShader: 'varying float k;varying vec3 n,v;void main(){k=uv.y;vec4 p=vec4(position,1.);vec3 q=normal;\n#ifdef USE_INSTANCING\np=instanceMatrix*p;q=mat3(instanceMatrix)*q;\n#endif\np=modelViewMatrix*p;v=-p.xyz;n=normalMatrix*q;gl_Position=projectionMatrix*p;}',
      fragmentShader: 'uniform float a;varying float k;varying vec3 n,v;void main(){float f=abs(dot(normalize(n),normalize(v)));float d=length(v);gl_FragColor=vec4(vec3(1.,.8,.5)*a*pow(k,1.3)*f*smoothstep(1.,6.,d)*(1.-smoothstep(70.,150.,d)),1.);}' });
    this.geoCone = new THREE.CylinderGeometry(.22, 3.4, 5.8, 18, 1, true);
    this.cones = new THREE.InstancedMesh(this.geoCone, this.matCone, postes.length); postes.forEach((a, k) => { d.position.set(a[0] - Math.cos(a[3]) * 1.8, 3.1, a[2] + Math.sin(a[3]) * 1.8); d.updateMatrix(); this.cones.setMatrixAt(k, d.matrix); });
    this.cones.frustumCulled = false; this.cones.visible = false; cena.add(this.cones);

    this.criarCeu(cena, alta);
  },

  criarCeu(cena, alta) {
    this.cu = { topo: { value: new THREE.Color() }, hor: { value: new THREE.Color() }, sol: { value: new THREE.Vector3(0, 1, 0) }, noite: { value: 0 }, luz: { value: new THREE.Color() }, chu: { value: 0 }, t: { value: 0 }, hdr: { value: GFX.pos ? 5 : 1.6 }, tRuido: GEo.tRuido };
    this.ceu = new THREE.Mesh(new THREE.SphereGeometry(600, 24, 16), new THREE.ShaderMaterial({
      side: THREE.BackSide, depthWrite: false, uniforms: this.cu,
      vertexShader: 'varying vec3 d;void main(){d=normalize(position);gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
      fragmentShader: `uniform vec3 topo,hor,sol,luz;uniform float noite,chu,t,hdr;uniform sampler2D tRuido;varying vec3 d;
        float h(vec3 p){return fract(sin(dot(p,vec3(12.98,78.23,37.7)))*43758.5);}
        void main(){vec3 v=normalize(d);float e=clamp(v.y,0.,1.);vec3 c=mix(hor,topo,pow(e,.55));
        float s=max(dot(v,sol),0.);c+=vec3(1.,.72,.42)*(smoothstep(.9985,.9993,s)*hdr+pow(s,24.)*.35)*(1.-noite)*(1.-chu);
        vec3 k=floor(v*170.);c+=step(.9978,h(k))*noite*e*vec3(.9,.95,1.);
        float l=dot(v,normalize(vec3(.6,.45,-.5)));c+=noite*vec3(.95,.95,.85)*smoothstep(.9988,.9992,l);
        // nuvens de ruído procedural
        vec2 q=v.xz/(max(v.y,0.)+.16)*.075;float n1=texture2D(tRuido,q+vec2(t,t*.4)).r,n2=texture2D(tRuido,q*2.7-vec2(t*1.7,0.)).g,n=n1*.68+n2*.32;
        float nu=smoothstep(.5-chu*.4,.74-chu*.2,n)*smoothstep(.015,.2,v.y);
        vec3 cn=mix(hor*.78+luz*.1,luz*.72+hor*.36,smoothstep(.45,.95,n+pow(s,6.)*.3));cn=mix(cn,hor*1.25+.012,noite);cn=mix(cn,hor*.8,chu);
        c=mix(c,cn,nu*(.86-noite*.3));if(v.y<0.)c=mix(c,hor*.42,smoothstep(0.,-.25,v.y));
        gl_FragColor=vec4(c,1.);
        #include <colorspace_fragment>
        }` }));
    this.ceu.frustumCulled = false; cena.add(refletir(this.ceu));
    if (GFX.pbr) { this.envCena = new THREE.Scene(); this.envCena.add(new THREE.Mesh(this.ceu.geometry, this.ceu.material)); }
    cena.fog = new THREE.Fog('#fff', 90, 430);
    this.mu = { t: { value: 0 }, fundo: { value: new THREE.Color() }, hor: this.cu.hor, ...GEo };
    const mar = new THREE.Mesh(new THREE.PlaneGeometry(2600, 2600).rotateX(-Math.PI / 2), new THREE.ShaderMaterial({
      uniforms: this.mu, vertexShader: 'varying vec3 w;varying vec4 vR;uniform mat4 matR;void main(){w=(modelMatrix*vec4(position,1.)).xyz;vR=matR*vec4(w,1.);gl_Position=projectionMatrix*viewMatrix*vec4(w,1.);}',
      fragmentShader: `uniform float t,temR;uniform vec3 fundo,hor;uniform sampler2D tRefl,tRuido;varying vec3 w;varying vec4 vR;void main(){
        float q=length(w-cameraPosition);vec2 p=w.xz;
        float o=sin(p.x*.32+t*1.1+sin(p.y*.13+t*.5)*2.)*sin(p.y*.27-t*.8+sin(p.x*.19)*1.7);
        float b=smoothstep(.72,1.,o)*(1.-smoothstep(40.,190.,q));
        vec3 c=fundo*(1.+o*.13)+b*.32*(hor+.1);
        float praia=w.x-${(PRAIA + 26).toFixed(1)}+sin(p.y*.09+t*.6)*1.6+sin(t*.7)*1.8;
        float raso=1.-smoothstep(0.,34.,praia);c=mix(c,fundo*1.9+vec3(.01,.09,.08)*(hor.g+.15),raso*step(0.,w.x)*.8);
        c+=step(0.,w.x)*(smoothstep(0.,.8,praia)*(1.-smoothstep(.8,3.2,praia)))*.55*(hor+.15);
        if(temR>.5){vec2 m=(texture2D(tRuido,p/19.+t*.018).gb+texture2D(tRuido,p/7.-t*.03).bg-1.)*.5;
          vec3 v=normalize(cameraPosition-w);float f=.06+.8*pow(1.-clamp(v.y,0.,1.),3.);c=mix(c,texture2D(tRefl,vR.xy/vR.w+m*vec2(.05,.14)).rgb,f*(1.-smoothstep(300.,700.,q)));}
        gl_FragColor=vec4(mix(c,hor,smoothstep(120.,560.,q)*(1.-temR*.45)),1.);
        #include <colorspace_fragment>
        }` }));
    mar.position.y = -.28; cena.add(mar);
    this.sol = new THREE.DirectionalLight('#fff', 2); this.hemi = new THREE.HemisphereLight('#fff', '#8a7d6a', 1.5); cena.add(refletir(this.sol), this.sol.target, refletir(this.hemi));
    if (alta) { const s = this.sol.shadow; this.sol.castShadow = true; s.mapSize.set(1536, 1536); Object.assign(s.camera, { left: -65, right: 65, top: 65, bottom: -65, near: 1, far: 260 }); s.bias = -.0008; s.normalBias = .06; }
  },

  // hora sincronizada pelo relógio: todos os jogadores veem o mesmo céu (1 dia = 24 min)
  hora() { return this.fixa ?? (Date.now() / 60000) % 24; },
  FASES: [ // hora, topo, horizonte, luz, força do sol, ambiente, mar, noite
    [0, '#071a2c', '#15394a', '#8fb6d8', .5, 1.15, '#06222e', 1], [5, '#0c2740', '#2c5160', '#9fc0dc', .5, 1.15, '#07303c', 1],
    [6.4, '#3b7fa0', '#ffb58a', '#ffc79a', 1.6, 1.4, '#17616f', .1], [9, '#2f97cf', '#bfe6ee', '#fff3dc', 2.7, 1.7, '#0f7f95', 0],
    [16, '#2f8fc6', '#cdeaea', '#fff0d2', 2.6, 1.7, '#0f7f95', 0], [18, '#2f6d8f', '#ff9a66', '#ffb070', 2.2, 1.5, '#1a5f70', 0],
    [19.2, '#173a55', '#e8604f', '#ff9a78', 1, 1.3, '#123f50', .5], [20.6, '#071a2c', '#15394a', '#8fb6d8', .5, 1.15, '#06222e', 1], [24, '#071a2c', '#15394a', '#8fb6d8', .5, 1.15, '#06222e', 1]],
  // clima sincronizado: em 2 de cada 3 dias do jogo cai uma chuva
  clima() { if (this.chuvaFixa != null) return [this.chuvaFixa, this.chuvaFixa]; const h = this.hora(), d = Math.floor(Date.now() / 1440000) % 3, i = [99, 12.5, 20.5][d]; const c = clamp((h - i) * 2, 0, 1) * clamp((i + 3 - h) * 2, 0, 1); return [c, h > i ? clamp((h - i) * 2, 0, 1) * clamp((i + 5.5 - h) / 2.5, 0, 1) : 0]; },
  ambiente(ren) { // céu HDR do momento vira a iluminação e o reflexo dos materiais
    if (!this.envCena) return; const t = performance.now(); if (this.envT && t - this.envT < 15000 && this.envH === (this.fixa ?? 0) + this.chuva) return; if (this.envT && t - this.envT < 1500) return; this.envT = t; this.envH = (this.fixa ?? 0) + this.chuva;
    this.pm ||= new THREE.PMREMGenerator(ren); const n = this.pm.fromScene(this.envCena, 0, 1, 1300); this.cena.environment = n.texture; this.envRT?.dispose(); this.envRT = n;
  },
  atualizar(foco, cam) {
    const h = this.hora(), F = this.FASES; let k = 0; while (F[k + 1][0] <= h && k < F.length - 2) k++;
    const a = F[k], b = F[k + 1], t = (h - a[0]) / (b[0] - a[0]), mix = (alvo, n) => alvo.set(a[n]).lerp(Mundo._c.set(b[n]), t);
    const n = lerp(a[7], b[7], t); this.noite = n;
    mix(this.cu.topo.value, 1); mix(this.cu.hor.value, 2); mix(this.sol.color, 3); mix(this.mu.fundo.value, 6); this.cena.fog.color.copy(this.cu.hor.value);
    this.sol.intensity = lerp(a[4], b[4], t); this.hemi.intensity = lerp(a[5], b[5], t); this.cu.noite.value = n;
    const [ch, mo] = this.clima(); this.chuva = ch; GEo.molh.value = .1 + mo * .9; this.cu.chu.value = ch; this.cu.t.value = Date.now() / 1000 % 86400 / 900; this.cu.luz.value.copy(this.sol.color);
    const cinza = this._c.set(n > .5 ? '#1d2c35' : '#8c9ca3'); for (const q of [this.cu.topo.value, this.cu.hor.value]) q.lerp(cinza, ch * .75); this.cena.fog.color.copy(this.cu.hor.value); this.cena.fog.far = 430 - ch * 170; this.sol.intensity *= 1 - ch * .65; if (GFX.pbr) this.hemi.intensity *= .82;
    const ang = (h - 6) / 13 * Math.PI, el = n > .9 ? .8 : Math.max(Math.sin(ang), .06);
    const v = this.cu.sol.value.set(Math.cos(ang), Math.max(Math.sin(ang), -.1), .35).normalize();
    this.sol.position.set(foco.x + v.x * 90, 90 * el + 14, foco.z + v.z * 90); this.sol.target.position.set(foco.x, 0, foco.z);
    this.matB.emissiveIntensity = n * (GFX.pos ? 1.6 : 1); this.matL.color.setScalar(.75 + n * (GFX.pos ? 2.3 : .5)); this.matV.color.setRGB(.2 + n * (GFX.pos ? 1.15 : .75), .27 + n * (GFX.pos ? 1.08 : .68), .32 + n * (GFX.pos ? 1.03 : .63)); this.matE.color.setScalar(.3 + n * (GFX.pos ? 1.5 : .65)); this.roda.material.color.setScalar(.95 + n * (GFX.pos ? 1.1 : .05)); matLuzes.color.setScalar(GFX.pos ? 1.3 + n * 1.5 : 1); GEo.chv.value = ch; GEo.tg.value = performance.now() / 1000 % 3600; this.bruma = (.0022 + n * .0055 + clamp(1 - Math.abs(h - 6.3) / 1.8, 0, 1) * .017 + ch * .012); for (const p of this.placas) p.color.setScalar(GFX.pos ? 1 + n * 1.2 : 1); this.matCone.uniforms.a.value = n * .42; this.cones.visible = n > .05 && this.volume; this.matPoca.opacity = n * .8; this.poca.visible = n > .05;
    this.mu.t.value = performance.now() / 1000; this.roda.rotation.z = Date.now() / 14000 % (Math.PI * 2);
    this.ceu.position.copy(cam.position);
  },
  _c: new THREE.Color(),

  // mapa 2D usado no minimapa e no celular
  mapa2d() {
    if (this._m) return this._m;
    const E = 1.25, c = document.createElement('canvas'), X = x => (x + 340) * E; c.width = c.height = 740 * E; const g = c.getContext('2d');
    g.fillStyle = '#0d4d5c'; g.fillRect(0, 0, c.width, c.height);
    g.fillStyle = '#e9d3a4'; g.fillRect(X(PRAIA), X(LIM.z0), 34 * E, (LIM.z1 - LIM.z0) * E);
    g.fillStyle = '#66757a'; g.fillRect(X(LIM.x0), X(LIM.z0), (PRAIA - LIM.x0) * E, (LIM.z1 - LIM.z0) * E);
    for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) {
      const x = i * CELL - H + 9, z = j * CELL - H + 9; g.fillStyle = '#17343b'; g.fillRect(X(x), X(z), 62 * E, 62 * E);
      g.fillStyle = '#2b535c'; for (const b of this.blocos[j * N + i]) g.fillRect(X(b[0]), X(b[1]), (b[2] - b[0]) * E, (b[3] - b[1]) * E);
    }
    c.E = E; return this._m = c;
  },
};
