// Carros e motos: modelos, física, trânsito com semáforo e polícia.
const TIPOS = {
  moto: { nome: 'Moto Zica 160', preco: 900, vmax: 27, ac: 11, grip: 7, raio: .55, comp: .75, massa: .35, vida: 70 },
  hatch: { nome: 'Pulga 1.0', preco: 2800, vmax: 25, ac: 8, grip: 6, raio: .95, comp: 1.15, massa: 1, vida: 100 },
  sedan: { nome: 'Barão Sedan', preco: 5200, vmax: 31, ac: 10, grip: 6, raio: 1, comp: 1.4, massa: 1.2, vida: 120 },
  van: { nome: 'Kombinada', preco: 6500, vmax: 23, ac: 7, grip: 5.5, raio: 1.05, comp: 1.45, massa: 1.7, vida: 180 },
  esportivo: { nome: 'Tubarão GT', preco: 18000, vmax: 43, ac: 16, grip: 6.4, raio: 1, comp: 1.35, massa: 1.1, vida: 110 },
  policia: { nome: 'Viatura', vmax: 36, ac: 13, grip: 7, raio: 1, comp: 1.4, massa: 1.4, vida: 260 },
  taxi: { nome: 'Táxi', vmax: 30, ac: 10, grip: 6.2, raio: 1, comp: 1.4, massa: 1.2, vida: 150 },
};
const TINTAS = ['#d63a2c', '#f2f0ea', '#24364f', '#1f8f8a', '#f0b429', '#30343a', '#8fa3ad', '#6d3b73', '#3d7a45', '#ef7d3b'];
const matLata = new THREE.MeshPhongMaterial({ vertexColors: true, shininess: 90, specular: '#777' });
const matFarol = new THREE.MeshBasicMaterial({ vertexColors: true });
const matGiro = [new THREE.MeshBasicMaterial({ color: '#f00' }), new THREE.MeshBasicMaterial({ color: '#04f' })];
const _geos = {};
function perfil(pts, larg, chanfro = .06) { // desenho de lado, extrudado na largura
  const s = new THREE.Shape(); pts.forEach(([a, b], i) => i ? s.lineTo(a, b) : s.moveTo(a, b));
  const g = new THREE.ExtrudeGeometry(s, { depth: larg - chanfro * 2, bevelThickness: chanfro, bevelSize: chanfro, bevelSegments: 2, steps: 1 });
  g.translate(0, 0, -(larg - chanfro * 2) / 2); g.rotateY(-Math.PI / 2); return g;
}
function modelo(tipo, cor) {
  const k = tipo + cor; if (_geos[k]) return _geos[k];
  const m = new Molde(), l = new Molde(), r = new Molde(); let rodas, ry = .33;
  if (tipo === 'moto') {
    m.caixa(0, .62, .05, .2, .28, .8, '#2b2e33').add(BOLA, cor, { y: .86, z: .22, sx: .17, sy: .16, sz: .33 }).caixa(0, .86, -.32, .24, .1, .66, '#17181b').caixa(0, .82, -.72, .18, .1, .3, cor, { rx: .3 });
    for (const s of [-1, 1]) m.caixa(s * .1, .62, .66, .05, .75, .05, '#b9bec4', { rx: -.42 }).caixa(s * .13, .4, -.35, .05, .07, .7, '#8b9096').add(CIL, '#111', { x: s * .3, y: 1.06, z: .42, rz: Math.PI / 2, sx: .025, sy: .2, sz: .025 });
    m.caixa(0, 1.04, .45, .5, .04, .04, '#33363c').caixa(0, .66, .72, .15, .05, .5, cor, { rx: .1 }).caixa(0, .3, 0, .3, .2, .3, '#7d8288').caixa(.18, .34, -.45, .09, .1, .6, '#c9ced3');
    l.add(BOLA, '#fff6d8', { y: .92, z: .55, s: .1 }).caixa(0, .82, -.9, .14, .06, .03, '#ff3322');
    rodas = [.72, -.68]; r.add(new THREE.TorusGeometry(.27, .065, 7, 18), '#17181a', { ry: Math.PI / 2 }).add(CIL, '#a9afb5', { rz: Math.PI / 2, sx: .06, sy: .16, sz: .06 });
    for (let i = 0; i < 3; i++) r.caixa(0, 0, 0, .03, .5, .035, '#c4c9ce', { rx: i * TAU / 6 });
  } else {
    const F = {
      hatch: { w: 1.68, b: [[-1.75, .3], [1.75, .3], [1.8, .62], [1.6, .82], [.85, .95], [-1.7, .98], [-1.82, .6]], c: [[.95, .93], [.35, 1.46], [-1.35, 1.48], [-1.72, .95]], e: 1.12 },
      sedan: { w: 1.82, b: [[-2.15, .3], [2.15, .3], [2.22, .62], [2.02, .8], [1, .92], [-1.3, .95], [-2.12, .93], [-2.24, .6]], c: [[1.05, .9], [.35, 1.42], [-.85, 1.43], [-1.6, .93]], e: 1.36 },
      van: { w: 1.9, b: [[-2.2, .32], [2.15, .32], [2.25, .8], [2.05, 1.12], [-2.2, 1.12]], c: [[2.02, 1.08], [1.55, 1.98], [-2.1, 2.02], [-2.16, 1.08]], e: 1.4 },
      esportivo: { w: 1.94, b: [[-2.05, .24], [2.15, .22], [2.24, .42], [1.95, .62], [.9, .78], [-1.4, .88], [-2.1, .86], [-2.16, .5]], c: [[.85, .76], [.05, 1.16], [-.75, 1.17], [-1.75, .86]], e: 1.36 },
    }[{ policia: 'sedan', taxi: 'sedan' }[tipo] || tipo];
    const topo = F.c[1], tras = F.c[2], w = F.w;
    m.add(perfil(F.b, w), cor).add(perfil(F.c, w - .22, .05), '#1b2a35').add(perfil([[topo[0] - .02, topo[1] - .03], [topo[0] - .1, topo[1] + .05], [tras[0] + .08, tras[1] + .06], [tras[0] + .02, tras[1] - .03]], w - .2, .03), cor);
    const meio = (topo[0] + tras[0]) / 2; m.caixa(0, (F.c[0][1] + topo[1]) / 2 + .02, meio, w - .1, topo[1] - F.c[0][1], .09, cor);
    if (tipo === 'van') m.caixa(0, .98, 0, w + .02, .08, 4.2, '#f7f2e4').caixa(0, 1.5, -.9, w - .08, .85, .1, cor);
    const fz = F.b[2][0] - .02, tz = F.b.at(-1)[0] + .01, fy = F.b[2][1];
    m.caixa(0, .36, 0, w + .02, .13, fz * 2 - .7, '#22262a').caixa(0, fy - .16, fz + .02, w * .5, .15, .08, '#15181b').caixa(0, .36, fz, w - .1, .16, .16, '#2b2f34').caixa(0, .38, tz, w - .1, .18, .14, '#2b2f34');
    for (const s of [-1, 1]) {
      m.caixa(s * (w / 2 + .1), .98 + (tipo === 'van' ? .25 : 0), topo[0] + .42, .2, .13, .09, cor).caixa(s * (w / 2 + .005), .8, meio + .15, .02, .03, .18, '#d5d9dc');
      for (const z of [F.e, -F.e]) m.add(CIL, '#0e0f11', { x: s * (w / 2 - .1), y: .36, z, rz: Math.PI / 2, sx: .41, sy: .24, sz: .41 });
      l.caixa(s * w * .36, fy + .02, fz + .02, .34, .13, .09, '#fff6d8').caixa(s * w * .37, fy + .1, tz, .3, .13, .07, '#e02a20');
    }
    l.caixa(0, .56, tz - .05, .42, .13, .03, '#f4f4f4');
    if (tipo === 'esportivo') { m.caixa(0, 1.1, -1.95, w - .1, .05, .32, '#17191c'); for (const s of [-1, 1]) m.caixa(s * .6, .98, -1.95, .05, .22, .12, '#17191c').caixa(s * .22, .7, 1.45, .2, .012, 1.2, '#f7f7f7', { rx: .15 }); }
    if (tipo === 'policia') { m.caixa(0, .66, .1, w + .015, .2, 2.5, '#1d3f7a').caixa(0, 1.5, -.2, 1.15, .08, .28, '#222'); }
    if (tipo === 'taxi') { l.caixa(0, 1.58, -.2, .62, .2, .2, '#fff3b0'); for (let i = -6; i < 6; i++) m.caixa(0, .72 + (i & 1) * .08, i * .2, w + .015, .08, .2, '#17181a'); }
    rodas = [F.e, -F.e]; r.d = w;
    for (const s of [-1, 1]) { r.add(CIL, '#16171a', { x: s * (w / 2 - .1), rz: Math.PI / 2, sx: .33, sy: .22, sz: .33 }).add(CIL, '#b8bec4', { x: s * (w / 2 + .012), rz: Math.PI / 2, sx: .2, sy: .02, sz: .2 }); for (let i = 0; i < 3; i++) r.caixa(s * (w / 2 + .025), 0, 0, .02, .38, .05, '#5f666d', { rx: i * TAU / 6 }); }
  }
  return _geos[k] = { corpo: m.geo(), luz: l.geo(), roda: r.geo(), rodas, ry };
}
const carros = [];
function novoCarro(tipo, cor, x, z, h, modo = 'parado') {
  const M = modelo(tipo, cor), g = new THREE.Group(), corpo = new THREE.Group(); corpo.add(new THREE.Mesh(M.corpo, matLata), new THREE.Mesh(M.luz, matFarol)); corpo.children[0].castShadow = true; g.add(corpo);
  const rodas = M.rodas.map(z => { const p = new THREE.Group(), r = new THREE.Mesh(M.roda, matLata); p.position.set(0, M.ry, z); p.add(r); g.add(p); return p; });
  if (tipo === 'policia') for (const s of [0, 1]) { const b = new THREE.Mesh(CUBO, matGiro[s]); b.scale.set(.48, .13, .24); b.position.set(s ? .28 : -.28, 1.59, -.2); corpo.add(b); }
  cena.add(g);
  const c = { tipo, cor, T: TIPOS[tipo], g, corpo, rodas, x, z, y: altura(x, z), h, vx: 0, vz: 0, vel: 0, dir: 0, giro: 0, vida: TIPOS[tipo].vida, modo, ox: 0, oz: 0, preso: 0 };
  carros.push(c); posiciona(c, .016); return c;
}
function removeCarro(c) { if (!c) return; cena.remove(c.g); const i = carros.indexOf(c); if (i >= 0) carros.splice(i, 1); }
function posiciona(c, dt) {
  const s = Math.sin(c.h), o = Math.cos(c.h), e = c.T.comp * 1.1, a = altura(c.x + s * e, c.z + o * e), b = altura(c.x - s * e, c.z - o * e);
  c.y = suave(c.y, (a + b) / 2, 16, dt); c.g.position.set(c.x, c.y, c.z); c.g.rotation.set(suave(c.g.rotation.x, -Math.atan2(a - b, e * 2), 12, dt), c.h, 0, 'YXZ');
  c.giro += c.vel * dt / .33; for (const [i, r] of c.rodas.entries()) { r.children[0].rotation.x = c.giro; if (!i) r.rotation.y = -c.dir * .45; }
  const inc = c.tipo === 'moto' ? c.dir * limita(Math.abs(c.vel) / 14, 0, 1) * .55 : -c.dir * limita(Math.abs(c.vel) / 20, 0, 1) * .06;
  c.corpo.rotation.z = suave(c.corpo.rotation.z, inc, 7, dt); c.corpo.rotation.x = suave(c.corpo.rotation.x, limita(-(c.acel || 0) * .004, -.05, .05), 6, dt);
}

// Física de direção: gás e volante entram, a derrapagem sai da aderência lateral.
function dirige(c, gas, volante, freioMao, dt) {
  const T = c.T; let s = Math.sin(c.h), o = Math.cos(c.h), fr = c.vx * s + c.vz * o, lt = -c.vx * o + c.vz * s;
  const v0 = fr, areia = c.z > 206 || c.z < -192 ? .75 : 1, vm = T.vmax * areia * (c.vida < 30 ? .6 : 1) * (c.nitro > 0 ? 1.3 : 1);
  if (c.vida <= 0) gas = 0;
  if (gas > 0) fr += (fr < 0 ? 26 : T.ac * (1 - limita(fr / vm, 0, 1) ** 1.6)) * gas * dt; else if (gas < 0) fr += (fr > .4 ? 27 : fr > -8 ? 7 : 0) * gas * dt;
  fr -= fr * (gas ? .04 : .42) * dt; if (freioMao) fr -= Math.sign(fr) * Math.min(Math.abs(fr), 9 * dt);
  lt *= Math.exp(-(freioMao ? 1.1 : T.grip * (1 - molhado * .35)) * dt);
  c.dir = suave(c.dir, volante, 9, dt); const av = Math.abs(fr);
  c.h -= c.dir * Math.sign(fr) * Math.min(av / 5, 1) * (freioMao ? 2.7 : mistura(2.15, 1.05, limita(av / 34, 0, 1))) * dt;
  s = Math.sin(c.h); o = Math.cos(c.h); c.vx = s * fr - o * lt; c.vz = o * fr + s * lt; c.vel = fr; c.lateral = Math.abs(lt); c.acel = (fr - v0) / dt;
  move(c, dt);
}
function move(c, dt) {
  c.x += c.vx * dt; c.z += c.vz * dt; const e = c.T.comp, r = c.T.raio;
  for (const f of [e, -e]) {
    const s = Math.sin(c.h) * f, o = Math.cos(c.h) * f, p = { x: c.x + s, z: c.z + o }, px = p.x, pz = p.z, b = colide(p, r);
    if (b) { c.x += p.x - px; c.z += p.z - pz; const vn = c.vx * b.x + c.vz * b.z; if (vn < 0) { c.vx -= b.x * vn * 1.25; c.vz -= b.z * vn * 1.25; bate(c, -vn, c.x + s, c.z + o); } }
  }
}
function bate(c, forca, x, z) {
  if (forca < 3.5) return; c.vida = Math.max(0, c.vida - (forca - 3) * (c === J.carro ? 1.5 : .8));
  if (Math.hypot(x - J.x, z - J.z) < 60) { Som.batida(limita(forca / 18, .15, 1)); for (let i = 0; i < 6; i++) fagulha(x, c.y + .7, z, '#ffcf70', .5, 4); }
  if (c === J.carro) { treme = Math.min(.5, forca * .025); if (forca > 13) { S.vida -= (forca - 12) * (c.tipo === 'moto' ? 2.4 : .9); pisca(); } }
}

// ---- Trânsito ----
const DIRS = [[0, 1], [1, 0], [0, -1], [-1, 0]];
function trecho(i, j, d) { const [dx, dz] = DIRS[d], x = noX(i), z = noX(j), r = 3.4, q = 9.5; return { i, j, d, tipo: 'reta', x0: x + dx * q - dz * r, z0: z + dz * q + dx * r, x1: x + dx * (PASSO - q) - dz * r, z1: z + dz * (PASSO - q) + dx * r, len: PASSO - q * 2, s: 0 }; }
function curva(t) {
  const i = t.i + DIRS[t.d][0], j = t.j + DIRS[t.d][1], op = [0, 1, 2, 3].filter(d => { const a = i + DIRS[d][0], b = j + DIRS[d][1]; return d !== (t.d + 2) % 4 && a >= 0 && b >= 0 && a < 7 && b < 7; });
  const d = op.includes(t.d) && Math.random() < .5 ? t.d : sorteia(op), n = trecho(i, j, d), x0 = t.x1, z0 = t.z1, reto = d === t.d;
  const cx = reto ? (x0 + n.x0) / 2 : DIRS[t.d][0] ? n.x0 : x0, cz = reto ? (z0 + n.z0) / 2 : DIRS[t.d][0] ? z0 : n.z0;
  return { tipo: 'curva', x0, z0, cx, cz, x1: n.x0, z1: n.z0, prox: n, s: 0, len: reto ? 19 : (Math.hypot(cx - x0, cz - z0) + Math.hypot(n.x0 - cx, n.z0 - cz)) * .84 };
}
function poeNaRua(c, min = 55, max = 130) {
  for (let k = 0; k < 40; k++) {
    const i = Math.floor(rnd(7)), j = Math.floor(rnd(7)), d = Math.floor(rnd(4)), a = i + DIRS[d][0], b = j + DIRS[d][1]; if (a < 0 || b < 0 || a > 6 || b > 6) continue;
    const t = trecho(i, j, d); t.s = rnd(2, t.len - 6); const x = mistura(t.x0, t.x1, t.s / t.len), z = mistura(t.z0, t.z1, t.s / t.len), dj = Math.hypot(x - J.x, z - J.z);
    if (dj < min || dj > max || carros.some(o => o !== c && Math.hypot(o.x - x, o.z - z) < 11)) continue;
    c.t = t; c.x = x; c.z = z; c.h = Math.atan2(...DIRS[d]); c.vel = 8; c.ox = c.oz = 0; c.vida = c.T.vida; c.preso = 0; c.alvoV = c.fuga ? 15 : rnd(8.5, 12); c.y = altura(x, z); return true;
  }
  return false;
}
function transita(c, dt) {
  const t = c.t, s = Math.sin(c.h), o = Math.cos(c.h); let v = c.alvoV * (molhado > .5 ? .8 : 1);
  if (c.susto > 0) { c.susto -= dt; v = 0; } else if (c.panico > 0) { c.panico -= dt; v = 17; }
  if (t.tipo === 'reta' && !c.fuga && !(c.panico > 0)) { const f = t.len - t.s; if (f < 13 && f > .5 && !verde(t.d % 2)) v = Math.min(v, Math.max(0, (f - 1.5) * .9)); }
  if (t.tipo === 'curva') v = Math.min(v, c.fuga ? 12 : t.len > 18 ? 9 : 6.5);
  let livre = 99; const olha = (x, z, larg, folga) => { const dx = x - c.x, dz = z - c.z, f = dx * s + dz * o, l = Math.abs(dx * o - dz * s); if (f > .5 && f < 15 && l < larg) livre = Math.min(livre, f - folga); };
  if (!c.fuga) { for (const q of carros) if (q !== c && Math.abs(q.x - c.x) + Math.abs(q.z - c.z) < 18 && (q === J.carro || Math.cos(q.h - c.h) > .2 || Math.abs(q.vel) < .5 && q.modo !== 'trafego')) olha(q.x, q.z, 1.8, 5); if (!J.carro) olha(J.x, J.z, 1.5, 3.4); for (const n of gente) if (Math.abs(n.x - c.x) < 12 && Math.abs(n.z - c.z) < 12) olha(n.x, n.z, 1.3, 3.2); }
  if (livre < 90 && !(c.preso > 7)) { v = Math.min(v, Math.max(0, livre * 1.1)); if (v < .4 && dist2(c, J) < 9 && Math.random() < dt * .35) { Som.buzina(.35); } }
  c.preso = c.vel < .3 && livre < 2 ? c.preso + dt : c.preso > 7 && c.preso < 9 ? c.preso + dt : 0;
  const v0 = c.vel; c.vel += limita(v - c.vel, -16 * dt, 5.5 * dt); if (c.vel < .02) c.vel = 0; c.acel = (c.vel - v0) / dt; t.s += c.vel * dt;
  const k = Math.min(1, t.s / t.len); let x, z, h;
  if (t.tipo === 'reta') { x = mistura(t.x0, t.x1, k); z = mistura(t.z0, t.z1, k); h = Math.atan2(t.x1 - t.x0, t.z1 - t.z0); }
  else { const a = (1 - k) * (1 - k), b = 2 * k * (1 - k), q = k * k; x = a * t.x0 + b * t.cx + q * t.x1; z = a * t.z0 + b * t.cz + q * t.z1; h = Math.atan2((1 - k) * (t.cx - t.x0) + k * (t.x1 - t.cx), (1 - k) * (t.cz - t.z0) + k * (t.z1 - t.cz)); }
  c.ox *= Math.exp(-.8 * dt); c.oz *= Math.exp(-.8 * dt); c.x = x + c.ox; c.z = z + c.oz; const dh = difAng(c.h, h); c.h += dh * Math.min(1, dt * 8); c.dir = limita(-dh * 3, -1, 1);
  c.vx = Math.sin(c.h) * c.vel; c.vz = Math.cos(c.h) * c.vel;
  if (k >= 1) c.t = t.tipo === 'reta' ? curva(t) : t.prox;
}
function criaTransito() {
  const mix = ['hatch', 'sedan', 'hatch', 'van', 'moto', 'sedan', 'taxi', 'esportivo', 'hatch', 'moto', 'sedan', 'van', 'hatch'];
  for (const t of mix) { const c = novoCarro(t, t === 'taxi' ? '#f7c52b' : sorteia(TINTAS), 0, 0, 0, 'trafego'); poeNaRua(c, 15, 170); if (t === 'moto') { c.piloto = criaGente(visual()); } if (!c.t) c.t = trecho(0, 0, 0); }
  for (const [i, j, t] of [[1, 4, 'hatch'], [3, 2, 'sedan'], [4, 1, 'van'], [2, 5, 'esportivo'], [5, 4, 'hatch'], [0, 1, 'moto'], [4, 3, 'sedan'], [1, 0, 'hatch']]) novoCarro(t, sorteia(TINTAS), bloco(i) + 13, bloco(j) + 24.3, Math.PI / 2);
}

// ---- Polícia ----
const pol = { nivel: 0, calma: 0, carros: [], guardas: [], prende: 0 };
function crime(q, motivo, onde) {
  if (J.preso || (trab && trab.id === 'policial')) return; const antes = pol.nivel; pol.nivel = limita(pol.nivel + q, 0, 5); pol.calma = 0; pol.visto = null;
  if (Math.floor(pol.nivel) > Math.floor(antes)) { aviso('Polícia acionada: ' + motivo, 'mal'); S.rep = Math.max(-100, S.rep - 3); posta(motivo + ' na ' + nomeRua(J.x, J.z) + '. Alguém viu a placa?'); }
}
function limpaPolicia() { pol.visto = null; pol.nivel = 0; pol.carros.forEach(removeCarro); pol.carros = []; pol.guardas.forEach(g => removeGente(g.corpo)); pol.guardas = []; pol.prende = 0; }
function atualizaPolicia(dt) {
  const n = Math.floor(pol.nivel), pisca2 = Math.floor(tempo * 6) % 2; matGiro[0].color.set(pisca2 ? '#ff2020' : '#400'); matGiro[1].color.set(pisca2 ? '#002060' : '#2a7bff');
  const quer = [0, 1, 2, 3, 4, 5][n];
  if (pol.carros.length < quer && Math.random() < dt * .8) { const c = novoCarro('policia', '#f4f4f2', 0, 0, 0, 'policia'); if (poeNaRua(c, 60, 110)) pol.carros.push(c); else removeCarro(c); }
  // Os policiais só sabem onde você está enquanto enxergam; depois vão ao último ponto visto
  let perto = 1e9, visto = false; const ve = o => { const d = dist2(o, J); if (d > 55) return false; for (let k = 2; k < d; k += 1.5) if (dentroDeParede(mistura(o.x, J.x, k / d), J.y + 1.2, mistura(o.z, J.z, k / d))) return false; return true; };
  if (n) visto = pol.carros.some(ve) || pol.guardas.some(ve); if (visto || !pol.visto) pol.visto = { x: J.x, z: J.z }; const V = pol.visto;
  for (const c of [...pol.carros]) {
    const d = dist2(c, J); perto = Math.min(perto, d);
    if (!n && d > 45 || d > 170) { removeCarro(c); pol.carros.splice(pol.carros.indexOf(c), 1); continue; }
    if (!n) { dirige(c, .3, 0, false, dt); posiciona(c, dt); continue; }
    let ax = V.x, az = V.z; const ruaX = limita(Math.round((c.x + 180) / 60), 0, 6), ruaZ = limita(Math.round((c.z + 180) / 60), 0, 6);
    if (d > 24 && Math.abs(c.z) < 200) { // segue as ruas até chegar perto
      const jx = limita(Math.round((V.x + 180) / 60), 0, 6), jz = limita(Math.round((V.z + 180) / 60), 0, 6), naV = Math.abs(c.x - noX(ruaX)) < 6, naH = Math.abs(c.z - noX(ruaZ)) < 6, dx = V.x - c.x, dz = V.z - c.z;
      if (naV && (!naH || Math.abs(dz) >= Math.abs(dx) || jx === ruaX)) { ax = noX(ruaX); az = Math.abs(dz) < 12 ? (jx === ruaX ? V.z : noX(jz)) : c.z + Math.sign(dz) * 14; if (Math.abs(dx) < 7) ax = V.x; if (!naH && Math.abs(noX(ruaZ) - c.z) > 6 && jx !== ruaX && Math.abs(dz) < 12) az = noX(ruaZ); }
      else if (naH) { az = Math.abs(dz) < 7 ? V.z : noX(ruaZ); ax = c.x + Math.sign(dx || 1) * 14; } else { ax = noX(ruaX); az = noX(ruaZ); }
    }
    const ang = difAng(c.h, Math.atan2(ax - c.x, az - c.z)), pe = !J.carro || Math.abs(J.carro.vel) < 2; let gas = Math.abs(ang) > 1.9 ? -.6 : Math.abs(ang) > .7 ? .35 : 1;
    if (pe && d < 11) gas = Math.abs(c.vel) > 1 ? -Math.sign(c.vel) : 0; else if (d < 8.5) gas = c.vel > Math.abs(J.carro?.vel || 0) - 1 ? -.6 : .4; else if (d < 16 && c.vel > Math.abs(J.carro?.vel || 0) + 4) gas = -.8; else if (Math.abs(c.vel) > 17 && Math.abs(ang) > .35) gas = -.7;
    if (c.re > 0) { c.re -= dt; dirige(c, -1, -Math.sign(ang), false, dt); } else { dirige(c, gas, limita(-ang * 2, -1, 1) * (gas < 0 && c.vel < 0 ? -1 : 1), false, dt); c.preso = Math.abs(c.vel) < 1 && d > 12 ? c.preso + dt : 0; if (c.preso > 1.4) { c.re = 1.1; c.preso = 0; c.trava = (c.trava || 0) + 1; if (c.trava > 4 && d > 40) { poeNaRua(c, 55, 100); c.trava = 0; } } }
    if (d < 14 && pe && !c.guarda) { c.guarda = { corpo: criaGente({ pele: 2, cabelo: 0, corCabelo: 0, camisa: 0, calca: 0, farda: '#33507c', quepe: 1 }), x: c.x - Math.cos(c.h) * 1.7, z: c.z + Math.sin(c.h) * 1.7, y: c.y, dir: c.h, vel: 0, c }; pol.guardas.push(c.guarda); fala(c.guarda, sorteia(['Parado aí, cidadão!', 'Mão na cabeça!', 'Perdeu, perdeu!'])); }
    posiciona(c, dt);
  }
  let pega = false;
  for (const g of [...pol.guardas]) {
    const d = dist2(g, J), volta = !n || (J.carro && Math.abs(J.carro.vel) > 5) || d > 45, al = volta ? g.c : J, da = dist2(g, al);
    if (volta && da < 2.4 || d > 90) { removeGente(g.corpo); pol.guardas.splice(pol.guardas.indexOf(g), 1); g.c.guarda = null; continue; }
    g.caido = Math.max(0, (g.caido || 0) - dt); g.vel = suave(g.vel, g.caido || da < 1.1 ? 0 : 5.5, 7, dt); g.dir += difAng(g.dir, Math.atan2(al.x - g.x, al.z - g.z)) * dt * 9; g.x += Math.sin(g.dir) * g.vel * dt; g.z += Math.cos(g.dir) * g.vel * dt; colide(g, .32); g.y = suave(g.y, altura(g.x, g.z), 14, dt);
    if (!volta && d < (J.carro ? 2.6 : 1.6) && !g.caido) pega = true;
    g.corpo.mesh.position.set(g.x, g.y, g.z); g.corpo.mesh.rotation.y = g.dir; anima(g.corpo, g.caido ? 'cai' : g.vel > .3 ? 'anda' : 'fala', g.vel, dt);
  }
  pol.prende = pega ? pol.prende + dt : Math.max(0, pol.prende - dt * 2); if (pol.prende > 1.3) prende();
  if (n) { pol.calma = pol.carros.length && !visto && perto > 9 ? pol.calma + dt : 0; if (pol.calma > 11) { pol.nivel = Math.max(0, n - 1); pol.calma = 0; if (!pol.nivel) { aviso('Você despistou a polícia', 'bem'); pol.nivel = 0; } } }
  Som.sirene(n && perto < 90 ? 1 - perto / 90 : 0);
}

function atualizaCarros(dt) {
  matFarol.color.setScalar(noite > .3 ? 1.25 : .85);
  for (const c of carros) {
    if (c.modo === 'trafego') {
      const d = dist2(c, J); if (d > 150 && !c.fuga) { poeNaRua(c, 70, 130); }
      transita(c, dt); posiciona(c, dt); c.g.visible = d < 210;
    } else if (c.modo === 'parado') { if (Math.abs(c.vx) + Math.abs(c.vz) > .02) { dirige(c, 0, 0, true, dt); posiciona(c, dt); } }
    if (c.piloto) { c.piloto.mesh.visible = c.g.visible; sentaNaMoto(c, c.piloto, dt); }
    if (c.vida < 35 && dist2(c, J) < 60 && Math.random() < dt * 9) fagulha(c.x + Math.sin(c.h) * c.T.comp * 1.2, c.y + 1, c.z + Math.cos(c.h) * c.T.comp * 1.2, c.vida <= 0 ? '#222' : '#8a8a8a', 1.6, 1, true);
  }
  for (let i = 0; i < carros.length; i++) for (let j = i + 1; j < carros.length; j++) {
    const a = carros[i], b = carros[j]; if (Math.abs(a.x - b.x) > 6 || Math.abs(a.z - b.z) > 6 || (a.modo === 'trafego' && b.modo === 'trafego') || (a.modo === 'parado' && b.modo === 'parado' && !a.vx && !b.vx)) continue;
    for (const f of [-1, 1]) for (const g of [-1, 1]) {
      const dx = b.x + Math.sin(b.h) * b.T.comp * g - a.x - Math.sin(a.h) * a.T.comp * f, dz = b.z + Math.cos(b.h) * b.T.comp * g - a.z - Math.cos(a.h) * a.T.comp * f, d = Math.hypot(dx, dz) || .01, R = a.T.raio + b.T.raio; if (d >= R) continue;
      const nx = dx / d, nz = dz / d, e = R - d, mt = a.T.massa + b.T.massa, ka = b.T.massa / mt, kb = a.T.massa / mt, vr = (b.vx - a.vx) * nx + (b.vz - a.vz) * nz;
      const emp = (c, x, z) => { if (c.modo === 'trafego') { c.ox += x; c.oz += z; } c.x += x; c.z += z; }; emp(a, -nx * e * ka, -nz * e * ka); emp(b, nx * e * kb, nz * e * kb);
      if (vr < 0) {
        a.vx += nx * vr * ka * 1.2; a.vz += nz * vr * ka * 1.2; b.vx -= nx * vr * kb * 1.2; b.vz -= nz * vr * kb * 1.2; bate(a, -vr, a.x + dx / 2, a.z + dz / 2); bate(b, -vr, b.x - dx / 2, b.z - dz / 2);
        for (const [c, k, o] of [[a, -1, b], [b, 1, a]]) if (c.modo === 'trafego') { c.ox += nx * k * -vr * .06; c.oz += nz * k * -vr * .06; c.vel *= .4; if (!(c.susto > 0) && !c.fuga && -vr > 4) { c.susto = 2; Som.buzina(.5); if (o === J.carro) { if (o.tipo !== 'policia') { S.rep = Math.max(-100, S.rep - 1); if (-vr > 13) crime(.5, 'Batida e fuga'); } } } }
      }
    }
  }
  // Atropelamentos
  for (const c of carros) { const v = Math.hypot(c.vx, c.vz); if (v < 3.5 || c.modo === 'trafego') continue;
    for (const n of gente) { if (n.passageiro === 'dentro' || Math.abs(n.x - c.x) > 4 || Math.abs(n.z - c.z) > 4) continue; const dx = n.x - c.x, dz = n.z - c.z, f = dx * Math.sin(c.h) + dz * Math.cos(c.h), l = dx * Math.cos(c.h) - dz * Math.sin(c.h);
      if (Math.abs(f) < c.T.comp * 1.75 && Math.abs(l) < c.T.raio + .25 && derruba(n, c.vx * .7, c.vz * .7) && c === J.carro) { Som.batida(.3); assusta(n.x, n.z, 18); crime(1, 'Atropelamento'); S.rep = Math.max(-100, S.rep - 4); if (n === trab?.cliente) falhaServico('Você atropelou o cliente'); } }
    if (v > 9 && c === J.carro) for (const n of gente) if (n.modo === 'anda' && !n.fixo && !n.passageiro && Math.hypot(n.x - c.x - c.vx * .6, n.z - c.z - c.vz * .6) < 2.6) { n.modo = 'foge'; n.t = 1.4; n.fx = c.x + c.vx * .6; n.fz = c.z + c.vz * .6; }
  }
}
function sentaNaMoto(c, corpo, dt) { const m = corpo.mesh; m.position.set(c.x - Math.sin(c.h) * .32, c.y + .02, c.z - Math.cos(c.h) * .32); m.rotation.set(c.g.rotation.x, c.h, c.corpo.rotation.z, 'YXZ'); anima(corpo, 'moto', 0, dt); }

// Fumaça, faíscas e poeira
const NF = 90, fPos = new Float32Array(NF * 3), fCor = new Float32Array(NF * 3), fag = Array.from({ length: NF }, () => ({ t: 0 })); let iF = 0;
const gF = new THREE.BufferGeometry(); gF.setAttribute('position', new THREE.BufferAttribute(fPos, 3)); gF.setAttribute('color', new THREE.BufferAttribute(fCor, 3)); fPos.fill(-999);
const fum = new THREE.Points(gF, new THREE.PointsMaterial({ size: .5, vertexColors: true, transparent: true, opacity: .6, depthWrite: false, map: tela(32, 32, g => { const r = g.createRadialGradient(16, 16, 0, 16, 16, 16); r.addColorStop(0, '#fff'); r.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = r; g.fillRect(0, 0, 32, 32); }) })); fum.frustumCulled = false; cena.add(fum);
function fagulha(x, y, z, cor, t, f, sobe) { const i = iF++ % NF; fag[i] = { t, vx: rnd(-f, f) * .5, vy: sobe ? 1.6 : rnd(0, f), vz: rnd(-f, f) * .5, g: sobe ? 0 : 9 }; fPos.set([x, y, z], i * 3); _cor.set(cor); fCor.set([_cor.r, _cor.g, _cor.b], i * 3); }
function atualizaFag(dt) { fag.forEach((p, i) => { if (p.t <= 0) return; p.t -= dt; p.vy -= p.g * dt; if (p.t <= 0) { fPos[i * 3 + 1] = -999; return; } fPos[i * 3] += p.vx * dt; fPos[i * 3 + 1] += p.vy * dt; fPos[i * 3 + 2] += p.vz * dt; }); gF.attributes.position.needsUpdate = gF.attributes.color.needsUpdate = true; }
