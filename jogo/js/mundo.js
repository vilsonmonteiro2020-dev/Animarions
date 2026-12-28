// A cidade de Vila Maré: terreno, ruas, prédios, morro, praia, céu, chuva e luz.
const cena = new THREE.Scene();
const camera = new THREE.PerspectiveCamera(62, 1, 0.1, 1100);
const PASSO = 60, NB = 6, BORDA = 187, MEIA = 23;
const noX = i => -180 + i * PASSO;       // centro da rua i
const bloco = i => -150 + i * PASSO;     // centro da quadra i
const PIER = 60;

// r casas · m prédios médios · c centro · p praça · h hotéis da orla
const PLANTA = ['rrmrrm', 'rmmmpr', 'mcccmr', 'mcpccm', 'mmcmmr', 'hhhphh'];
const RUAS_V = ['Rua do Farol', 'Rua das Redes', 'Av. Coral', 'Av. Central', 'Rua do Cais', 'Rua Jangada', 'Rua da Serra'];
const RUAS_H = ['Rua do Morro', 'Rua Aroeira', 'Rua do Comércio', 'Av. da Praça', 'Rua Pitanga', 'Rua Caju', 'Av. Beira-Mar'];
function nomeRua(x, z) {
  if (z > 200) return 'Praia da Maré'; if (z < -192) return 'Morro do Mirante';
  const i = limita(Math.round((x + 180) / 60), 0, 6), j = limita(Math.round((z + 180) / 60), 0, 6);
  return Math.abs(x - noX(i)) < Math.abs(z - noX(j)) ? RUAS_V[i] : RUAS_H[j];
}

const LUGARES = [
  { id: 'rodoviaria', nome: 'Rodoviária', cor: '#2f6f8f', b: [0, 4], lado: 's', of: -10 },
  { id: 'padaria', nome: 'Padaria da Cida', cor: '#d9792b', b: [1, 4], lado: 's', of: -10 },
  { id: 'lanche', nome: 'Burgão do Zé', cor: '#c5342b', b: [4, 4], lado: 's', of: 10 },
  { id: 'mercado', nome: 'Mercadinho 24h', cor: '#2c8a4b', b: [3, 1], lado: 's', of: -10 },
  { id: 'empregos', nome: 'Central de Empregos', cor: '#2656a6', b: [1, 3], lado: 'e', of: -10 },
  { id: 'loja', nome: 'Loja Estilo', cor: '#b0337a', b: [3, 3], lado: 'w', of: 10 },
  { id: 'banco', nome: 'Banco da Vila', cor: '#1f7a72', b: [2, 2], lado: 's', of: 10 },
  { id: 'delegacia', nome: 'Delegacia', cor: '#20303f', b: [1, 2], lado: 's', of: -10 },
  { id: 'autos', nome: 'Auto Maré', cor: '#e04f2f', b: [0, 2], lado: 's', of: 10 },
  { id: 'oficina', nome: 'Oficina do Bigode', cor: '#6b4a2b', b: [5, 1], lado: 'w', of: 10 },
  { id: 'hospital', nome: 'Hospital', cor: '#b8323c', b: [3, 0], lado: 's', of: 10 },
  { id: 'kitnet', nome: 'Kitnet do Morro', cor: '#7a5aa8', b: [0, 0], lado: 's', of: 10, casa: 2500 },
  { id: 'apto', nome: 'Apê Jangada', cor: '#4a7a3a', b: [5, 3], lado: 's', of: -10, casa: 12000 },
  { id: 'cobertura', nome: 'Cobertura Beira-Mar', cor: '#a8862a', b: [4, 5], lado: 's', of: -10, casa: 45000 },
  { id: 'racha', nome: 'Racha da Orla', cor: '#e8336d', b: [5, 5], lado: 's', of: 10 },
  { id: 'pesca', nome: 'Colônia de Pesca', cor: '#17708a', solto: [52, 197] },
];
const LADO = { s: [0, 1], n: [0, -1], e: [1, 0], w: [-1, 0] };
for (const l of LUGARES) {
  if (l.solto) { l.x = l.solto[0]; l.z = l.solto[1]; l.dx = 0; l.dz = -1; continue; }
  const [dx, dz] = LADO[l.lado], cx = bloco(l.b[0]), cz = bloco(l.b[1]);
  l.dx = dx; l.dz = dz; l.x = cx + (dx ? dx * 20.4 : l.of); l.z = cz + (dz ? dz * 20.4 : l.of);
  l.lx = cx + (dx ? dx * 10 : l.of); l.lz = cz + (dz ? dz * 10 : l.of);
}
const lugar = id => LUGARES.find(l => l.id === id);

// ---- Relevo e colisão ----
function altura(x, z) {
  if (Math.abs(x - PIER) < 2.6 && z > 197 && z < 256) return 0.35;
  if (z < -190) return Math.min((-190 - z) * 0.27, 26) + 0.02;
  if (z > 205) return Math.max(-(z - 205) * 0.045, -2.5);
  if (z > BORDA) return 0.15;
  if (Math.abs(x) > BORDA) return 0;
  const fx = ((x + 180) % 60 + 60) % 60, fz = ((z + 180) % 60 + 60) % 60;
  return fx > 7 && fx < 53 && fz > 7 && fz < 53 ? 0.15 : 0;
}
const CEL = 20, malha = new Map();
function solido(x0, x1, z0, z1, h) {
  const s = { x0, x1, z0, z1, h };
  for (let i = Math.floor(x0 / CEL); i <= Math.floor(x1 / CEL); i++)
    for (let j = Math.floor(z0 / CEL); j <= Math.floor(z1 / CEL); j++) {
      const k = i * 1000 + j; if (!malha.has(k)) malha.set(k, []); malha.get(k).push(s);
    }
}
// Empurra um círculo para fora das paredes; devolve a normal da batida, se houve.
function colide(o, r) {
  let bat = null;
  for (let i = Math.floor((o.x - r) / CEL); i <= Math.floor((o.x + r) / CEL); i++)
    for (let j = Math.floor((o.z - r) / CEL); j <= Math.floor((o.z + r) / CEL); j++)
      for (const s of malha.get(i * 1000 + j) || []) {
        const px = limita(o.x, s.x0, s.x1), pz = limita(o.z, s.z0, s.z1);
        let dx = o.x - px, dz = o.z - pz, d = Math.hypot(dx, dz);
        if (d >= r) continue;
        if (d < 1e-5) { // centro dentro da parede: sai pelo lado mais perto
          const e = [[o.x - s.x0, -1, 0], [s.x1 - o.x, 1, 0], [o.z - s.z0, 0, -1], [s.z1 - o.z, 0, 1]].sort((a, b) => a[0] - b[0])[0];
          o.x += e[1] * (e[0] + r); o.z += e[2] * (e[0] + r); bat = { x: e[1], z: e[2] }; continue;
        }
        dx /= d; dz /= d; o.x += dx * (r - d); o.z += dz * (r - d); bat = { x: dx, z: dz };
      }
  const pier = Math.abs(o.x - PIER) < 2.6 && o.z > 197;
  const lx = 200, zs = pier ? 254 : 231;
  if (pier && o.z > 231) o.x = limita(o.x, PIER - 2.2, PIER + 2.2);
  if (o.x > lx || o.x < -lx || o.z > zs || o.z < -284) {
    bat = { x: o.x > lx ? -1 : o.x < -lx ? 1 : 0, z: o.z > zs ? -1 : o.z < -284 ? 1 : 0 };
    o.x = limita(o.x, -lx, lx); o.z = limita(o.z, -284, zs);
  }
  return bat;
}
function dentroDeParede(x, y, z) {
  for (const s of malha.get(Math.floor(x / CEL) * 1000 + Math.floor(z / CEL)) || [])
    if (x > s.x0 - .25 && x < s.x1 + .25 && z > s.z0 - .25 && z < s.z1 + .25 && y < s.h) return true;
  return false;
}

// ---- Materiais ----
const matLiso = new THREE.MeshLambertMaterial({ vertexColors: true });
const janelas = (() => {
  const N = 512, c = N / 8, luz = [];
  for (let i = 0; i < 64; i++) luz.push(rs() < .42 ? sorteiaS(['#ffd890', '#ffc46b', '#fff0cc', '#a9d4ff']) : 0);
  const faz = tipo => {
    const pinta = brilho => tela(N, N, g => {
      g.fillStyle = brilho ? '#000' : '#fff'; g.fillRect(0, 0, N, N);
      for (let i = 0; i < 64; i++) {
        const x = (i % 8) * c, y = (i >> 3) * c, [jx, jy, jw, jh] = tipo === 'vidro' ? [3, 5, c - 6, c - 14] : tipo === 'casa' ? [17, 14, 30, 34] : [9, 10, c - 18, c - 28];
        if (brilho) { if (luz[i]) { g.fillStyle = luz[i]; g.fillRect(x + jx, y + jy, jw, jh); } continue; }
        if (tipo === 'casa') { g.fillStyle = '#e9e2d4'; g.fillRect(x + jx - 5, y + jy - 5, jw + 10, jh + 10); }
        const q = g.createLinearGradient(x, y, x + c, y + c);
        q.addColorStop(0, '#6e97a8'); q.addColorStop(.5, '#35586b'); q.addColorStop(1, '#223d4e');
        g.fillStyle = q; g.fillRect(x + jx, y + jy, jw, jh);
        g.fillStyle = 'rgba(255,255,255,.55)'; g.fillRect(x + jx + jw / 2 - 1, y + jy, 3, jh);
        if (tipo === 'sacada') { g.fillStyle = '#cfcfcf'; g.fillRect(x + 4, y + c - 17, c - 8, 13); g.fillStyle = '#9a9a9a'; g.fillRect(x + 4, y + c - 4, c - 8, 4); }
      }
    });
    const mapa = pinta(false), brilho = pinta(true);
    for (const t of [mapa, brilho]) t.wrapS = t.wrapT = THREE.RepeatWrapping;
    return new THREE.MeshLambertMaterial({ vertexColors: true, map: mapa, emissiveMap: brilho, emissive: 0xffffff, emissiveIntensity: 0 });
  };
  return { vidro: faz('vidro'), sacada: faz('sacada'), casa: faz('casa') };
})();
const texto = (t, fundo, cor = '#fff') => tela(512, 96, (g, w, h) => {
  g.fillStyle = fundo; g.fillRect(0, 0, w, h); g.fillStyle = 'rgba(255,255,255,.85)'; g.fillRect(8, 8, w - 16, 3); g.fillRect(8, h - 11, w - 16, 3);
  g.fillStyle = cor; g.textAlign = 'center'; g.textBaseline = 'middle';
  let s = 54; do g.font = `${s -= 2}px "Bowlby One", Impact, sans-serif`; while (g.measureText(t).width > w - 40); g.fillText(t, w / 2, h / 2 + 3);
});

const arvores = [], palmeiras = [], postes = [], bancos = [];
const fach = { vidro: new Molde(), sacada: new Molde(), casa: new Molde() }, liso = new Molde();
const COR_CASA = ['#f2b84b', '#e8745a', '#7fc4b8', '#f4e3c3', '#9ab8e0', '#e59ab0', '#b7d17a', '#fafafa'];
const COR_ALTO = ['#f3eee4', '#e3d2b8', '#cfdde2', '#f0c9a8', '#dfe5dc', '#e8b7a0'];

function predio(x, z, w, d, h, tipo, cor) {
  h = Math.round(h / 3.2) * 3.2; fach[tipo].fachada(x, z, w, d, .15, h, cor);
  liso.caixa(x, h + .05, z, w, .1, d, tipo === 'casa' ? '#a8563a' : '#8c8a85');
  for (const [a, b, c, e] of [[0, d / 2, w + .5, .5], [0, -d / 2, w + .5, .5], [w / 2, 0, .5, d + .5], [-w / 2, 0, .5, d + .5]]) liso.caixa(x + a, h + .3, z + b, c, .8, e, cor);
  if (tipo === 'casa') liso.add(new THREE.ConeGeometry(.72, 1, 4, 1), '#b5583a', { x, y: h + 1.4, z, ry: Math.PI / 4, sx: w * 1.04, sy: 2.6, sz: d * 1.04 });
  else {
    liso.caixa(x + rs(-3, 3), h + 1.4, z + rs(-3, 3), 4, 2.8, 4, '#b9b4aa');
    for (let i = 0; i < 3; i++) liso.caixa(x + rs(-w / 2 + 1, w / 2 - 1), h + .7, z + rs(-d / 2 + 1, d / 2 - 1), 1.3, 1, 1.3, '#d5d8d8');
    if (h > 34) liso.caixa(x, h + 6, z, .25, 9, .25, '#c63d30');
  }
  solido(x - w / 2, x + w / 2, z - d / 2, z + d / 2, h);
}
function terreo(x, z, w, d) { // lojinhas com toldo no térreo
  const k = sorteiaS(['#d8432f', '#2b7f86', '#e0a02a', '#3b6b3a', '#7b3f78']);
  for (const s of [1, -1]) {
    liso.caixa(x, 1.75, z + s * (d / 2 + .06), w * .86, 3.1, .12, '#2c3539');
    liso.caixa(x, 3.35, z + s * (d / 2 + .7), w * .9, .14, 1.4, k, { rx: s * .22 });
    liso.caixa(x + s * (w / 2 + .06), 1.75, z, .12, 3.1, d * .86, '#38464a');
    liso.caixa(x + s * (w / 2 + .7), 3.35, z, 1.4, .14, d * .9, k, { rz: -s * .22 });
  }
}

function montaCidade() {
  const chao = new Molde();
  chao.caixa(0, -.5, 0, BORDA * 2, 1, BORDA * 2, '#62666c');
  for (const s of [1, -1]) chao.caixa(s * (BORDA + 160), -.52, -10, 320, 1, 394, '#6f9a4c');
  for (let i = 0; i <= 6; i++) for (let j = 0; j < 6; j++) {
    const c = bloco(j), r = noX(i);
    for (let k = -4; k <= 4; k++) { chao.caixa(r, .015, c + k * 5, .16, .02, 2.4, '#f2c53d'); chao.caixa(c + k * 5, .015, r, 2.4, .02, .16, '#f2c53d'); }
    for (const s of [1, -1]) for (let f = -3; f <= 3; f++) { chao.caixa(r + f * 1.8, .015, c + s * 24.6, .9, .02, 2.6, '#e9e9e4'); chao.caixa(c + s * 24.6, .015, r + f * 1.8, 2.6, .02, .9, '#e9e9e4'); }
  }
  for (let j = 0; j < NB; j++) for (let i = 0; i < NB; i++) {
    const x = bloco(i), z = bloco(j), t = PLANTA[j][i];
    chao.caixa(x, -.35, z, MEIA * 2, 1, MEIA * 2, t === 'p' ? '#6fa04a' : '#b9b4a9');
    chao.caixa(x, -.34, z, 37, 1, 37, t === 'p' ? '#7cb052' : t === 'r' ? '#7f9c58' : '#a5a097');
    for (const sx of [-1, 1]) for (const sz of [-1, 1]) postes.push([x + sx * 22.2, z + sz * 11, -sx]);
    if (t === 'p') { praca(x, z, chao); continue; }
    for (const sx of [-1, 1]) for (const sz of [-1, 1]) {
      const lx = x + sx * 10, lz = z + sz * 10, L = LUGARES.find(l => l.lx === lx && l.lz === lz);
      if (L) {
        const alto = L.id === 'cobertura' ? 35 : L.id === 'apto' ? 22 : L.id === 'hospital' ? 16 : 9.6;
        predio(lx, lz, 16, 16, alto, 'sacada', L.id === 'hospital' ? '#ffffff' : sorteiaS(COR_ALTO));
        loja(L); continue;
      }
      if (t === 'r') { const w = rs(11, 14), d = rs(11, 14); predio(lx, lz, w, d, rs() < .5 ? 3.2 : 6.4, 'casa', sorteiaS(COR_CASA)); if (rs() < .8) arvores.push([lx + sx * 8, lz - sz * 2]); }
      else {
        const w = rs(14, 17), d = rs(14, 17), h = t === 'c' ? rs(26, 62) : t === 'h' ? rs(19, 36) : rs(9.6, 22);
        predio(lx, lz, w, d, h, t === 'c' && rs() < .65 ? 'vidro' : 'sacada', sorteiaS(COR_ALTO)); terreo(lx, lz, w, d);
      }
    }
    for (const s of [-1, 1]) if (t !== 'c') arvores.push([x + s * 21.6, z]); else palmeiras.push([x + s * 21.6, z]);
  }
  // Calçadão, areia e píer
  const onda = tela(256, 256, g => {
    g.fillStyle = '#f1ede2'; g.fillRect(0, 0, 256, 256); g.fillStyle = '#26292c';
    for (let y = -64; y < 320; y += 64) { g.beginPath(); g.moveTo(0, y); for (let x = 0; x <= 256; x += 4) g.lineTo(x, y + Math.sin(x / 256 * TAU) * 22); for (let x = 256; x >= 0; x -= 4) g.lineTo(x, y + 30 + Math.sin(x / 256 * TAU) * 22); g.fill(); }
  });
  onda.wrapS = onda.wrapT = THREE.RepeatWrapping; onda.repeat.set(66, 3);
  const cal = new THREE.Mesh(new THREE.BoxGeometry(400, .3, 18), new THREE.MeshLambertMaterial({ map: onda })); cal.position.set(0, 0, 196); cal.receiveShadow = true; cena.add(cal);
  const areia = new THREE.PlaneGeometry(1000, 60, 1, 6); areia.rotateX(-Math.PI / 2); areia.translate(0, 0, 235);
  for (let i = 0, p = areia.attributes.position; i < p.count; i++) p.setY(i, altura(-300, Math.max(p.getZ(i), 205.01)));
  areia.computeVertexNormals();
  const ma = new THREE.Mesh(areia, new THREE.MeshLambertMaterial({ color: '#ecd29a' })); ma.receiveShadow = true; cena.add(ma);
  for (const s of [-1, 1]) chao.caixa(s * 350, -.36, 196, 300, 1, 18, '#ecd29a');
  liso.caixa(PIER, .2, 226, 5.2, .3, 60, '#9a6b42');
  for (let z = 200; z <= 255; z += 5) for (const s of [-1, 1]) { liso.caixa(PIER + s * 2.4, -.6, z, .35, 4, .35, '#6e4a2c'); if (z < 252) liso.caixa(PIER + s * 2.5, 1.25, z + 2.5, .1, .12, 5, '#c79a6a'); }
  // Barracas de praia, guarda-sóis e traves
  for (let i = 0; i < 26; i++) {
    const x = rs(-185, 185), z = rs(208, 217), y = altura(x, z); if (Math.abs(x - PIER) < 7 || Math.abs(x) < 16) continue;
    liso.add(CIL, '#f5f5f0', { x, y: y + 1.1, z, sx: .04, sy: 2.3, sz: .04 }).add(new THREE.ConeGeometry(1.5, .6, 10), sorteiaS(['#f04e37', '#ffcf33', '#1fa3a3', '#ffffff', '#ff7fa0']), { x, y: y + 2.3, z });
    liso.caixa(x + 1.2, y + .35, z, .7, .12, 1.8, '#f7f7f2', { rx: -.15 });
  }
  for (const s of [-1, 1]) { for (const a of [-1.6, 1.6]) liso.caixa(s * 13, 1, 212 + a, .12, 2.6, .12, '#fff'); liso.caixa(s * 13, 2.25, 212, .12, .12, 3.3, '#fff'); }
  for (let i = 0; i < 24; i++) palmeiras.push([-184 + i * 16, 203]);
  // Quiosque da colônia de pesca
  const q = lugar('pesca'); liso.caixa(q.x, 1.4, q.z + 3, 6, 2.6, 3, '#2f9fb0').caixa(q.x, 2.95, q.z + 2.4, 7, .25, 5, '#f3e7cf'); solido(q.x - 3, q.x + 3, q.z + 1.6, q.z + 4.5, 3);
  placa(q, q.x, 3.5, q.z + .4, Math.PI);
  montaMorro(chao);
  const mc = new THREE.Mesh(chao.geo(), matLiso); mc.receiveShadow = true; cena.add(mc);
  for (const k in fach) { const m = new THREE.Mesh(fach[k].geo(), janelas[k]); m.castShadow = m.receiveShadow = true; cena.add(m); }
  const ml = new THREE.Mesh(liso.geo(), matLiso); ml.castShadow = ml.receiveShadow = true; cena.add(ml);
  plantas(); luzesDeRua();
}
function praca(x, z, chao) {
  chao.caixa(x, -.33, z, 38, 1, 4, '#d9c9a6').caixa(x, -.33, z, 4, 1, 38, '#d9c9a6').add(CIL, '#d9c9a6', { x, y: .1, z, sx: 9, sy: .16, sz: 9 });
  liso.add(CIL, '#cfc8ba', { x, y: .5, z, sx: 3.4, sy: .8, sz: 3.4 }).add(CIL, '#3fa8c4', { x, y: .88, z, sx: 3, sy: .1, sz: 3 })
    .add(CIL, '#e8e2d5', { x, y: 1.4, z, sx: .5, sy: 2, sz: .5 }).add(CIL, '#e8e2d5', { x, y: 2.4, z, sx: 1.4, sy: .2, sz: 1.4 });
  solido(x - 2.8, x + 2.8, z - 2.8, z + 2.8, 1.2);
  for (let a = 0; a < 4; a++) {
    const c = Math.cos(a * TAU / 4 + .785), s = Math.sin(a * TAU / 4 + .785);
    liso.caixa(x + c * 7.5, .62, z + s * 7.5, 2.2, .1, .6, '#a56a3a', { ry: -a * TAU / 4 + .785 });
    bancos.push([x + c * 7.5, z + s * 7.5, Math.atan2(-c, -s)]);
    for (let k = 0; k < 3; k++) arvores.push([x + c * (15 + k * 3) + rs(-3, 3), z + s * (15 + k * 2) + rs(-3, 3)]);
  }
}
function loja(l) {
  const f = 8.05, px = l.lx + l.dx * f, pz = l.lz + l.dz * f, ry = Math.atan2(l.dx, l.dz), lado = l.dx ? 1 : 0;
  const c = (o, y, fora, w, h, d, cor) => liso.caixa(px + l.dx * fora + (lado ? 0 : o), y, pz + l.dz * fora + (lado ? o : 0), w, h, d, cor, { ry });
  c(0, 1.75, .05, 14, 3.2, .15, l.cor); c(-4.3, 1.8, .15, 4.6, 2.5, .1, '#9fd0da'); c(4.3, 1.8, .15, 4.6, 2.5, .1, '#9fd0da'); c(0, 1.55, .15, 2.4, 2.8, .1, '#26323a');
  for (let i = -3; i <= 3; i++) c(i * 2, 3.5, .85, 2, .14, 1.7, i % 2 ? '#fff8ea' : l.cor);
  placa(l, px + l.dx * .2, 4.6, pz + l.dz * .2, ry);
}
function placa(l, x, y, z, ry) {
  const m = new THREE.Mesh(new THREE.PlaneGeometry(8.5, 1.6), new THREE.MeshBasicMaterial({ map: texto(l.nome, l.cor) }));
  m.position.set(x, y, z); m.rotation.y = ry; cena.add(m); l.placa = m;
}
function montaMorro(chao) {
  const g = new THREE.PlaneGeometry(760, 200, 38, 25); g.rotateX(-Math.PI / 2); g.translate(0, 0, -287);
  for (let i = 0, p = g.attributes.position; i < p.count; i++) p.setY(i, Math.min(altura(-300, Math.min(p.getZ(i), -190.01)), 26) + (p.getZ(i) < -290 ? rs(0, 9) : 0) - (Math.abs(p.getX(i)) > 215 ? .5 : 0));
  g.computeVertexNormals();
  const m = new THREE.Mesh(g, new THREE.MeshLambertMaterial({ color: '#7f9a56' })); m.receiveShadow = true; cena.add(m);
  // Ladeiras de concreto seguindo a rua
  for (let i = 0; i <= 6; i++) for (let z = -194; z > -284; z -= 6) liso.caixa(noX(i), altura(0, z) - .1, z, 7, .3, 6.4, '#8e8b84', { rx: .2637 });
  const tijolo = ['#c96f4a', '#b85f3e', '#d78a5e', ...COR_CASA];
  for (let f = 0; f < 6; f++) for (let x = -172; x < 176; x += 9.6) {
    const px = x + rs(-.7, .7), pz = -201 - f * 14.5 + rs(-1, 1);
    if (Math.abs(((px + 180 + 30) % 60) - 30) < 9 || rs() < .1) { if (rs() < .4 && Math.abs(((px + 210) % 60) - 30) > 5) arvores.push([px, pz]); continue; }
    const w = rs(6.6, 8.4), d = rs(6, 8), y = altura(px, pz), h = rs() < .55 ? 3.2 : 6.4, cor = sorteiaS(tijolo);
    fach.casa.fachada(px, pz, w, d, y - 2, y + h, cor); liso.caixa(px, y + h + .1, pz, w + .3, .25, d + .3, '#a9a49a');
    liso.caixa(px, y + 1, pz + d / 2 + .05, 1.1, 2.1, .1, sorteiaS(['#3a5a78', '#7a4a2a', '#2f6b4f']));
    if (rs() < .7) liso.add(CIL, '#2f7fc4', { x: px + rs(-2, 2), y: y + h + .9, z: pz + rs(-2, 1), sx: .7, sy: 1.3, sz: .7 });
    if (rs() < .3) fach.casa.fachada(px - 1, pz, w - 2.4, d - 1, y + h, y + h + 3.2, sorteiaS(tijolo)), liso.caixa(px - 1, y + h + 3.3, pz, w - 2, .2, d - .6, '#a9a49a');
    solido(px - w / 2, px + w / 2, pz - d / 2, pz + d / 2, y + h);
  }
  // Serra e ilhas no horizonte
  const s = new Molde();
  for (const [x, z, r, h] of [[-330, -330, 110, 130], [-160, -430, 130, 150], [30, -450, 150, 110], [210, -400, 100, 170], [360, -300, 110, 110], [430, 40, 90, 90], [-430, 20, 100, 110], [-250, 520, 60, 75], [-190, 560, 70, 38], [280, 560, 75, 55]])
    s.add(new THREE.SphereGeometry(1, 14, 9), z > 200 ? '#5b7f58' : '#56854c', { x, y: -8, z, sx: r, sy: h, sz: r * .8 });
  cena.add(new THREE.Mesh(s.geo(), matLiso));
}
function instancia(molde, lista, f) {
  const m = new THREE.InstancedMesh(molde.geo(), matLiso, lista.length), o = new THREE.Object3D();
  lista.forEach((p, i) => { o.position.set(p[0], altura(p[0], p[1]), p[1]); o.rotation.set(0, 0, 0); o.scale.setScalar(1); f(o, p); o.updateMatrix(); m.setMatrixAt(i, o.matrix); });
  m.castShadow = true; m.frustumCulled = false; cena.add(m); return m;
}
function plantas() {
  const a = new Molde(); a.add(CIL, '#7a5434', { y: 1.4, sx: .2, sy: 2.8, sz: .2 });
  for (const [x, y, z, s, k] of [[0, 3.8, 0, 1.6, '#4c8a3a'], [.9, 3.3, .4, 1.1, '#5b9c42'], [-.8, 3.4, -.5, 1.2, '#437c36'], [.1, 4.6, -.2, 1, '#69ab4a']]) a.add(new THREE.IcosahedronGeometry(1, 1), k, { x, y, z, s });
  instancia(a, arvores, o => { o.rotation.y = rs(TAU); o.scale.setScalar(rs(.8, 1.35)); });
  const p = new Molde(); for (let i = 0; i < 6; i++) p.add(CIL, i % 2 ? '#94714c' : '#a5815a', { x: i * i * .025, y: .6 + i * 1.15, z: 0, sx: .2 - i * .012, sy: 1.25, sz: .2 - i * .012, rz: -i * .04 });
  for (let i = 0; i < 9; i++) {
    const an = i / 9 * TAU, c = Math.cos(an), s = Math.sin(an);
    for (let k = 0; k < 3; k++) p.caixa(.62 + c * (.55 + k * .95), 7.05 + [.12, .02, -.55][k], s * (.55 + k * .95), 1.15, .07, .55 - k * .13, i % 2 ? '#3f8f45' : '#57a84e', { ry: -an, rz: [.15, -.35, -.75][k] });
  }
  instancia(p, palmeiras, o => { o.rotation.y = rs(TAU); o.scale.setScalar(rs(.85, 1.2)); });
}

// ---- Postes e semáforos ----
let matPoste, matPoca; const sinal = {};
function luzesDeRua() {
  for (let i = 0; i < 20; i++) postes.push([-180 + i * 19, 189.5, 0]);
  const p = new Molde().add(CIL, '#5d666b', { y: 3, sx: .09, sy: 6, sz: .09 }).caixa(.7, 6, 0, 1.6, .1, .12, '#5d666b');
  const vira = (o, q) => { o.rotation.y = q[2] > 0 ? Math.PI : q[2] < 0 ? 0 : Math.PI / 2; };
  instancia(p, postes, vira);
  matPoste = new THREE.MeshBasicMaterial({ color: '#777' });
  const l = instancia(new Molde().caixa(1.3, 5.92, 0, .7, .12, .3, '#fff'), postes, vira); l.material = matPoste; l.castShadow = false;
  const halo = tela(128, 128, g => { const r = g.createRadialGradient(64, 64, 0, 64, 64, 64); r.addColorStop(0, 'rgba(255,205,130,.9)'); r.addColorStop(.4, 'rgba(255,180,90,.35)'); r.addColorStop(1, 'rgba(255,170,80,0)'); g.fillStyle = r; g.fillRect(0, 0, 128, 128); });
  matPoca = new THREE.MeshBasicMaterial({ map: halo, transparent: true, opacity: 0, blending: THREE.AdditiveBlending, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -4 });
  const g = new THREE.PlaneGeometry(13, 13); g.rotateX(-Math.PI / 2);
  const pc = new THREE.InstancedMesh(g, matPoca, postes.length), o = new THREE.Object3D();
  postes.forEach((q, i) => { o.position.set(q[0] + (q[2] ? -q[2] * 1.3 : 0), .19, q[1] - (q[2] ? 0 : 1.3)); o.updateMatrix(); pc.setMatrixAt(i, o.matrix); }); pc.frustumCulled = false; cena.add(pc); luzesDeRua.poca = pc;
  const haste = [], focos = [[], []];
  for (let i = 1; i < 6; i++) for (let j = 1; j < 6; j++) for (const [d, [dx, dz]] of [[0, 1], [1, 0], [0, -1], [-1, 0]].entries()) {
    const x = noX(i) + dx * 7.8 - dz * 7.8, z = noX(j) + dz * 7.8 + dx * 7.8; haste.push([x, z, d]); focos[d % 2].push([x, z, d]);
  }
  instancia(new Molde().add(CIL, '#39424a', { y: 2.2, sx: .08, sy: 4.4, sz: .08 }).caixa(0, 4.4, 0, .42, 1.2, .36, '#1d2327'), haste, () => {});
  focos.forEach((f, i) => { const m = instancia(new Molde().add(BOLA, '#fff', { y: 4.4, s: .24, sy: .45 }), f, () => {}); m.castShadow = false; sinal[i] = m.material = new THREE.MeshBasicMaterial({ color: '#0f0' }); });
}
// eixo 0 = norte/sul, 1 = leste/oeste
const verde = eixo => { const t = tempo % 18; return eixo === 0 ? t < 7.5 : t > 9 && t < 16.5; };

// ---- Céu, sol, mar e chuva ----
const CEU = [ // hora, topo, horizonte, sol, ambiente, força do sol
  [0, '#070d24', '#16264a', '#7f9be0', '#4a5f9a', .35], [5, '#101a3c', '#3a3f68', '#8fa4e0', '#56689c', .35], [6.2, '#3a5a94', '#ffae7a', '#ffb27a', '#8c93b0', 1.3],
  [8, '#3f94d6', '#cfeaf2', '#fff0d0', '#b9cfdc', 2.5], [13, '#2c86d4', '#bfe6f2', '#fffaf0', '#c4d8e2', 2.9], [16.5, '#3d86c8', '#ffe0ac', '#ffd9a0', '#c0bfc2', 2.6],
  [18, '#4b4f9c', '#ff8a5a', '#ff9a5a', '#a08aa8', 1.7], [19.2, '#1c1f56', '#a04a78', '#a586d0', '#6d6aa4', .5], [20.5, '#0a1230', '#1d2c58', '#7f9be0', '#4d62a0', .35], [24, '#070d24', '#16264a', '#7f9be0', '#4a5f9a', .35],
].map(l => l.map((v, i) => i > 0 && i < 5 ? new THREE.Color(v) : v));
const hemi = new THREE.HemisphereLight('#fff', '#a99b88', 1.6), sol = new THREE.DirectionalLight('#fff', 2);
sol.castShadow = true; sol.shadow.mapSize.set(1024, 1024); Object.assign(sol.shadow.camera, { left: -42, right: 42, top: 42, bottom: -42, near: 10, far: 220 }); sol.shadow.bias = -.0012; sol.shadow.normalBias = .05;
cena.add(hemi, sol, sol.target); cena.fog = new THREE.Fog('#cde', 90, 560);
const uCeu = { topo: { value: new THREE.Color() }, hor: { value: new THREE.Color() }, sol: { value: new THREE.Vector3(0, 1, 0) }, cs: { value: new THREE.Color() }, noite: { value: 0 }, t: { value: 0 }, nub: { value: .3 } };
const domo = new THREE.Mesh(new THREE.SphereGeometry(900, 24, 14), new THREE.ShaderMaterial({
  side: THREE.BackSide, depthWrite: false, fog: false, uniforms: uCeu,
  vertexShader: 'varying vec3 d;void main(){d=normalize(position);gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `varying vec3 d;uniform vec3 topo,hor,sol,cs;uniform float noite,t,nub;
  float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
  float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
  void main(){vec3 v=normalize(d);float y=max(v.y,0.);vec3 c=mix(hor,topo,pow(y,.55));
  float s=max(dot(v,sol),0.);c+=cs*(pow(s,350.)*2.+pow(s,9.)*.22)*(1.-noite*.6);
  if(y>.02){vec2 p=v.xz/(y+.12);float q=n(p*1.6+t*.01)*.6+n(p*3.7-t*.013)*.4;float w=smoothstep(1.-nub-.28,1.-nub+.2,q)*smoothstep(.02,.22,y);c=mix(c,mix(hor,vec3(1.),.45*(1.-noite)),w*.75);
  vec2 g=floor(v.xz/(y+.4)*130.);c+=step(.9965,h(g))*noite*(1.-w)*.9;}
  gl_FragColor=vec4(c,1.);
  #include <colorspace_fragment>
  }`,
})); domo.frustumCulled = false; domo.renderOrder = -1; cena.add(domo);
const uMar = { t: uCeu.t, topo: uCeu.topo, hor: uCeu.hor, sol: uCeu.sol, cs: uCeu.cs, luz: { value: 1 } };
const mar = new THREE.Mesh(new THREE.PlaneGeometry(1600, 700).rotateX(-Math.PI / 2).translate(0, -.62, 560), new THREE.ShaderMaterial({
  transparent: true, uniforms: uMar,
  vertexShader: 'varying vec3 w;void main(){w=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
  fragmentShader: `varying vec3 w;uniform float t,luz;uniform vec3 topo,hor,sol,cs;
  void main(){vec2 p=w.xz;float a=sin(p.x*.35+t*1.1+sin(p.y*.21))+sin(p.y*.8-t*1.6+sin(p.x*.13)*2.);float b=sin(p.x*1.7+p.y*1.1+t*2.)+sin(p.y*2.3-p.x*.9-t*1.7);
  vec3 N=normalize(vec3(a*.045+b*.05,1.,b*.06));vec3 V=normalize(cameraPosition-w);float f=pow(1.-max(dot(N,V),0.),4.);
  float fundo=smoothstep(218.,275.,p.y);vec3 c=mix(vec3(.12,.62,.6),vec3(.01,.2,.33),fundo)*luz;c=mix(c,mix(hor,topo,.35),f*.75);
  c+=cs*pow(max(dot(reflect(-V,N),sol),0.),70.)*.9;
  float praia=219.+sin(t*.6+p.x*.05)*1.6+sin(p.x*.21+t*.3);float e=smoothstep(2.2,0.,abs(p.y-praia-1.6)+b*.35)+smoothstep(1.1,0.,abs(p.y-praia-9.-sin(p.x*.07+t*.4)*2.)+a*.35)*.6;
  c=mix(c,vec3(1.)*(.35+luz*.65),clamp(e,0.,1.)*.85);float d=length(cameraPosition-w);c=mix(c,hor,smoothstep(150.,680.,d));
  gl_FragColor=vec4(c,smoothstep(praia-.5,praia+3.,p.y)*mix(.8,1.,fundo));
  #include <colorspace_fragment>
  }`,
})); mar.frustumCulled = false; cena.add(mar);
const NG = 500, gChuva = new THREE.BufferGeometry(), pChuva = new Float32Array(NG * 6);
for (let i = 0; i < NG; i++) { const x = rnd(-18, 18), y = rnd(0, 16), z = rnd(-18, 18); pChuva.set([x, y, z, x + .05, y + .8, z], i * 6); }
gChuva.setAttribute('position', new THREE.BufferAttribute(pChuva, 3));
const chuva = new THREE.LineSegments(gChuva, new THREE.LineBasicMaterial({ color: '#cfe2ee', transparent: true, opacity: .45 })); chuva.frustumCulled = false; chuva.visible = false; cena.add(chuva);

let tempo = 0, molhado = 0, noite = 0; const clima = { chove: false, ate: 260 };
const _cor = new THREE.Color(), cinza = new THREE.Color('#8d9ba6');
function atualizaCeu(dt, foco) {
  uCeu.t.value = tempo; const h = S.hora; let i = 0; while (CEU[i + 1][0] <= h) i++;
  const a = CEU[i], b = CEU[i + 1], k = (h - a[0]) / (b[0] - a[0]);
  noite = h < 5 || h > 20 ? 1 : h < 6.8 ? 1 - (h - 5) / 1.8 : h > 18 ? (h - 18) / 2 : 0;
  if (tempo > clima.ate) { clima.chove = !clima.chove && Math.random() < .55; clima.ate = tempo + (clima.chove ? rnd(60, 110) : rnd(150, 300)); }
  molhado = suave(molhado, clima.chove ? 1 : 0, .3, dt);
  uCeu.topo.value.lerpColors(a[1], b[1], k); uCeu.hor.value.lerpColors(a[2], b[2], k);
  _cor.copy(cinza).multiplyScalar(1 - noite * .85); uCeu.topo.value.lerp(_cor, molhado * .7); uCeu.hor.value.lerp(_cor, molhado * .6);
  uCeu.noite.value = noite; uCeu.nub.value = .32 + molhado * .5;
  sol.color.lerpColors(a[3], b[3], k); sol.intensity = mistura(a[5], b[5], k) * (1 - molhado * .6); uCeu.cs.value.copy(sol.color).multiplyScalar(1 - molhado);
  hemi.color.lerpColors(a[4], b[4], k); hemi.intensity = mistura(2.5, 3.4, noite);
  const an = (h >= 6 && h <= 18.8 ? (h - 6) / 12.8 : .3) * Math.PI;
  const dir = uCeu.sol.value.set(Math.cos(an) * .8, Math.max(Math.sin(an), .16), .45).normalize();
  sol.position.copy(foco).addScaledVector(dir, 110); sol.target.position.copy(foco);
  cena.fog.color.copy(uCeu.hor.value); cena.fog.near = 90 - molhado * 50; cena.fog.far = 560 - molhado * 260;
  uMar.luz.value = 1 - noite * .8; domo.position.copy(camera.position);
  for (const j in janelas) janelas[j].emissiveIntensity = noite * .9;
  matPoste.color.setScalar(noite > .3 ? 1 : .45); if (noite > .3) matPoste.color.set('#ffdca0'); matPoca.opacity = noite * .55; luzesDeRua.poca.visible = noite > .02;
  for (const e of [0, 1]) sinal[e].color.set(verde(e) ? '#3dff7a' : (tempo % 18 > 7.5 && tempo % 18 < 9 && e === 0) || (tempo % 18 > 16.5 && e === 1) ? '#ffc933' : '#ff3b30');
  chuva.visible = molhado > .1;
  if (chuva.visible) {
    chuva.position.set(camera.position.x, camera.position.y - 6, camera.position.z); chuva.material.opacity = molhado * .45;
    for (let q = 0; q < NG; q++) { const y = q * 6 + 1; let v = pChuva[y] - 22 * dt; if (v < 0) v += 16; pChuva[y] = v; pChuva[y + 3] = v + .8; }
    gChuva.attributes.position.needsUpdate = true;
  }
}
