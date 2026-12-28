// Utilidades compartilhadas: matemática, montagem de malhas e estado salvo.
const TAU = Math.PI * 2;
const rnd = (a = 1, b) => b === undefined ? Math.random() * a : a + Math.random() * (b - a);
const sorteia = l => l[Math.floor(Math.random() * l.length)];
const limita = (v, a, b) => Math.max(a, Math.min(b, v));
const mistura = (a, b, t) => a + (b - a) * t;
const suave = (a, b, k, dt) => b + (a - b) * Math.exp(-k * dt);
const dist2 = (a, b) => Math.hypot(a.x - b.x, a.z - b.z);
const difAng = (a, b) => { let d = (b - a) % TAU; if (d > Math.PI) d -= TAU; if (d < -Math.PI) d += TAU; return d; };
const reais = v => 'R$ ' + Math.round(v).toLocaleString('pt-BR');
const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const $ = id => document.getElementById(id);

// Sorteio com semente: a cidade nasce igual em toda partida.
let _semente = 77;
const rs = (a = 1, b) => {
  _semente = (_semente * 16807) % 2147483647;
  const r = _semente / 2147483647;
  return b === undefined ? r * a : a + r * (b - a);
};
const sorteiaS = l => l[Math.floor(rs(l.length))];

// Junta várias formas numa malha só (uma chamada de desenho), com cor por vértice.
class Molde {
  constructor() { this.p = []; this.n = []; this.c = []; this.b = []; this.u = []; }
  add(geo, cor, t = {}, osso = 0) {
    const g = geo.index ? geo.toNonIndexed() : geo;
    const m = new THREE.Matrix4().compose(
      new THREE.Vector3(t.x || 0, t.y || 0, t.z || 0),
      new THREE.Quaternion().setFromEuler(new THREE.Euler(t.rx || 0, t.ry || 0, t.rz || 0)),
      new THREE.Vector3(t.sx || t.s || 1, t.sy || t.s || 1, t.sz || t.s || 1));
    const nm = new THREE.Matrix3().getNormalMatrix(m), v = new THREE.Vector3(), k = new THREE.Color(cor);
    const P = g.attributes.position, N = g.attributes.normal;
    for (let i = 0; i < P.count; i++) {
      v.fromBufferAttribute(P, i).applyMatrix4(m); this.p.push(v.x, v.y, v.z);
      v.fromBufferAttribute(N, i).applyMatrix3(nm).normalize(); this.n.push(v.x, v.y, v.z);
      this.c.push(k.r, k.g, k.b); this.b.push(osso);
    }
    return this;
  }
  caixa(x, y, z, w, h, d, cor, t = {}, osso) { return this.add(CUBO, cor, { x, y, z, sx: w, sy: h, sz: d, ...t }, osso); }
  // Quatro paredes com UV em metros, para repetir a textura de janelas.
  fachada(x, z, w, d, y0, y1, cor, escala = 25.6) {
    const k = new THREE.Color(cor), a = w / 2, b = d / 2;
    const u0 = Math.floor(rs(8)) / 8, v0 = Math.floor(rs(8)) / 8;
    const lado = (ax, az, bx, bz, nx, nz, L) => {
      const n = Math.max(1, Math.round(L / 3.2)) * 3.2 / escala, h = Math.max(1, Math.round((y1 - y0) / 3.2)) * 3.2 / escala;
      const q = [[ax, y0, az, 0, 0], [bx, y0, bz, n, 0], [bx, y1, bz, n, h], [ax, y0, az, 0, 0], [bx, y1, bz, n, h], [ax, y1, az, 0, h]];
      for (const [X, Y, Z, U, V] of q) {
        this.p.push(X, Y, Z); this.n.push(nx, 0, nz); this.c.push(k.r, k.g, k.b); this.b.push(0); this.u.push(U + u0, V + v0);
      }
    };
    lado(x - a, z + b, x + a, z + b, 0, 1, w); lado(x + a, z - b, x - a, z - b, 0, -1, w);
    lado(x + a, z + b, x + a, z - b, 1, 0, d); lado(x - a, z - b, x - a, z + b, -1, 0, d);
    return this;
  }
  geo(ossos) {
    const g = new THREE.BufferGeometry(), f = (a, n) => new THREE.Float32BufferAttribute(a, n);
    g.setAttribute('position', f(this.p, 3)); g.setAttribute('normal', f(this.n, 3)); g.setAttribute('color', f(this.c, 3));
    if (this.u.length) g.setAttribute('uv', f(this.u, 2));
    if (ossos) {
      const si = [], sw = [];
      for (const b of this.b) { si.push(b, 0, 0, 0); sw.push(1, 0, 0, 0); }
      g.setAttribute('skinIndex', new THREE.Uint16BufferAttribute(si, 4)); g.setAttribute('skinWeight', f(sw, 4));
    }
    return g;
  }
}
const CUBO = new THREE.BoxGeometry(1, 1, 1);
const CIL = new THREE.CylinderGeometry(1, 1, 1, 12);
const BOLA = new THREE.SphereGeometry(1, 12, 9);

function tela(w, h, f) {
  const c = document.createElement('canvas'); c.width = w; c.height = h; f(c.getContext('2d'), w, h);
  const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 4; return t;
}

// ---- Estado salvo ----
const CHAVE = 'vila-mare-rp-1';
const novoEstado = () => ({
  nome: '', pele: 2, cabelo: 0, corCabelo: 0, camisa: 0, calca: 0,
  carteira: 120, banco: 300, vida: 100, fome: 70, sede: 70, rep: 0,
  itens: { agua: 1 }, carros: [], casas: [], hora: 16.6, dia: 1, x: -160, z: 113,
  passo: 0, zap: [], posts: [], extrato: [], amigos: {}, servicos: 0, som: true, sombra: true, sens: 1,
});
let S = novoEstado();
const temSalvo = d => d && typeof d === 'object' && typeof d.nome === 'string' && d.nome;
function carrega() {
  try { const d = JSON.parse(localStorage.getItem(CHAVE)); return temSalvo(d) ? d : null; } catch (e) { return null; }
}
function salva() { if (S.nome) try { localStorage.setItem(CHAVE, JSON.stringify(S)); } catch (e) { /* sem armazenamento: a partida só não fica salva */ } }
